defmodule TcgCheap.Sealed.Delivered do
  @moduledoc """
  Each in-stock offer of a sealed product in a market, at the price its
  product page prints for that shop (`TcgCheap.Sealed.Market.compared/3`): a
  shop at home's item price, a shop abroad's with its delivery to the market.

  The shop's published delivery from its own terms (`shipping_from`) and the
  order value from which it is free (`free_shipping_from`) stand beside that
  price as "from" figures and are never added to it: the product page shows
  them that way, and a delivery price is often for another parcel. An offer
  the market cannot price is left out, so an unknown delivery is never shown
  as free.
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Market, Shop, Shops}

  @type row :: %{
          shop: String.t(),
          shop_name: String.t(),
          offer_url: String.t() | nil,
          item_price: Decimal.t(),
          price: Decimal.t(),
          delivery_from: Decimal.t() | nil,
          free_shipping_from: Decimal.t() | nil
        }

  @type result :: %{
          product: map(),
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          offers: [row()]
        }

  @doc """
  Each in-stock offer of the product in the market, cheapest price first.
  Read for the page that asks for it, not shared: one product's offers are one
  indexed query.
  """
  @spec offers(map(), Market.t()) :: result()
  def offers(%{id: _} = product, %Market{} = market) do
    now = DateTime.utc_now()
    today = DateTime.to_date(now)

    offers =
      now
      |> Sealed.current_offers([product.id],
        select: [:product_id, :url, :in_stock, :price, :shop_price, :currency, :market_prices]
      )
      |> Market.compared(market, today)
      |> Enum.filter(& &1.in_stock)

    deliveries = deliveries(market, today)

    %{
      product: product,
      market: market.code,
      currency: market.currency,
      on: today,
      offers:
        offers
        |> Enum.map(&row(&1, deliveries))
        |> Enum.sort_by(& &1.price, Decimal)
    }
  end

  @doc """
  The delivery each shop of the market publishes there, as
  `{shipping_from, free_shipping_from}` by shop key, for a read that prices
  many offers from the same shops. A shop at home's is its own; a shop
  abroad's is the delivery `TcgCheap.Sealed.Market.price_terms/2` prices into
  the market's currency for it. Read once for all shops, with one lookup per
  currency, never once per offer.
  """
  @spec deliveries(Market.t(), Date.t()) :: %{
          String.t() => {Decimal.t() | nil, Decimal.t() | nil}
        }
  def deliveries(%Market{} = market, %Date{} = today) do
    priced = Market.price_terms(market, today)

    Map.new(Shops.keys(), &{&1, delivery(&1, market, priced)})
  end

  defp row(offer, deliveries) do
    {delivery_from, free_shipping_from} = Map.get(deliveries, offer.shop, {nil, nil})

    %{
      shop: offer.shop,
      shop_name: Shops.name(offer.shop),
      offer_url: offer.url,
      item_price: offer.item_price,
      price: offer.price,
      delivery_from: delivery_from,
      free_shipping_from: free_shipping_from
    }
  end

  defp delivery(shop, market, priced) do
    if Market.domestic?(shop, market) do
      case Shops.fetch(shop) do
        {:ok, %Shop{shipping_from: shipping, free_shipping_from: free}} -> {shipping, free}
        :error -> {nil, nil}
      end
    else
      case Map.get(priced, shop) do
        {_item_terms, {shipping, free}} -> {shipping, free}
        _absent -> {nil, nil}
      end
    end
  end
end
