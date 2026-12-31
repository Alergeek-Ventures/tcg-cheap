defmodule TcgCheap.BoundedRequest do
  @moduledoc """
  Runs a request in a process of its own, with a memory and a time limit.

  As the `:adapter` of a `Req` request it bounds each attempt by the request's
  `request_timeout`, over HTTP/1 and HTTP/2. Everything between attempts (a
  `Retry-After` that is waited out, a redirect, the signature) stays in the
  caller and does not count. An attempt over a limit is an exception like any
  other failed one: `Req.TransportError` after the time limit, else
  `TcgCheap.BoundedRequest.NotFinished`. A `:plug` option replaces the adapter,
  as it does Req's own.

  `isolate/3` bounds any other work the same way, such as a download with one
  time limit for all its redirects.

  At most eight requests to other servers run at once, as a limit per request does
  not limit their sum: one job each in the `sealed`, `shopify` and `media`
  queues, a robots.txt read inside a photo's redirect, and room for photos set
  by hand. One more fails like a request that got no answer.
  """

  require Logger

  # In words. The largest body a reader accepts is 64 MB (a whole-shop export);
  # reading it takes 80 to 125 MB, more the smaller the chunks it comes in.
  @max_heap_words div(200_000_000, :erlang.system_info(:wordsize))
  @max_children 8
  @supervisor __MODULE__.Supervisor

  defmodule NotFinished do
    @moduledoc "A request whose process was killed, crashed or not started, so it has no response."
    defexception message: "the request ended without a response"
  end

  @doc false
  def child_spec(_opts) do
    Supervisor.child_spec({Task.Supervisor, name: @supervisor, max_children: @max_children},
      id: __MODULE__
    )
  end

  @doc "The `Req` adapter; the request must have a `request_timeout`."
  @spec run(Req.Request.t()) :: {Req.Request.t(), Req.Response.t() | Exception.t()}
  def run(%Req.Request{options: %{request_timeout: timeout}} = request) do
    case isolate(fn -> Req.Finch.run(request) end, timeout) do
      {:ok, result} -> result
      {:exit, :timeout} -> {request, %Req.TransportError{reason: :timeout}}
      {:exit, _reason} -> {request, %NotFinished{}}
    end
  end

  @doc """
  The result of `fun`, run in a process of its own under `supervisor` that is
  killed when it needs more memory than a request may take (`{:exit, :killed}`),
  after `timeout` ms (`{:exit, :timeout}`), or when the caller ends.
  `{:exit, :max_children}` when the supervisor is full.
  """
  @spec isolate((-> result), pos_integer(), Supervisor.supervisor()) ::
          {:ok, result} | {:exit, term()}
        when result: term()
  def isolate(fun, timeout, supervisor \\ @supervisor) do
    caller = self()

    with {:ok, task} <-
           start(supervisor, fn ->
             limit_memory()
             end_with(caller)
             fun.()
           end) do
      Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) || {:exit, :timeout}
    end
  end

  defp start(supervisor, fun) do
    {:ok, Task.Supervisor.async_nolink(supervisor, fun)}
  rescue
    # How `async_nolink` says that the supervisor is full.
    RuntimeError ->
      Logger.warning("a request was not made: too many are running")
      {:exit, :max_children}
  end

  # Bodies are binaries outside the process heap, so they have to be counted too.
  defp limit_memory do
    Process.flag(:max_heap_size, %{
      size: @max_heap_words,
      include_shared_binaries: true,
      kill: true,
      error_logger: true
    })
  end

  # The task is not linked to the caller, which must survive it, so a caller
  # that is killed (a cancelled job, one over its timeout) would leave it
  # running. This process lives as long as the task and takes no place under
  # the supervisor.
  defp end_with(caller) do
    task = self()

    spawn(fn ->
      caller_ref = Process.monitor(caller)
      task_ref = Process.monitor(task)

      receive do
        {:DOWN, ^caller_ref, _, _, _} -> Process.exit(task, :kill)
        {:DOWN, ^task_ref, _, _, _} -> :ok
      end
    end)
  end
end
