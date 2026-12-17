defmodule TcgCheap.Cards.ScannerIndex do
  @moduledoc """
  The card scanner's index of every card's embedding for the current model
  version, as the browser downloads it
  (`TcgCheapWeb.ScannerAssets`): `uint32 rows, uint32 dim, float32 scale per
  row, int8 rows` little-endian, with the ids in row order in the JSON beside
  it. Built once from `TcgCheap.Cards.ScannerEmbedding` for the cards the guide
  can show (English sets with a Cardmarket expansion, the set
  `TcgCheap.Cards.Guide.scanner_rows/2` accepts), then kept in
  `:persistent_term`; the embedding worker rebuilds it after it adds rows, and
  the first request after boot builds it.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Card, ScannerEmbedding, ScannerEmbeddingsWorker, ScannerModel, Set}
  alias TcgCheap.Repo

  require Logger

  @key {__MODULE__, :index}

  @type t :: %{
          version: String.t(),
          binary: binary(),
          json: binary(),
          model: ScannerModel.t()
        }

  @doc "The cached index, built on first use; `{:error, reason}` when the model or the data is unusable."
  @spec current() :: {:ok, t()} | {:error, term()}
  def current do
    case :persistent_term.get(@key, :missing) do
      :missing -> build_locked()
      index -> {:ok, index}
    end
  end

  @doc "The cached index, raising when it cannot be built."
  @spec current!() :: t()
  def current! do
    case current() do
      {:ok, index} -> index
      {:error, reason} -> raise "the card scanner's index is unavailable: #{inspect(reason)}"
    end
  end

  @doc "Drops the cached index; the next call builds it again."
  @spec refresh() :: {:ok, t()} | {:error, term()}
  def refresh do
    :persistent_term.erase(@key)
    current()
  end

  # One build at a time across the node, and one build per cache miss: a request
  # that waited for the build already under way returns its index instead of
  # building a second one. The lock names its requester (self()): :global lets
  # every process asking with the same requester id in at once.
  defp build_locked do
    case :global.trans({{__MODULE__, :build}, self()}, &cached_or_build/0) do
      :aborted -> {:error, :build_aborted}
      result -> result
    end
  end

  defp cached_or_build do
    case :persistent_term.get(@key, :missing) do
      :missing -> build()
      index -> {:ok, index}
    end
  end

  defp build do
    with {:ok, model} <- ScannerModel.load(),
         {:ok, rows} <- rows(model) do
      if rows == [], do: fill_soon()
      index = compose(model, rows)

      :persistent_term.put(@key, index)
      {:ok, index}
    end
  end

  # A new deploy or model version has no rows until the embedding worker imports
  # the seed; the first build queues it instead of waiting for its nightly run.
  # The worker's own rebuild queues nothing: its job, still executing, is unique.
  # Without Oban running (a script outside the application) there is no queue.
  defp fill_soon do
    if Oban.whereis(Oban), do: enqueue_fill()
  end

  defp enqueue_fill do
    case ScannerEmbeddingsWorker.enqueue() do
      {:ok, _job} ->
        :ok

      {:error, reason} ->
        Logger.warning("scanner index empty, fill not queued: #{inspect(reason)}")
    end
  end

  defp rows(model) do
    Repo.all(
      from(e in ScannerEmbedding,
        join: c in Card,
        on: c.id == e.card_id,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        where: e.model == ^model.version,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id),
        order_by: [asc: c.tcgdex_id],
        select: %{id: c.tcgdex_id, vector: e.vector, scale: e.scale}
      )
    )
    |> then(&{:ok, Enum.filter(&1, fn row -> byte_size(row.vector) == model.dim end)})
  rescue
    error -> {:error, error}
  end

  defp compose(model, rows) do
    ids = Enum.map(rows, & &1.id)

    binary =
      [
        <<length(rows)::little-32, model.dim::little-32>>,
        for(row <- rows, do: <<row.scale::little-float-32>>),
        Enum.map(rows, & &1.vector)
      ]
      |> IO.iodata_to_binary()

    json =
      Jason.encode!(%{
        "ids" => ids,
        # What the browser's model takes, and its thresholds
        # (TcgCheap.Cards.ScannerModel): its embeddings meet these rows.
        "model" => %{
          "height" => model.browser.height,
          "width" => model.browser.width,
          "mean" => model.browser.mean,
          "std" => model.browser.std,
          "accept" => model.browser.accept,
          "tie" => model.browser.tie,
          "sibling" => model.browser.sibling,
          "dim" => model.dim
        }
      })

    %{version: version(binary, json), binary: binary, json: json, model: model}
  end

  # A short hash of everything the file holds, ids included: a change of rows
  # or of a vector gives a new file name the browser has never cached.
  defp version(binary, json) do
    :crypto.hash(:sha256, [binary, json])
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end
end
