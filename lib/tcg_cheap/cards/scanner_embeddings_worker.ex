defmodule TcgCheap.Cards.ScannerEmbeddingsWorker do
  @moduledoc """
  Daily Oban job that keeps the card scanner's index current without embedding
  the catalogue again: it first imports the precomputed embeddings of
  `priv/scanner/seed.bin` (with `seed.json` naming the model and the ids in row
  order) for cards that have none, then embeds up to 500 cards of English
  sets that have a mirrored picture and no embedding for the current model
  version, one at a time, and rebuilds the index (`TcgCheap.Cards.ScannerIndex`)
  once the seed is in and again at the end.
  The browser does the recognition; the server only embeds new cards.
  """

  use Oban.Worker,
    queue: :media,
    max_attempts: 1,
    unique: [period: :infinity, states: [:available, :scheduled, :executing, :retryable]]

  import Ecto.Query

  require Logger

  alias TcgCheap.{Cards, Repo}
  alias TcgCheap.Cards.{Card, Guide, Image, ScannerEmbedder, ScannerEmbedding}
  alias TcgCheap.Cards.{ScannerIndex, ScannerModel, Set}
  alias TcgCheap.Storage
  alias TcgCheap.Storage.ImageDownload

  @limit 500
  @chunk 250
  @seed_batch 1_000

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(20)

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    model = ScannerModel.load!()

    seeded = import_seed(model)
    # The seed's rows serve at once: embedding the cards it lacks takes minutes,
    # and an index filled on a deploy's first scan must not wait for them.
    if seeded > 0, do: ScannerIndex.refresh()
    {embedded, failed} = embed_pending(model)

    # Always: a card or a set may also have changed or gone since the last build.
    ScannerIndex.refresh()

    Logger.info(
      "scanner embeddings: #{seeded} imported from the seed, " <>
        "#{embedded} embedded, #{failed} failed"
    )

    :ok
  end

  @doc "Queues a run now, unless one is already waiting or running."
  def enqueue, do: %{} |> new() |> Oban.insert()

  # --- precomputed embeddings ----------------------------------------------

  # Production never embeds the 21k cards it already has: the seed file holds
  # their vectors. It only applies to the model version it names, and only for
  # cards without a row of that version yet.
  defp import_seed(model) do
    dir = ScannerModel.dir()
    bin_path = Path.join(dir, "seed.bin")
    json_path = Path.join(dir, "seed.json")

    with true <- File.exists?(bin_path) and File.exists?(json_path),
         {:ok, json} <- read_seed_json(json_path),
         :ok <- check_seed_model(json, model),
         {:ok, seed} <- decode_seed(File.read!(bin_path), model, json["ids"]) do
      insert_seed(seed, model)
    else
      false ->
        0

      {:error, reason} ->
        Logger.warning("scanner embeddings: seed not imported: #{inspect(reason)}")
        0
    end
  end

  defp read_seed_json(path) do
    with {:ok, body} <- File.read(path), do: Jason.decode(body)
  end

  defp check_seed_model(%{"model" => version}, %{version: version}), do: :ok

  defp check_seed_model(%{"model" => version}, %{version: current}),
    do: {:error, {:seed_for_another_model, version, current}}

  defp check_seed_model(_json, _model), do: {:error, :invalid_seed_json}

  defp decode_seed(binary, model, ids) do
    with <<rows::little-32, dim::little-32, rest::binary>> <- binary,
         true <- dim == model.dim,
         true <- is_list(ids) and length(ids) == rows,
         true <- byte_size(rest) == rows * 4 + rows * dim do
      {:ok,
       %{
         ids: ids,
         scales: binary_part(rest, 0, rows * 4),
         vectors: binary_part(rest, rows * 4, rows * dim)
       }}
    else
      _invalid -> {:error, :invalid_seed_bin}
    end
  end

  # The seed holds English pictures: a card of another language's set with the
  # same TCGdex id is not the same picture.
  defp insert_seed(seed, model) do
    cards =
      Repo.all(
        from(c in Card,
          join: s in Set,
          on: c.tcgdex_set_id == s.id,
          left_join: e in ScannerEmbedding,
          on: e.card_id == c.id and e.model == ^model.version,
          where: c.tcgdex_id in ^seed.ids and s.language == "en" and is_nil(e.id),
          select: %{id: c.id, tcgdex_id: c.tcgdex_id}
        )
      )

    positions = seed.ids |> Enum.with_index() |> Map.new()

    rows =
      for %{id: card_id, tcgdex_id: tcgdex_id} <- cards,
          index = Map.get(positions, tcgdex_id) do
        %{
          card_id: card_id,
          model: model.version,
          vector: binary_part(seed.vectors, index * model.dim, model.dim),
          scale: scale_at(seed.scales, index)
        }
      end

    rows
    |> Enum.chunk_every(@seed_batch)
    |> Enum.each(fn chunk ->
      %Ash.BulkResult{status: status} =
        Ash.bulk_create!(chunk, ScannerEmbedding, :record,
          domain: Cards,
          return_errors?: true,
          stop_on_error?: true
        )

      # A duplicate (a concurrent run) is already a row of this model: the
      # upsert of :record keeps the file complete either way.
      if status != :success, do: Logger.warning("scanner embeddings: seed batch #{status}")
    end)

    length(rows)
  end

  defp scale_at(scales, index) do
    <<scale::little-float-32>> = binary_part(scales, index * 4, 4)
    scale
  end

  # --- new cards ------------------------------------------------------------

  # Up to @limit cards, found in batches so unmirrored cards never fill a run
  # with the same rows: the pictures come from our storage (the detail variant
  # pages show), never from TCGdex.
  defp embed_pending(model) do
    case pending(model, 0, @limit, []) do
      [] ->
        {0, 0}

      cards ->
        {_model, session} = ScannerEmbedder.load()
        embed_all(model, session, cards)
    end
  end

  defp pending(_model, _offset, left, acc) when left <= 0, do: Enum.reverse(acc)

  defp pending(model, offset, left, acc) do
    case candidates(model, offset, @chunk) do
      [] ->
        Enum.reverse(acc)

      batch ->
        found = batch |> with_sources() |> mirrored()
        taken = Enum.take(found, left)

        pending(model, offset + length(batch), left - length(taken), Enum.reverse(taken, acc))
    end
  end

  defp candidates(model, offset, limit) do
    Repo.all(
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        left_join: e in ScannerEmbedding,
        on: e.card_id == c.id and e.model == ^model.version,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id) and is_nil(e.id),
        order_by: [asc: c.id],
        limit: ^limit,
        offset: ^offset,
        select: %{card: c, set: s}
      )
    )
  end

  defp with_sources(batch) do
    Enum.map(batch, fn %{card: card, set: set} ->
      {card, Map.put(card, :image_sources, Image.single_sources(set, card.number))}
    end)
  end

  # The first mirrored source of each card, resolved in one storage query.
  defp mirrored(pairs) do
    sources = Guide.images(Enum.map(pairs, &elem(&1, 1)))

    urls =
      sources
      |> Map.values()
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&Image.source_hash/1)
      |> Storage.mirrored_image_urls(:detail)

    for {card, _card_with_sources} <- pairs,
        source = sources[card.id],
        url = source && urls[Image.source_hash(source)],
        url,
        do: {card, url}
  end

  defp embed_all(model, session, cards) do
    started = System.monotonic_time(:millisecond)

    {embedded, failed} =
      Enum.reduce(cards, {0, 0}, fn {card, url}, {embedded, failed} ->
        case embed_card(model, session, card, url) do
          {:ok, _embedding} ->
            {embedded + 1, failed}

          {:error, reason} ->
            Logger.warning(
              "scanner embeddings: card #{card.tcgdex_id} not embedded: #{inspect(reason)}"
            )

            {embedded, failed + 1}
        end
      end)

    elapsed = System.monotonic_time(:millisecond) - started
    done = embedded + failed

    Logger.info(
      "scanner embeddings: #{embedded}/#{done} cards in #{elapsed} ms" <>
        if(done > 0, do: " (#{div(elapsed, done)} ms each)")
    )

    {embedded, failed}
  end

  defp embed_card(model, session, card, url) do
    with {:ok, body, _type} <- ImageDownload.fetch_stored(url),
         {:ok, embedding} <- ScannerEmbedder.embed(model, session, body) do
      Cards.record_scanner_embedding!(%{
        card_id: card.id,
        model: model.version,
        vector: embedding.vector,
        scale: embedding.scale
      })

      {:ok, embedding}
    end
  end
end
