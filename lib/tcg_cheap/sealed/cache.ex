defmodule TcgCheap.Sealed.Cache do
  @moduledoc """
  Reads that every render shares: whole-site lists, banners and names change
  with the shop fetches and catalogue syncs, not with a search or a page.

  An entry lives in `:persistent_term` for 10 minutes. Once it
  expires, its readers get the expired value at once and a task under
  `TcgCheap.Sealed.Cache.Refreshes` reads it again, one at a time under a
  `:global` lock: on a quiet site the first visitor after a pause would
  otherwise wait seconds for every read its page makes. Only an entry not read
  yet (after a start, see `TcgCheap.Sealed.CacheWarmup`) makes its readers wait,
  one of them reading it and the others waiting for its result.

  A value is never read from another entry's expired one: the read of an entry
  that fetches others waits for those that have expired. Otherwise an entry and
  the one it is made from, expiring together, would keep the old figures for
  another 10 minutes.

  An expired entry may be old: on a quiet site nobody finds it expired for
  hours. `reread_all/0` therefore reads every entry again when a job that
  changes what they are read from has finished
  (`TcgCheap.Sealed.CacheWarmup.reread_soon/0`); readers meanwhile keep getting
  the entries they have.
  """

  require Logger

  @cached_for_ms :timer.minutes(10)
  @refreshes __MODULE__.Refreshes

  @doc false
  # How long a stored read lives, for a reporter that must not flood more often
  # than the read it reports on.
  @spec cached_for_ms() :: pos_integer()
  def cached_for_ms, do: @cached_for_ms

  # Set in a process that reads entries to the earliest time an entry it uses
  # may have been read at: when its run began in `reread_all/0`, the cache's
  # lifetime ago in the read of one entry. An older one is read again first.
  @rereading {__MODULE__, :rereading_since}

  @doc """
  The value read by `read` for `key`, shared by every caller until it expires.
  """
  @spec fetch(term(), (-> value)) :: value when value: term()
  def fetch(key, read) do
    now = System.monotonic_time(:millisecond)

    case :persistent_term.get({__MODULE__, key}, nil) do
      {expires_at, value, _read} when expires_at > now ->
        if fresh?(expires_at), do: value, else: refresh_inline(key, read)

      nil ->
        refresh_inline(key, read)

      {_expired_at, stale, _read} ->
        if rereading?(),
          do: refresh_inline(key, read),
          else: refresh_in_background(key, read, stale)
    end
  end

  @doc """
  Reads every entry again, one after another; an entry whose read fails keeps
  its value, and the failures are logged once. A read that fetches another
  entry gets that one read again too, not the value it had before.
  """
  @spec reread_all() :: :ok
  def reread_all do
    Process.put(@rereading, System.monotonic_time(:millisecond))

    failures =
      for {{__MODULE__, key}, {_expires_at, _value, read}} <- :persistent_term.get(),
          error = reread_entry(key, read),
          do: {key, error}

    Process.delete(@rereading)

    if failures != [] do
      {key, error} = hd(failures)

      Logger.warning(
        "Cache re-read failed for #{length(failures)} entries, they keep their values; " <>
          "first: #{inspect(key)}: #{error}"
      )
    end

    :ok
  end

  defp reread_entry(key, read) do
    :global.trans(refresh_lock(key), fn -> refresh(key, read) end, [node()])
    nil
  rescue
    error -> Exception.format(:error, error, __STACKTRACE__)
  catch
    kind, reason -> Exception.format(kind, reason, __STACKTRACE__)
  end

  defp refresh_inline(key, read),
    do: :global.trans(refresh_lock(key), fn -> refresh(key, read) end, [node()])

  defp rereading?, do: Process.get(@rereading) != nil

  # A re-read run accepts only what it or a later read stored.
  defp fresh?(expires_at) do
    case Process.get(@rereading) do
      nil -> true
      since -> expires_at - @cached_for_ms >= since
    end
  end

  @doc """
  Like `fetch/2`, for a value that a change outside the cache can make
  incomplete before it expires: when `covers?` says the cached value lacks
  something, one reader reads it again and the others keep the value they
  have. It is read again at most once per `refresh_gap_ms`, so lookups that can
  never be covered (an id from a URL that does not exist) do not read it on
  every call: each replaced entry makes the VM scan every process.
  """
  @spec fetch_covering(term(), (-> value), (value -> boolean()), non_neg_integer()) :: value
        when value: term()
  def fetch_covering(key, read, covers?, refresh_gap_ms) do
    value = fetch(key, read)

    if covers?.(value) or read_within?(key, refresh_gap_ms),
      do: value,
      else: reread_or_keep(key, read, refresh_gap_ms, value)
  end

  # Retries 0: a reader that finds the lock taken does not wait.
  defp reread_or_keep(key, read, refresh_gap_ms, value) do
    case :global.trans(
           refresh_lock(key),
           fn -> reread(key, read, refresh_gap_ms) end,
           [node()],
           0
         ) do
      :aborted -> value
      reread -> reread
    end
  end

  # Retries 0: a task that finds the lock taken ends, another one is reading.
  # A read that fails keeps the expired value; the next reader starts another.
  defp refresh_in_background(key, read, stale) do
    {:ok, _pid} =
      Task.Supervisor.start_child(@refreshes, fn ->
        :global.trans(refresh_lock(key), fn -> refresh(key, read) end, [node()], 0)
      end)

    stale
  end

  defp refresh_lock(key), do: {{__MODULE__, key}, self()}

  # Under the lock: the reader that held it before may have read it already.
  defp refresh(key, read) do
    now = System.monotonic_time(:millisecond)

    case :persistent_term.get({__MODULE__, key}, nil) do
      {expires_at, value, _read} when expires_at > now ->
        if fresh?(expires_at) do
          value
        else
          read_and_store(key, read, now)
        end

      _missing_or_expired ->
        read_and_store(key, read, now)
    end
  end

  defp read_and_store(key, read, now) do
    value = read_from_fresh(read, now)
    store(key, value, read, now)
    value
  end

  # The entries this read fetches are read again when expired. Within another
  # entry's read, or `reread_all/0`, that one's time holds.
  defp read_from_fresh(read, now) do
    if rereading?() do
      read.()
    else
      Process.put(@rereading, now - @cached_for_ms)

      try do
        read.()
      after
        Process.delete(@rereading)
      end
    end
  end

  # Under the lock: the reader that held it before may have read it already.
  defp reread(key, read, refresh_gap_ms) do
    if read_within?(key, refresh_gap_ms) do
      fetch(key, read)
    else
      read_and_store(key, read, System.monotonic_time(:millisecond))
    end
  end

  defp store(key, value, read, now),
    do: :persistent_term.put({__MODULE__, key}, {now + @cached_for_ms, value, read})

  # Whether the entry was read less than `ms` milliseconds ago.
  defp read_within?(key, ms) do
    case :persistent_term.get({__MODULE__, key}, nil) do
      {expires_at, _value, _read} ->
        expires_at - System.monotonic_time(:millisecond) > @cached_for_ms - ms

      nil ->
        false
    end
  end
end
