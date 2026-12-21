defmodule TcgCheap.Sealed.Deals do
  @moduledoc """
  Today's deals in a market as one row for its home page, wherever they are
  sold.

  A shop deal is a product in stock at a good price, furthest under its
  typical shop price (`PriceGuide`). A retail chain's price running today (`RetailDeal`) is a
  deal by the same measure: rated against that typical price as a price seen
  in a physical shop would be, and kept only when it is a good price. A
  chain's deal without its product, or with too few shops to rate it, is
  left out here; the booster price page and the product page still list it.
  Chain prices never enter a product's verdict. The chains recorded are
  Poland's, so another market's row holds its shops' deals only.
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Cache, Market, PriceGuide, Summary}

  @shop_deals 10

  @type t :: %{
          id: String.t(),
          source: {:shop, String.t()} | {:retail, Sealed.RetailDeal.t()},
          product: Sealed.Product.t(),
          price: Decimal.t(),
          typical: Decimal.t(),
          # How far the price is under `typical`. A shop's delivered price is
          # measured against a typical price with delivery, like with like; a
          # chain's shelf price against one has no percent.
          percent: pos_integer() | nil,
          # The typical price carries delivery (only shops abroad have the
          # product): a price in a shop is not "usually" that, so no page says so.
          delivered?: boolean(),
          photo: String.t() | nil
        }

  @doc "The market's deals, the biggest discount first. Shared for a few minutes."
  @spec current(Market.t()) :: [t()]
  def current(%Market{} = market),
    do: Cache.fetch({:deals, market.code}, fn -> read(market) end)

  @doc """
  The market's sealed products today: how many are in stock, how many
  of them at a good price, and the summaries of the shop deals, furthest
  under their typical price first (`deals`). Shared for a few minutes.
  """
  @spec market(Market.t()) :: %{
          deals: [Summary.t()],
          in_stock: non_neg_integer(),
          good: non_neg_integer()
        }
  def market(%Market{} = market),
    do: Cache.fetch({:sealed_market, market.code}, fn -> read_market(market) end)

  defp read_market(market) do
    now = DateTime.utc_now()

    # Read here, not taken from `Stock`'s cached set: the products rated are
    # then the ones in stock at the moment they are rated.
    offers =
      Sealed.current_offers(now, :all,
        select: [:product_id, :price, :in_stock | Summary.shop_price_fields(market)]
      )
      # Unmatched offers (accessories, other games) are no product of ours.
      |> Enum.filter(&(&1.in_stock and not is_nil(&1.product_id)))
      # Only offers that count in the market's prices: not a shop only listed,
      # nor a product its shop does not sell to the country.
      |> Market.compared(market, DateTime.to_date(now))

    summaries =
      [
        query: [
          filter: [id: [in: offers |> Enum.map(& &1.product_id) |> Enum.uniq()]],
          select: Summary.fields()
        ]
      ]
      |> Sealed.list_products!()
      |> Summary.list(now, market)

    # Home deals rank against the shops' typical price only (at least 3
    # shops); a good price against Cardmarket alone is no home deal.
    good =
      Enum.filter(
        summaries,
        &(&1.verdict.status == :good and &1.verdict.typical_source == :shops)
      )

    # A good price always has a typical shop price to undercut; one far under
    # it is more often a wrong match than a deal.
    deals =
      good
      |> Enum.map(&{&1, Decimal.div(&1.verdict.cheapest.price, &1.verdict.typical)})
      |> Enum.filter(fn {_summary, ratio} -> Decimal.gte?(ratio, PriceGuide.deal_min_ratio()) end)
      |> Enum.sort_by(&elem(&1, 1), Decimal)
      |> Enum.map(&elem(&1, 0))
      |> Enum.take(@shop_deals)

    %{deals: deals, in_stock: length(summaries), good: length(good)}
  end

  defp read(market) do
    now = DateTime.utc_now()
    retail = retail_deals(market, DateTime.to_date(now))

    summaries =
      retail |> Enum.map(& &1.product_id) |> Enum.reject(&is_nil/1) |> summaries(now, market)

    shop_deals = Enum.map(market(market).deals, &shop_deal/1)

    retail_deals =
      for deal <- retail,
          summary = Map.get(summaries, deal.product_id),
          summary && good_price?(deal.price, summary.verdict),
          do: retail_deal(deal, summary)

    (shop_deals ++ retail_deals)
    |> with_photos()
    |> Enum.sort_by(&(&1.percent || 0), :desc)
  end

  # The chains recorded are Poland's.
  defp retail_deals(%Market{code: "pl"}, today), do: Sealed.list_current_retail_deals!(today)
  defp retail_deals(%Market{}, _today), do: []

  defp summaries([], _now, _market), do: %{}

  defp summaries(ids, now, market) do
    [query: [filter: [id: [in: Enum.uniq(ids)]], select: Summary.fields()]]
    |> Sealed.list_products!()
    |> Summary.list(now, market)
    |> Map.new(&{&1.product.id, &1})
  end

  # Only a typical price from enough shops judges a chain's price: the
  # Cardmarket fallback is context, not a verdict.
  defp good_price?(price, %{typical_source: :shops, typical: %Decimal{}} = verdict),
    do: PriceGuide.rate(price, verdict, {true, false, false})

  defp good_price?(_price, _verdict), do: false

  defp shop_deal(%{product: product, verdict: verdict}) do
    %{
      id: "shop-#{product.slug}",
      source: {:shop, verdict.cheapest.shop},
      product: product,
      price: verdict.cheapest.price,
      typical: verdict.typical,
      delivered?: verdict.typical_with_delivery,
      percent: PriceGuide.discount_percent(verdict.cheapest.price, verdict.typical)
    }
  end

  defp retail_deal(deal, %{product: product, verdict: verdict}) do
    %{
      id: "retail-#{deal.id}",
      source: {:retail, deal},
      product: product,
      price: deal.price,
      typical: verdict.typical,
      delivered?: verdict.typical_with_delivery,
      percent:
        if(!verdict.typical_with_delivery,
          do: PriceGuide.discount_percent(deal.price, verdict.typical)
        )
    }
  end

  # The row's box photos, read in one query.
  defp with_photos(deals) do
    ids = deals |> Enum.map(& &1.product.id) |> Enum.uniq()

    photos =
      [query: [filter: [id: [in: ids]], select: [:id]], load: [:stored_photo_card_url]]
      |> Sealed.list_products!()
      |> Map.new(&{&1.id, &1.stored_photo_card_url})

    Enum.map(deals, &Map.put(&1, :photo, Map.get(photos, &1.product.id)))
  end
end
