defmodule TcgCheap.Sealed.ShopDirectory do
  @moduledoc """
  Where a market buys: the shops at home with what each publishes (its host,
  whether it sells singles, its delivery and free-delivery threshold, a
  pickup city) and how many of its distinct products each has in stock, then
  the shops abroad that deliver there with the delivery price of that
  delivery.

  The counts are the shop's own: the distinct matched products (or cards) of
  its latest fetch, in stock or not. They include a product the market cannot
  price (the shop is only listed for it, or a rate is missing), since the
  shop has it; what the guide prices is the subset
  TcgCheap.Sealed.Market.compared/3 keeps.

  Shops are fixed in code (TcgCheap.Sealed.Shops), so this is the same list
  the guide's offers come from, never a directory of every shop in a country.
  It lists **every configured shop** that takes part in the market, including
  one with no offers today: its counts are then 0, which means "none in its
  latest fetch", not that the shop is gone. sealed_fetched_at and
  singles_fetched_at come from TcgCheap.Sealed.ShopFetch, so a page can tell
  a fetched shop with nothing matched from one the guide has not read for days
  or never read at all.

  singles? says the shop publishes single cards at all; singles_only? that it
  is read only for them (its sealed products are ignored). To say what the
  market has today, filter, do not take the list's length:
  Enum.filter(directory.shops, &(&1.sealed.in_stock > 0)) for a shop with
  sealed stock today, Enum.filter(directory.shops, & &1.singles?) for one
  selling singles, and Enum.filter(directory.shops, & &1.singles_only?) for a
  singles-only shop. shops are those at home, abroad those delivering there.
  """

  import Ecto.Query

  alias TcgCheap.Cards.Guide
  alias TcgCheap.Repo
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Cache, Market, Shops}

  # The state of a kind's last read of a shop: never read, older than the
  # offers' 3 days, or fresh.
  @type read_state :: :never | :stale | :current

  @type counts :: %{offers: non_neg_integer(), in_stock: non_neg_integer()}

  @type delivery_reason :: :stated | :unknown | :listed | :no_rate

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
          delivery:
            %{
              shipping_from: Decimal.t() | nil,
              free_shipping_from: Decimal.t() | nil
            }
            | nil,
          delivery_reason: delivery_reason(),
          sealed: counts(),
          sealed_read: read_state(),
          sealed_fetched_at: DateTime.t() | nil,
          singles: counts(),
          singles_read: read_state(),
          singles_fetched_at: DateTime.t() | nil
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
          delivery_reason: delivery_reason(),
          sealed: counts(),
          sealed_read: read_state(),
          sealed_fetched_at: DateTime.t() | nil,
          singles: counts(),
          singles_read: read_state(),
          singles_fetched_at: DateTime.t() | nil
        }

  @doc """
  Whether any shop takes part in the market at all: a shop at home or one
  whose delivery there is known or at least listed. A market without one has
  no shops page (it would be empty) and no link to it. Needs no data read.
  """
  @spec available?(Market.t()) :: boolean()
  def available?(%Market{} = market),
    do: Enum.any?(Shops.all(), &(Market.terms({:ok, &1}, market) != :absent))

  @doc """
  The market's shops at home (shops) and the shops abroad that deliver to it
  (abroad), each with its distinct products and cards in stock, the state of
  its last read and its delivery, shared for the cache's lifetime. A shop
  abroad whose delivery price the guide does not know comes with
  delivery: nil: it is listed, not priced.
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

  @doc """
  The per-shop counts and last reads every market shares (they are the shops'
  own, not a market's), read once for the cache's lifetime. The read takes the
  time itself: the cache runs it again later, with no reader, and a time kept
  from the first one would keep offers current past the window and disagree
  with the read states beside them.
  """
  @spec counts() :: map()
  def counts do
    Cache.fetch(:shop_counts, fn -> read_counts(DateTime.utc_now()) end)
  end

  defp read(market, now) do
    today = DateTime.to_date(now)
    counts = counts()
    priced = Market.price_terms(market, today)
    single_shops = market |> Shops.singles_shops() |> MapSet.new(& &1.key)

    shops =
      for shop <- Shops.all(), Market.terms({:ok, shop}, market) == :domestic do
        shop_row(shop, single_shops, counts, now, market, today)
      end
      |> Enum.sort_by(& &1.name)

    abroad =
      for shop <- Shops.all(),
          terms = Market.terms({:ok, shop}, market),
          terms != :absent and terms != :domestic do
        abroad_row(shop, terms, priced, single_shops, counts, now, market, today)
      end
      |> sorted_abroad()

    %{
      market: market.code,
      country: market.country,
      currency: market.currency,
      on: today,
      shops: shops,
      abroad: abroad
    }
  end

  # A known delivery first, cheapest first; a shop whose delivery the guide
  # cannot price after them, by name.
  defp sorted_abroad(abroad) do
    {known, unknown} = Enum.split_with(abroad, &(&1.delivery != nil))

    Enum.sort_by(known, & &1.delivery.shipping_from, Decimal) ++
      Enum.sort_by(unknown, & &1.name)
  end

  defp shop_row(shop, single_shops, counts, now, market, today) do
    {delivery, reason} =
      case shop.shipping_from do
        nil ->
          # A shop that publishes only the order value its delivery becomes
          # free from still tells the reader something.
          case Market.free_delivery_from(delivery_terms(shop, nil), market, today) do
            nil -> {nil, :unknown}
            free -> {%{shipping_from: nil, free_shipping_from: free}, :stated}
          end

        shipping ->
          case Market.delivery_cost(delivery_terms(shop, shipping), market, today) do
            nil -> {nil, :no_rate}
            cost -> {cost, :stated}
          end
      end

    %{
      key: shop.key,
      name: shop.name,
      host: shop.host,
      url: "https://" <> shop.host,
      country: shop.country,
      singles?: MapSet.member?(single_shops, shop.key),
      singles_only?: shop.singles_only,
      shipping_from: delivery && delivery.shipping_from,
      free_shipping_from: delivery && delivery.free_shipping_from,
      pickup_city: shop.pickup_city,
      delivery: delivery,
      delivery_reason: reason
    }
    |> put_reads(counts, now)
  end

  defp abroad_row(shop, terms, priced, single_shops, counts, now, market, today) do
    {delivery, reason} =
      case terms do
        :listed ->
          {nil, :listed}

        {:delivered, _delivery} ->
          case Map.get(priced, shop.key) do
            {_item_terms, {_shipping, _free_from}} -> delivery_cost(terms, market, today)
            _absent -> {nil, :no_rate}
          end
      end

    %{
      key: shop.key,
      name: shop.name,
      host: shop.host,
      url: "https://" <> shop.host,
      country: shop.country,
      singles?: MapSet.member?(single_shops, shop.key),
      singles_only?: shop.singles_only,
      delivery: delivery,
      delivery_reason: reason
    }
    |> put_reads(counts, now)
  end

  defp delivery_cost(terms, market, today) do
    case Market.delivery_cost(terms, market, today) do
      nil -> {nil, :no_rate}
      cost -> {cost, :stated}
    end
  end

  # A domestic shop's delivery in its own currency, as if it delivered to the
  # market: Market.delivery_cost/3 converts it or refuses it when a rate is
  # missing.
  defp delivery_terms(shop, shipping) do
    {:delivered,
     %{
       shipping_from: shipping,
       free_shipping_from: shop.free_shipping_from,
       currency: shop.currency
     }}
  end

  defp put_reads(row, counts, now) do
    fetched = counts.fetched

    row
    |> Map.put(:sealed, count_for(counts.sealed, row.key))
    |> Map.put(:singles, count_for(counts.singles, row.key))
    |> put_read(fetched, :sealed, :sealed, row.key, now)
    |> put_read(fetched, :singles, :single, row.key, now)
  end

  # The row's field is `sealed`/`singles`, the fetch marker's kind is
  # `sealed`/`single` (ShopFetch's own word).
  defp put_read(row, fetched, field, kind, key, now) do
    at = fetched |> Map.get(key, %{}) |> Map.get(kind)

    row
    |> Map.put(:"#{field}_fetched_at", at)
    |> Map.put(:"#{field}_read", read_state(at, now))
  end

  defp read_state(nil, _now), do: :never
  defp read_state(at, now), do: if(fresh?(at, now), do: :current, else: :stale)

  defp fresh?(at, now), do: DateTime.diff(now, at) <= Sealed.current_for_seconds()

  defp count_for(counts, key), do: Map.get(counts, key, %{offers: 0, in_stock: 0})

  # Each shop's matched sealed products (distinct, not offers) and how many of
  # them are in stock, from its latest fetch; the cards likewise, then the
  # time of each kind's last successful fetch, even an old one.
  defp read_counts(now) do
    sealed =
      now
      |> Sealed.current_offers(:all, select: [:product_id, :in_stock])
      |> Enum.reduce(%{}, fn offer, acc ->
        if offer.product_id, do: count_offer(acc, offer), else: acc
      end)
      |> Map.new(fn {shop, entry} -> {shop, product_counts(entry)} end)

    singles =
      from(o in Guide.current_query(),
        where: not is_nil(o.card_id),
        group_by: o.shop,
        select:
          {o.shop, count(o.card_id, :distinct), filter(count(o.card_id, :distinct), o.in_stock)}
      )
      |> Repo.all()
      |> Map.new(fn {shop, cards, in_stock} -> {shop, %{offers: cards, in_stock: in_stock}} end)

    %{sealed: sealed, singles: singles, fetched: fetched()}
  end

  defp count_offer(acc, offer) do
    entry = Map.get(acc, offer.shop, %{products: MapSet.new(), in_stock: MapSet.new()})

    entry = %{entry | products: MapSet.put(entry.products, offer.product_id)}

    entry =
      if offer.in_stock,
        do: %{entry | in_stock: MapSet.put(entry.in_stock, offer.product_id)},
        else: entry

    Map.put(acc, offer.shop, entry)
  end

  defp product_counts(%{products: products, in_stock: in_stock}),
    do: %{offers: MapSet.size(products), in_stock: MapSet.size(in_stock)}

  # The last successful fetch of each shop and kind, whatever its age.
  defp fetched do
    from(f in TcgCheap.Sealed.ShopFetch, select: {f.shop, f.kind, f.fetched_at})
    |> Repo.all()
    |> Enum.reduce(%{}, fn {shop, kind, at}, acc ->
      Map.update(acc, shop, %{kind => at}, &Map.put_new(&1, kind, at))
    end)
  end
end
