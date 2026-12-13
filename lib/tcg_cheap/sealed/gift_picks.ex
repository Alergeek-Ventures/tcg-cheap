defmodule TcgCheap.Sealed.GiftPicks do
  @moduledoc """
  What a gift budget buys in a market today: the cheapest English-edition
  in-stock product of each sensible kind (single booster, blister, Booster
  Bundle, Elite Trainer Box, tin, collection, Booster Box), each at the price
  its product page prints (`TcgCheap.Sealed.Market.compared/3`: a shop at
  home's item price, a shop abroad's with its delivery to the market) and
  with the number of boosters it holds when the catalogue records it.

  A shop at home's published delivery and free-delivery threshold stand beside
  that price as "from" figures and are never added to it, as the product page
  shows them; a shop abroad's delivery is already inside the price. A product
  the market cannot price (a shop only listed, a missing rate) is left out of a
  budget: the guide cannot say what it would cost, and a caller must not
  promise a total it does not know.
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
          delivered: Decimal.t() | nil,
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
  among equals. A budget compares delivered prices: a shop at home's item price
  plus the delivery its terms publish, a shop abroad's price with delivery
  already inside. A product whose delivery cannot be known is in no budget.
  Reads the market's offers once for all budgets; shared for the cache's
  lifetime.
  """
  @spec for_budgets([Decimal.t() | integer()], Market.t(), keyword()) :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          budgets: [%{budget: Decimal.t(), picks: [pick()]}]
        }
  def for_budgets(budgets, %Market{} = market, opts \\ []) when is_list(budgets) do
    %{on: on, rows: rows} = candidates(market, opts)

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

  # The cheapest offer of every in-stock product of a gift kind in the
  # market, with what the product page shows beside its price; shared for the
  # cache's lifetime, with the time taken here.
  defp candidates(market, opts) do
    key =
      {:gift_candidates, market.code, sorted(opts[:sets]), Enum.sort(opts[:kinds] || @kinds)}

    Cache.fetch(key, fn -> read_candidates(market, opts) end)
  end

  defp sorted(nil), do: nil
  defp sorted(sets), do: Enum.sort(sets)

  defp read_candidates(market, opts) do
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
      Sealed.list_products!(
        query: [filter: [id: [in: ids], edition: :en, kind: [in: opts[:kinds] || @kinds]]]
      )
      |> Map.new(&{&1.id, &1})

    deliveries = Delivered.deliveries(market)
    sets = opts[:sets]

    rows =
      offers
      |> Enum.filter(fn offer ->
        Map.has_key?(products, offer.product_id) and
          (sets == nil or products[offer.product_id].set_name in sets)
      end)
      |> Enum.group_by(& &1.product_id)
      |> Enum.map(fn {_product_id, offers} -> pick(offers, products, deliveries, market) end)

    %{on: today, rows: rows}
  end

  defp pick(offers, products, deliveries, market) do
    offer = Enum.min_by(offers, & &1.price, Decimal)
    product = Map.fetch!(products, offer.product_id)
    {shipping_from, free_shipping_from} = Map.get(deliveries, offer.shop, {nil, nil})

    %{
      product: product,
      type: BoosterGuide.type(product),
      packs: BoosterGuide.pack_count(product),
      edition: product.edition,
      price: offer.price,
      delivered: delivered(offer, shipping_from, free_shipping_from, market),
      item_price: offer.item_price,
      shipping_from: shipping_from,
      free_shipping_from: free_shipping_from,
      shop: offer.shop,
      shop_name: Shops.name(offer.shop),
      offer_url: offer.url
    }
  end

  # What the buyer pays: a shop abroad's compared price already includes the
  # delivery to the market; a shop at home's adds the delivery it publishes,
  # unless the item reaches its free-delivery threshold. Without either figure
  # the total is unknown, and a budget cannot hold the product.
  defp delivered(offer, shipping_from, free_shipping_from, market) do
    cond do
      not Market.domestic?(offer.shop, market) -> offer.price
      free_delivery?(offer.price, free_shipping_from) -> offer.price
      match?(%Decimal{}, shipping_from) -> Decimal.add(offer.price, shipping_from)
      true -> nil
    end
  end

  defp free_delivery?(price, %Decimal{} = free), do: Decimal.gte?(price, free)
  defp free_delivery?(_price, _none), do: false

  defp picks(rows, %Decimal{} = budget) do
    rows
    |> Enum.filter(&(&1.delivered && Decimal.lte?(&1.delivered, budget)))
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
