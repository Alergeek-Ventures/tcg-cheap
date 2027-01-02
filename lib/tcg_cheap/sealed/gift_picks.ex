defmodule TcgCheap.Sealed.GiftPicks do
  @moduledoc """
  What a gift budget buys in a market today: the cheapest English-edition
  in-stock product of each sensible kind (single booster, blister, Booster
  Bundle, Elite Trainer Box, tin, collection, Booster Box), each at its lowest
  price with delivery (`TcgCheap.Sealed.Market.delivered_price/2`) and with the
  number of boosters it holds when the catalogue records it.

  That delivery is the shop's cheapest, so the price is a "from" figure: a
  heavier parcel can cost more. An offer whose delivery or price in the market
  is unknown is left out, and so is a product with no other: the guide cannot
  say what it would cost.
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{BoosterGuide, Cache, Delivered, Market, Shops}

  @kinds [
    :booster,
    :blister,
    :booster_bundle,
    :elite_trainer_box,
    :tin,
    :collection,
    :booster_box
  ]

  @type pick :: %{
          product: map(),
          type: atom(),
          packs: non_neg_integer() | nil,
          edition: atom() | nil,
          price: Decimal.t(),
          delivered: Decimal.t(),
          item_price: Decimal.t(),
          shipping_from: Decimal.t() | nil,
          free_shipping_from: Decimal.t() | nil,
          shop: String.t(),
          shop_name: String.t(),
          offer_url: String.t() | nil,
          options: pos_integer()
        }

  @doc """
  The cheapest in-stock product of each kind within each of `budgets`, most
  boosters first (a kind with no boosters last), dearest delivered price first
  among equals. Reads the market's offers once for all budgets; shared for the
  cache's lifetime.
  """
  @spec for_budgets([Decimal.t() | integer()], Market.t()) :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          budgets: [%{budget: Decimal.t(), picks: [pick()]}]
        }
  def for_budgets(budgets, %Market{} = market) when is_list(budgets) do
    %{on: on, rows: rows} = candidates(market)

    %{
      market: market.code,
      currency: market.currency,
      on: on,
      budgets:
        Enum.map(budgets, fn value ->
          budget = budget(value)
          %{budget: budget, picks: picks(rows, budget)}
        end)
    }
  end

  defp budget(%Decimal{} = budget), do: budget
  defp budget(value) when is_integer(value), do: Decimal.new(value)

  # The offer of every in-stock product of a gift kind in the market that costs
  # the least with delivery, with the shop's delivery terms; shared for the
  # cache's lifetime, with the time taken here.
  defp candidates(market) do
    Cache.fetch({:gift_candidates, market.code}, fn -> read_candidates(market) end)
  end

  defp read_candidates(market) do
    now = DateTime.utc_now()
    today = DateTime.to_date(now)

    offers =
      now
      |> Sealed.current_offers(:all,
        select: [:product_id, :url, :in_stock, :price, :shop_price, :currency, :market_prices]
      )
      |> Enum.filter(& &1.product_id)
      |> Market.compared(market, today)
      |> Enum.filter(& &1.in_stock)

    ids = offers |> Enum.map(& &1.product_id) |> Enum.uniq()

    products =
      Sealed.list_products!(query: [filter: [id: [in: ids], edition: :en, kind: [in: @kinds]]])
      # A fun or promo pack of a few cards is no "single booster".
      |> Enum.reject(&(BoosterGuide.type(&1) == :booster and !BoosterGuide.regular_booster?(&1)))
      |> Map.new(&{&1.id, &1})

    deliveries = Delivered.deliveries(market)

    rows =
      offers
      |> Enum.filter(&Map.has_key?(products, &1.product_id))
      |> Enum.map(&Map.put(&1, :delivered, Market.delivered_price(&1, market)))
      |> Enum.filter(& &1.delivered)
      |> Enum.group_by(& &1.product_id)
      |> Enum.map(fn {_product_id, offers} -> pick(offers, products, deliveries) end)

    %{on: today, rows: rows}
  end

  defp pick(offers, products, deliveries) do
    offer = Enum.min_by(offers, & &1.delivered, Decimal)
    product = Map.fetch!(products, offer.product_id)
    {shipping_from, free_shipping_from} = Map.get(deliveries, offer.shop, {nil, nil})

    %{
      product: product,
      type: BoosterGuide.type(product),
      packs: BoosterGuide.pack_count(product),
      edition: product.edition,
      price: offer.price,
      delivered: offer.delivered,
      item_price: offer.item_price,
      shipping_from: shipping_from,
      free_shipping_from: free_shipping_from,
      shop: offer.shop,
      shop_name: Shops.name(offer.shop),
      offer_url: offer.url
    }
  end

  defp picks(rows, %Decimal{} = budget) do
    rows
    |> Enum.filter(&Decimal.lte?(&1.delivered, budget))
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, group} ->
      best = Enum.min_by(group, & &1.delivered, Decimal)
      options = group |> Enum.uniq_by(& &1.product.id) |> length()
      Map.merge(best, %{type: type, options: options})
    end)
    |> Enum.sort_by(& &1.delivered, {:desc, Decimal})
    |> Enum.sort_by(fn pick -> if(pick.packs, do: -pick.packs, else: 0) end)
  end
end
