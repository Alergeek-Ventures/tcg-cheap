defmodule TcgCheap.Sealed.Priciest do
  @moduledoc """
  The most expensive sealed products a market has in stock today, of the gift
  kinds a buyer picks by price: each product's cheapest offer at the market's
  compared price (`TcgCheap.Sealed.Market.compared/3`), its shop, its price
  history's signal and its Cardmarket reference in the market's currency. Only
  English-edition products in stock now are listed; a pre-order is not one, and
  a case, a deck or a loose card set is not one product to compare by price.

  The price basis is the compared one: a shop at home counts at its item price,
  so without delivery, and a shop abroad at its price with the delivery there.
  A row therefore carries `price` for the ranking and the row's own
  `item_price`, `domestic_price` and `abroad_price`, so a page quoting it can
  state the basis beside the figure rather than assume one.
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Cache, Market, Shops, Stock, Summary}

  @limit 25
  @max_limit 100

  @kinds [
    :booster,
    :blister,
    :booster_bundle,
    :elite_trainer_box,
    :tin,
    :collection,
    :booster_box
  ]

  @type row :: %{
          product: map(),
          slug: String.t(),
          name: String.t(),
          kind: atom(),
          edition: atom() | nil,
          set_name: String.t() | nil,
          price: Decimal.t(),
          item_price: Decimal.t(),
          domestic_price: Decimal.t() | nil,
          abroad_price: Decimal.t() | nil,
          shop: String.t(),
          shop_name: String.t(),
          offer_url: String.t() | nil,
          shops: non_neg_integer(),
          status: atom(),
          cardmarket_price: Decimal.t() | nil,
          preorder?: boolean()
        }

  @doc """
  The `limit` most expensive products in stock in the market (at most
  #{@max_limit}), dearest first, shared for the cache's lifetime: the ranking
  is read once per market and cut here, and the read takes the time itself.
  """
  @spec list(Market.t(), keyword()) :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          products: [row()]
        }
  def list(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)

    market
    |> ranking()
    |> Map.update!(:products, &Enum.take(&1, limit))
  end

  defp ranking(%Market{} = market) do
    Cache.fetch({:priciest_sealed, market.code}, fn ->
      read(market, DateTime.utc_now())
    end)
  end

  # Rank by the cheapest compared offer of each product, as its page prices
  # it, and build the summaries of the top ones only: a verdict costs its
  # shop and price history.
  defp read(market, now) do
    today = DateTime.to_date(now)

    products =
      [
        query: [
          filter: Stock.in_stock_filter(market, now) ++ [edition: :en, kind: [in: @kinds]],
          select: Summary.fields()
        ]
      ]
      |> Sealed.list_products!()

    cheapest = cheapest_offers(market, now, today, products)

    top =
      products
      |> Enum.filter(&Map.has_key?(cheapest, &1.id))
      |> Enum.sort_by(&cheapest[&1.id].cheapest.price, {:desc, Decimal})
      |> Enum.take(@max_limit)

    summaries =
      top
      |> Summary.list(now, market)
      |> Enum.filter(&(&1.verdict.cheapest && not &1.preorder?))

    %{
      market: market.code,
      currency: market.currency,
      on: today,
      products: Enum.map(summaries, &row(&1, cheapest[&1.product.id]))
    }
  end

  defp cheapest_offers(_market, _now, _today, []), do: %{}

  defp cheapest_offers(market, now, today, products) do
    products
    |> Enum.map(& &1.id)
    |> then(
      &Sealed.current_offers(now, &1,
        select: [
          :product_id,
          :url,
          :in_stock,
          :price,
          :shop_price,
          :currency,
          :market_prices
        ]
      )
    )
    |> Market.compared(market, today)
    |> Enum.filter(& &1.in_stock)
    |> Enum.group_by(& &1.product_id)
    |> Map.new(fn {product_id, offers} ->
      {product_id,
       %{
         cheapest: Enum.min_by(offers, & &1.price, Decimal),
         domestic: cheapest_at(offers, market, :domestic),
         abroad: cheapest_at(offers, market, :abroad)
       }}
    end)
  end

  # A domestic shop's compared price is its item price (delivery is only added
  # for a shop abroad), so the item field is the "without delivery" figure a
  # lead quotes; an abroad price is the delivered one. The split is the market's
  # own test (`Market.domestic?/2`), the one `compared/3` used, so a shop it kept
  # as domestic is not counted here as a shop abroad.
  defp cheapest_at(offers, market, :domestic) do
    offers
    |> Enum.filter(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(&Map.get(&1, :item_price, &1.price), Decimal, fn -> nil end)
  end

  defp cheapest_at(offers, market, :abroad) do
    offers
    |> Enum.reject(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  defp row(%{product: product, verdict: verdict} = summary, places) do
    cheapest = verdict.cheapest

    %{
      product: product,
      slug: product.slug,
      name: product.name,
      kind: product.kind,
      edition: product.edition,
      set_name: product.set_name,
      price: cheapest.price,
      item_price: cheapest.item_price,
      domestic_price:
        places.domestic && Map.get(places.domestic, :item_price, places.domestic.price),
      abroad_price: places.abroad && places.abroad.price,
      shop: cheapest.shop,
      shop_name: Shops.name(cheapest.shop),
      offer_url: cheapest.url,
      shops: length(verdict.shop_prices),
      status: verdict.status,
      cardmarket_price: summary.cardmarket_price,
      preorder?: summary.preorder?
    }
  end
end
