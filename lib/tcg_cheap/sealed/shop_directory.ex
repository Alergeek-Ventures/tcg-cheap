defmodule TcgCheap.Sealed.ShopDirectory do
  @moduledoc """
  Where a market buys: the shops at home with what each publishes (its host,
  whether it sells singles, its delivery and free-delivery threshold, a
  pickup city) and how many matched offers of each it has in stock, then the
  shops abroad that deliver there with the delivery price of that delivery.

  The counts are the shop's own: its matched offers from its latest fetch, in
  stock or not. They include an offer the market cannot price (the shop is
  only listed for it, or a rate is missing), since the shop has it; what the
  guide prices is the subset `TcgCheap.Sealed.Market.compared/3` keeps.

  Shops are fixed in code (`TcgCheap.Sealed.Shops`), so this is the same list
  the guide's offers come from, never a directory of every shop in a country.
  It lists **every configured shop** that takes part in the market, including
  one with no offers today: its counts are then 0, which means "none in its
  latest fetch", not that the shop is gone.

  `singles?` says the shop publishes single cards at all; `singles_only?` that
  it is read only for them (its sealed products are ignored). To say what the
  market has today, filter, do not take the list's length:
  `Enum.filter(directory.shops, &(&1.sealed.in_stock > 0))` for a shop with
  sealed stock today, `Enum.filter(directory.shops, & &1.singles?)` for one
  selling singles, and `Enum.filter(directory.shops, & &1.singles_only?)` for a
  singles-only shop. `shops` are those at home, `abroad` those delivering
  there.
  """

  import Ecto.Query

  alias TcgCheap.Cards.Guide
  alias TcgCheap.Repo
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Cache, Market, Shops}

  @type counts :: %{offers: non_neg_integer(), in_stock: non_neg_integer()}

  @type shop :: %{
          key: String.t(),
          name: String.t(),
          host: String.t(),
          url: String.t(),
          country: String.t(),
          singles?: boolean(),
          singles_only?: boolean(),
          shipping_from: Decimal.t() | nil,
          free_shipping_from: Decimal.t() | nil,
          pickup_city: String.t() | nil,
          sealed: counts(),
          singles: counts()
        }

  @type abroad :: %{
          key: String.t(),
          name: String.t(),
          host: String.t(),
          url: String.t(),
          country: String.t(),
          singles?: boolean(),
          singles_only?: boolean(),
          delivery: %{shipping_from: Decimal.t(), free_shipping_from: Decimal.t() | nil} | nil,
          sealed: counts(),
          singles: counts()
        }

  @doc """
  The market's shops at home (`shops`) and the shops abroad that deliver to
  it (`abroad`), each with its matched offers in stock, shared for the cache's
  lifetime. A shop abroad whose delivery price the guide does not know comes
  with `delivery: nil`: it is listed, not priced.
  """
  @spec directory(Market.t()) :: %{
          market: String.t(),
          country: String.t(),
          currency: String.t(),
          on: Date.t(),
          shops: [shop()],
          abroad: [abroad()]
        }
  def directory(%Market{} = market) do
    Cache.fetch({:shop_directory, market.code}, fn ->
      read(market, DateTime.utc_now())
    end)
  end

  defp read(market, now) do
    today = DateTime.to_date(now)
    sealed = sealed_counts(now)
    singles = single_counts()
    priced = Market.price_terms(market, today)
    single_shops = market |> Shops.singles_shops() |> MapSet.new(& &1.key)

    shops =
      for shop <- Shops.all(), Market.terms({:ok, shop}, market) == :domestic do
        shop_row(shop, single_shops, sealed, singles)
      end
      |> Enum.sort_by(& &1.name)

    abroad =
      for shop <- Shops.all(),
          terms = Market.terms({:ok, shop}, market),
          terms != :absent and terms != :domestic do
        abroad_row(shop, priced, single_shops, sealed, singles)
      end
      |> Enum.sort_by(&{&1.delivery == nil, &1.name})

    %{
      market: market.code,
      country: market.country,
      currency: market.currency,
      on: today,
      shops: shops,
      abroad: abroad
    }
  end

  defp shop_row(shop, single_shops, sealed, singles) do
    %{
      key: shop.key,
      name: shop.name,
      host: shop.host,
      url: "https://" <> shop.host,
      country: shop.country,
      singles?: MapSet.member?(single_shops, shop.key),
      singles_only?: shop.singles_only,
      shipping_from: shop.shipping_from,
      free_shipping_from: shop.free_shipping_from,
      pickup_city: shop.pickup_city,
      sealed: Map.get(sealed, shop.key, %{offers: 0, in_stock: 0}),
      singles: Map.get(singles, shop.key, %{offers: 0, in_stock: 0})
    }
  end

  defp abroad_row(shop, priced, single_shops, sealed, singles) do
    %{
      key: shop.key,
      name: shop.name,
      host: shop.host,
      url: "https://" <> shop.host,
      country: shop.country,
      singles?: MapSet.member?(single_shops, shop.key),
      singles_only?: shop.singles_only,
      delivery: delivery(priced, shop.key),
      sealed: Map.get(sealed, shop.key, %{offers: 0, in_stock: 0}),
      singles: Map.get(singles, shop.key, %{offers: 0, in_stock: 0})
    }
  end

  # The shop's delivery to the market, as `Market.price_terms/2` converts it
  # (the same figure it adds to the shop's prices); nil for a shop only listed
  # there or one whose delivery cannot be priced.
  defp delivery(priced, key) do
    case Map.get(priced, key) do
      {_item_terms, {shipping, free_from}} ->
        %{shipping_from: shipping, free_shipping_from: free_from}

      _absent ->
        nil
    end
  end

  # Each shop's matched sealed offers, in stock or not, from its latest fetch.
  defp sealed_counts(now) do
    now
    |> Sealed.current_offers(:all, select: [:product_id, :in_stock])
    |> Enum.reduce(%{}, fn offer, acc ->
      if offer.product_id, do: count_offer(acc, offer), else: acc
    end)
  end

  defp count_offer(acc, offer) do
    entry = Map.get(acc, offer.shop, %{offers: 0, in_stock: 0})

    entry = %{entry | offers: entry.offers + 1}
    entry = if offer.in_stock, do: %{entry | in_stock: entry.in_stock + 1}, else: entry

    Map.put(acc, offer.shop, entry)
  end

  # Each shop's matched single-card offers, in stock or not, from its latest
  # fetch.
  defp single_counts do
    from(o in Guide.current_query(),
      where: not is_nil(o.card_id),
      group_by: o.shop,
      select: {o.shop, count(o.id), filter(count(o.id), o.in_stock)}
    )
    |> Repo.all()
    |> Map.new(fn {shop, offers, in_stock} ->
      {shop, %{offers: offers, in_stock: in_stock}}
    end)
  end
end
