defmodule TcgCheap.Sealed.SetStock do
  @moduledoc """
  What the region's shops have of each recent set's booster, newest release
  first: the cheapest in-stock offer of the set's own English booster at a
  shop of the market (`domestic`, its item price, so without delivery) and at
  a shop abroad that delivers there (`abroad`, its price with that delivery).
  When no shop has the booster in stock, the same cell shows the cheapest
  pre-order, marked `preorder?: true`; a set with neither keeps its row with
  `last_stocked_on`, the last day the market's stored daily prices had it
  (`TcgCheap.Sealed.DailyPrice` for Poland, else
  `TcgCheap.Sealed.MarketDailyPrice`), nil when those prices never had it.
  A set whose release day is still to come is marked `unreleased?`.

  A set is listed only when the market has seen it: a shop there or delivering
  there has its booster in stock or on pre-order today, or the market's own
  price history has it. The set also needs a release day, unless a pre-order
  is on sale now. That leaves out a catalogue expansion no shop ever offered
  and no price ever reached, and a set whose day the catalogue does not know
  before it appears in a shop.

  The booster is the one `TcgCheap.Sealed.BoosterGuide` calls a set's booster:
  the English product named "<set> Booster", not its sleeved booster or a
  smaller pack. A set the catalogue has no such product for is not listed at
  all, so the rows compare the same product kind on every basis.

  Shared for the cache's lifetime like `TcgCheap.Sealed.BoosterGuide`; the
  read takes the time itself, so one re-run after a shop fetch prices the new
  stock. A pre-order is not in stock, and a set with only pre-orders is not
  sold out.
  """

  import Ecto.Query

  alias TcgCheap.{Repo, Sealed}

  alias TcgCheap.Sealed.{
    Cache,
    DailyPrice,
    Expansions,
    Market,
    MarketDailyPrice,
    Shops
  }

  # The newest sets the page lists: about a year of releases, as many as the
  # booster price page shows.
  @sets 12

  @typedoc """
  One basis' offer: what it costs there, which shop has it, that shop's name
  and country, and whether it is a pre-order rather than stock.
  """
  @type offer :: %{
          price: Decimal.t(),
          shop: String.t(),
          shop_name: String.t(),
          country: String.t() | nil,
          preorder?: boolean()
        }

  @type row :: %{
          id: integer(),
          name: String.t(),
          booster_slug: String.t(),
          released_on: Date.t() | nil,
          domestic: offer() | nil,
          abroad: offer() | nil,
          unreleased?: boolean(),
          last_stocked_on: Date.t() | nil
        }

  @doc """
  The market's recent sets it has seen, newest release first: each with the
  cheapest offer of its booster at home and abroad, in stock or else on
  pre-order, and the last day the market had a set it has nothing of today.
  Shared for the cache's lifetime.
  """
  @spec stock(Market.t()) :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          sets: [row()]
        }
  def stock(%Market{} = market) do
    Cache.fetch({:set_stock, market.code}, fn -> read(market, DateTime.utc_now()) end)
  end

  defp read(market, now) do
    boosters = boosters()
    offers = offers(market, now, boosters)
    history = history(Enum.map(boosters, & &1.id), market)
    today = DateTime.to_date(now)

    sets =
      boosters
      |> Enum.filter(&seen?(&1, offers, history))
      |> Enum.sort_by(&release_key/1, :desc)
      |> Enum.take(@sets)

    %{
      market: market.code,
      currency: market.currency,
      on: today,
      sets: Enum.map(sets, &row(&1, offers, history, today))
    }
  end

  # Every English booster that is a set's own pack, with the release day the
  # catalogue has for its expansion. A set without one stays out: the table's
  # question is about that product, and listing a bundle or an Elite Trainer
  # Box instead would make the rows incomparable.
  defp boosters do
    released = Expansions.released_on()

    Sealed.list_products!(
      query: [
        filter: [edition: :en, kind: :booster],
        select: [:id, :name, :slug, :set_name, :cardmarket_expansion_id]
      ]
    )
    |> Enum.filter(&(&1.set_name && &1.name == &1.set_name <> " Booster"))
    |> Enum.map(&Map.put(&1, :released_on, Map.get(released, &1.cardmarket_expansion_id)))
  end

  # The market has seen the set when a shop it can buy from has the booster,
  # in stock or on pre-order, or when its own price history has it. The set
  # also needs a release day, unless a pre-order is on sale now: a catalogue
  # expansion nobody ever sold and no price ever reached is not this table's
  # news, and a set whose day the catalogue does not know yet is only here
  # because a shop already takes pre-orders for it.
  defp seen?(booster, offers, history) do
    entry = Map.get(offers, booster.id, %{})
    preorder? = entry[:domestic_preorder] || entry[:abroad_preorder]

    (entry[:domestic] || entry[:abroad] || preorder? || Map.has_key?(history, booster.id)) &&
      (booster.released_on != nil or preorder?)
  end

  # Newest release first; a pre-order TCGdex has no set for yet goes last.
  # ISO strings compare as days do, which Date structs (maps) do not.
  defp release_key(booster),
    do: {booster.released_on != nil, booster.released_on && Date.to_iso8601(booster.released_on)}

  defp offers(_market, _now, []), do: %{}

  defp offers(market, now, boosters) do
    now
    |> Sealed.current_offers(Enum.map(boosters, & &1.id),
      select: [:product_id, :in_stock, :preorder, :price, :shop_price, :currency, :market_prices]
    )
    |> Market.compared(market, DateTime.to_date(now))
    |> Enum.group_by(& &1.product_id)
    |> Map.new(fn {product_id, offers} ->
      stock = Enum.filter(offers, &(&1.in_stock and not &1.preorder))
      preorder = Enum.filter(offers, & &1.preorder)

      {product_id,
       %{
         domestic: cheapest_at(stock, market, :domestic, false),
         abroad: cheapest_at(stock, market, :abroad, false),
         domestic_preorder: cheapest_at(preorder, market, :domestic, true),
         abroad_preorder: cheapest_at(preorder, market, :abroad, true)
       }}
    end)
  end

  # A domestic shop's compared price is its item price (delivery is only added
  # for a shop abroad), so the item field is the "without delivery" figure; an
  # abroad price is the delivered one. The split is the market's own test, the
  # one compared/3 used.
  defp cheapest_at(offers, market, :domestic, preorder?) do
    offers
    |> Enum.filter(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(&Map.get(&1, :item_price, &1.price), Decimal, fn -> nil end)
    |> offer(market, preorder?)
  end

  defp cheapest_at(offers, market, :abroad, preorder?) do
    offers
    |> Enum.reject(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
    |> offer(market, preorder?)
  end

  defp offer(nil, _market, _preorder?), do: nil

  defp offer(offer, market, preorder?) do
    price =
      if Market.domestic?(offer.shop, market),
        do: Map.get(offer, :item_price, offer.price),
        else: offer.price

    %{
      price: price,
      shop: offer.shop,
      shop_name: Shops.name(offer.shop),
      country: offer |> Shops.fetch() |> country(),
      preorder?: preorder?
    }
  end

  defp country({:ok, shop}), do: shop.country
  defp country(:error), do: nil

  defp row(booster, offers, history, today) do
    entry = Map.get(offers, booster.id, %{})
    domestic = entry[:domestic] || entry[:domestic_preorder]
    abroad = entry[:abroad] || entry[:abroad_preorder]
    any? = domestic || abroad

    %{
      id: booster.cardmarket_expansion_id,
      name: booster.set_name,
      booster_slug: booster.slug,
      released_on: booster.released_on,
      domestic: domestic,
      abroad: abroad,
      unreleased?: booster.released_on != nil and Date.compare(booster.released_on, today) == :gt,
      last_stocked_on: if(any?, do: nil, else: Map.get(history, booster.id))
    }
  end

  # The last day the market's stored daily prices had each product, by product
  # id; the same rows that select the sets keep the "last seen" day.
  defp history([], _market), do: %{}
  defp history(product_ids, market), do: Map.new(days(product_ids, market))

  # Poland keeps its history in DailyPrice; another market in MarketDailyPrice.
  defp days(product_ids, %Market{code: "pl"}) do
    from(p in DailyPrice,
      where: p.product_id in ^product_ids and not is_nil(p.lowest_price),
      group_by: p.product_id,
      select: {p.product_id, max(p.date)}
    )
    |> Repo.all()
  end

  defp days(product_ids, market) do
    from(p in MarketDailyPrice,
      where:
        p.market == ^market.code and p.product_id in ^product_ids and
          not is_nil(p.lowest_price),
      group_by: p.product_id,
      select: {p.product_id, max(p.date)}
    )
    |> Repo.all()
  end
end
