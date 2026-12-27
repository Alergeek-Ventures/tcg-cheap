defmodule TcgCheap.Sealed.CatalogueImport do
  @moduledoc """
  Imports the Cardmarket sealed catalogue: the non-singles product list and
  the sealed rows of the price guide, downloaded through the hardened
  `TcgCheap.Pricing.CardmarketBulk.Adapter`.

  Products are upserted by Cardmarket id (products that disappear from the
  file are kept), today's Cardmarket trend is recorded per product, and
  offers are re-matched against the updated catalogue. The price guide's
  singles rows replace the card prices (`TcgCheap.Cards.Price`) shown
  on single booster pages, without the trends that are only placeholders
  (`TcgCheap.Cards.Reference.trend/2`). Everything is written in one
  transaction; a failed download writes nothing.

  First `TcgCheap.Cards.SetSync` brings the TCGdex sets up to date
  for set names and language editions; when TCGdex fails, the sets already
  known are used.
  """

  alias TcgCheap.Cards
  alias TcgCheap.Pricing.CardmarketBulk.Adapter
  alias TcgCheap.Repo
  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{Catalogue, Product, Refresh}

  require Ash.Query

  require Logger

  @chunk 500

  @spec run(keyword()) :: {:ok, %{products: non_neg_integer()}} | {:error, term()}
  def run(opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)
    adapter_opts = [request_options: Keyword.get(opts, :request_options, [])]

    sync_expansions(adapter_opts)

    with {:ok, products} <- Adapter.fetch_sealed_products(adapter_opts),
         {:ok, prices} <- Adapter.fetch_all_prices(adapter_opts) do
      priced_on = DateTime.to_date(prices.created_at)

      {singles, sealed} =
        Enum.split_with(prices.rows, &(&1.category_id == Adapter.singles_category()))

      rows =
        Catalogue.rows(
          products.rows,
          sealed,
          priced_on,
          Cards.Set.by_expansion(Cards.list_sets!())
        )

      Repo.transaction(
        fn ->
          # Before the first write, in the order shop fetches take their locks.
          Refresh.lock_recompute()
          ids = upsert_products(rows)
          record_trends(rows, ids, DateTime.to_date(now))
          record_card_prices(singles, priced_on)
          Refresh.recompute(now)
          %{products: length(rows)}
        end,
        timeout: Refresh.transaction_timeout()
      )
    end
  end

  # Never in the way of the import: a failed or crashed sync is only logged.
  defp sync_expansions(adapter_opts) do
    case Cards.SetSync.run(adapter_opts) do
      {:ok, %{checked: count}} -> Logger.info("TCGdex sets checked: #{count}")
      {:error, reason} -> Logger.warning("TCGdex set sync failed: #{inspect(reason)}")
    end
  rescue
    exception -> Logger.warning("TCGdex set sync crashed: #{Exception.message(exception)}")
  end

  defp upsert_products(rows) do
    rows
    |> Enum.chunk_every(@chunk)
    |> Enum.flat_map(fn chunk ->
      %Ash.BulkResult{status: :success, records: records} =
        Ash.bulk_create!(chunk, Product, :import,
          domain: Sealed,
          return_records?: true,
          return_errors?: true,
          stop_on_error?: true
        )

      Enum.map(records, &{&1.cardmarket_id, &1.id})
    end)
    |> Map.new()
  end

  defp record_trends(rows, ids, today) do
    rows
    |> Enum.filter(& &1.cardmarket_trend)
    |> Enum.map(
      &%{
        product_id: Map.fetch!(ids, &1.cardmarket_id),
        date: today,
        cardmarket_trend: &1.cardmarket_trend
      }
    )
    |> Enum.chunk_every(@chunk)
    |> Enum.each(&Refresh.bulk_record(&1, :record_cardmarket_trend))
  end

  # A guide without singles is broken: the prices we have stay.
  defp record_card_prices([], _priced_on), do: :ok

  defp record_card_prices(singles, priced_on) do
    singles = Enum.map(singles, &without_placeholders/1)

    singles
    |> Enum.map(
      &%{
        cardmarket_id: &1.id_product,
        trend: &1.trend,
        trend_holo: &1.trend_holo,
        low: &1.low,
        avg7: &1.avg7,
        avg30: &1.avg30,
        priced_on: priced_on
      }
    )
    |> bulk_create(Cards.Price)

    %Ash.BulkResult{status: :success} =
      Cards.Price
      |> Ash.Query.filter(priced_on < ^priced_on)
      |> Ash.bulk_destroy!(:prune, %{}, domain: Cards, return_errors?: true)

    record_card_history(singles, priced_on)
  end

  # Each print's trend against the cheapest copy of that print on sale.
  defp without_placeholders(price) do
    %{
      price
      | trend: Cards.Reference.trend(price.trend, price.low),
        trend_holo: Cards.Reference.trend(price.trend_holo, price.low_holo)
    }
  end

  # Only the cards of our catalogue: the guide prices every Pokémon single on
  # Cardmarket, most of which no page shows.
  defp record_card_history(singles, priced_on) do
    catalogue = MapSet.new(Cards.Guide.cardmarket_ids())

    singles
    |> Enum.filter(&(MapSet.member?(catalogue, &1.id_product) and (&1.trend || &1.trend_holo)))
    |> Enum.map(
      &%{
        cardmarket_id: &1.id_product,
        priced_on: priced_on,
        trend: &1.trend,
        trend_holo: &1.trend_holo
      }
    )
    |> bulk_create(Cards.DailyPrice)
  end

  defp bulk_create(rows, resource) do
    rows
    |> Enum.chunk_every(@chunk)
    |> Enum.each(fn chunk ->
      %Ash.BulkResult{status: :success} =
        Ash.bulk_create!(chunk, resource, :record,
          domain: Cards,
          return_errors?: true,
          stop_on_error?: true
        )
    end)
  end
end
