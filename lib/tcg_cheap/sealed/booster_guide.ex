defmodule TcgCheap.Sealed.BoosterGuide do
  @moduledoc """
  What the guide "Ile kosztuje booster Pokémon?" reads, shared by every
  render for the cache's lifetime: the booster price page's facts
  (`prices/2`), each of those recent sets with its release
  day, booster, Elite Trainer Box and whether it has a Booster Box (`sets`),
  the newest set's products in stock (`latest`) and every recent set's
  products in stock by type (`by_type`, newest set first).

  Every booster summary and every product row also names the cheapest in-stock
  offer of each basis: `domestic`, a shop of the market's own country at its
  item price (no delivery), and `abroad`, a shop abroad with delivery to the
  market, each `%{shop: key, price: Decimal.t()}` or `nil`. Both come from the
  row's own `verdict.shop_prices`, so a lead can say which price is which
  without another read.

  A row names both of its prices. `cheapest` is the one the product page
  prints (`TcgCheap.Sealed.PriceGuide.verdict/4`'s `cheapest`); `typical` is
  the median of each shop's lowest item price, delivery not counted, and is
  nil unless at least `TcgCheap.Sealed.PriceGuide.min_shops/0` shops have the
  product; `typical_source` says where it came from, `:shops` for that
  median (also Cardmarket's reference for a product with fewer shops, but
  then `typical` stays nil rather than pass the reference off as a shop
  price). Each has its `cheapest_per_pack` and `typical_per_pack`. `price` and
  `per_pack` keep the figure the page has always shown: the typical price when
  enough shops have the product, else the cheapest (`few_shops?`).

  Its boosters bought one by one (`loose`) cost as many of its set's single
  boosters at the same kind of price (`single`: typical against typical,
  cheapest against cheapest). Both sides are without delivery, so the box
  stands there at its `item_price`, which differs from `price` where only shops
  abroad have it; `extra` is what the rest of the box costs on
  top, negative when the box is cheaper than its boosters. The cards it
  holds beside them (`cards`) carry their Cardmarket trend in the market's
  currency when we know their Cardmarket product. A set's Booster Box is its
  box of 36 boosters (`booster_box/1`), never an 18-booster half box or a
  case.
  """

  import Ecto.Query

  alias TcgCheap.Cards
  alias TcgCheap.{Repo, Sealed}

  alias TcgCheap.Sealed.{Cache, ExpansionLogo, Market, Product, Stock, Summary}

  # What a set comes out in, without the cases shops order by, decks or
  # loose card sets.
  @kinds [
    :booster,
    :booster_bundle,
    :blister,
    :elite_trainer_box,
    :booster_box,
    :collection,
    :tin
  ]
  @card_types [:promo_card, :oversize_card, :card]
  # Sets on the booster price page: about a year of releases.
  @booster_sets 12

  # A set's Booster Box holds 36 boosters; an 18-booster half box, a case or a
  # display of bundles is another product, whatever a shop calls it.
  @booster_box_boosters 36

  @doc "The booster price guide for Poland, as its page reads it."
  def guide, do: guide(Market.poland())

  @doc """
  The booster price guide for the market, in its currency: the same facts as
  `guide/0` for Poland, read from the shops and prices of that market. Shared
  for the cache's lifetime; the read takes the time itself, so a cache re-run
  after a fetch prices at the new rate and stock.
  """
  @spec guide(Market.t()) :: map()
  def guide(%Market{} = market) do
    Cache.fetch({:booster_guide, market.code}, fn -> read(market, DateTime.utc_now()) end)
  end

  @typedoc """
  The cheapest offer of one basis over the whole page: the summary it prices
  (with its set and verdict), the product, the price on that basis and the
  offer's shop key.
  """
  @type page_offer :: %{
          summary: Summary.t(),
          product: Product.t(),
          price: Decimal.t(),
          shop: String.t()
        }

  @doc """
  Whether a product is a set's own booster: the pack named after its set, not
  the sleeved, fun, promo or jumbo packs the catalogue also types as a
  `booster`.
  """
  @spec regular_booster?(map()) :: boolean()
  def regular_booster?(product),
    do: product.set_name != nil and product.name == product.set_name <> " Booster"

  @doc """
  The booster price page: each English single booster a shop of the market has in
  stock (`boosters`, summaries, newest expansion first, at most #{@booster_sets}),
  the cheapest of them (`cheapest`, nil when none; it carries the same
  `domestic` and `abroad` offers as every summary) and the retail chains'
  deals running today (`retail_deals`).

  `cheapest` is one summary, so its own `domestic` can be nil while another
  set has a domestic offer. The page's cheapest offer of each basis over every
  summary is `cheapest_domestic` and `cheapest_abroad`, each a `page_offer()`
  or nil; a lead that says "only shops abroad have it" reads these, not one
  summary's.
  """
  @spec prices(DateTime.t(), Market.t()) :: %{
          boosters: [Summary.t()],
          cheapest: Summary.t() | nil,
          cheapest_domestic: page_offer() | nil,
          cheapest_abroad: page_offer() | nil,
          retail_deals: list(),
          today: Date.t()
        }
  def prices(%DateTime{} = now, %Market{} = market \\ Market.poland()) do
    today = DateTime.to_date(now)

    boosters =
      [
        query: [
          filter: Stock.in_stock_filter(market, now) ++ [kind: :booster, edition: :en],
          select: Summary.fields(),
          sort: [cardmarket_expansion_id: :desc]
        ],
        load: [:stored_photo_small_url, :stored_photo_card_url, :photo_placeholder]
      ]
      |> Sealed.list_products!()
      |> Enum.filter(&regular_booster?/1)
      |> Summary.list(now, market)
      # `available` is as of the last refresh: keep the ones in stock now.
      |> Enum.filter(&(&1.verdict.cheapest && not &1.preorder?))
      |> Enum.take(@booster_sets)
      |> Enum.map(&with_basis_offers(&1, market))

    %{
      boosters: boosters,
      cheapest: Enum.min_by(boosters, & &1.verdict.cheapest.price, Decimal, fn -> nil end),
      cheapest_domestic: page_offer(boosters, :domestic),
      cheapest_abroad: page_offer(boosters, :abroad),
      retail_deals: retail_deals(market, today),
      today: today
    }
  end

  # The cheapest offer of one basis across every summary on the page, so a
  # summary whose own basis offer is nil cannot hide another set's.
  defp page_offer(boosters, basis) do
    boosters
    |> Enum.filter(& &1[basis])
    |> Enum.min_by(& &1[basis].price, Decimal, fn -> nil end)
    |> case do
      nil ->
        nil

      %{product: product} = summary ->
        %{
          summary: summary,
          product: product,
          price: summary[basis].price,
          shop: summary[basis].shop
        }
    end
  end

  # Retail chains' deals are recorded for Poland only (its shops file holds
  # them); another market has none to show.
  defp retail_deals(%Market{code: "pl"}, today), do: Sealed.list_current_retail_deals!(today)
  defp retail_deals(%Market{}, _today), do: []

  defp read(market, now) do
    page = prices(now, market)
    names = Enum.map(page.boosters, & &1.product.set_name)
    order = names |> Enum.with_index() |> Map.new()

    single =
      Map.new(
        page.boosters,
        &{&1.product.set_name,
         %{typical: item_price(&1), cheapest: &1.verdict.cheapest.item_price}}
      )

    rate = Market.cardmarket_rate(market, page.today)

    products =
      names
      |> set_products(now, market)
      |> Enum.filter(&(&1.verdict.cheapest && not &1.preorder?))
      |> Enum.map(&with_basis_offers(&1, market))
      |> Enum.map(&priced(&1, single))
      |> with_card_values(rate, market)
      |> Enum.sort_by(& &1.price, Decimal)
      |> Enum.sort_by(&order[&1.product.set_name])

    by_set = Enum.group_by(products, & &1.product.set_name)
    latest = List.first(names)

    Map.merge(page, %{
      market: market.code,
      currency: market.currency,
      sets: sets(page.boosters, by_set),
      latest: latest && %{set: latest, products: Map.get(by_set, latest, [])},
      by_type: Enum.group_by(products, & &1.type)
    })
  end

  defp set_products([], _now, _market), do: []

  defp set_products(names, now, %Market{} = market) do
    [
      query: [
        filter:
          Stock.in_stock_filter(market, now) ++
            [edition: :en, set_name: [in: names], kind: [in: @kinds]]
      ],
      load: [:stored_photo_small_url, :stored_photo_card_url, :photo_placeholder]
    ]
    |> Sealed.list_products!()
    |> Summary.list(now, market)
  end

  @doc """
  What kind of box a product is on the guide, by its kind and the name the
  publisher gives each kind of blister, tin and box.
  """
  def type(%{kind: :booster, name: name}),
    do: if(name =~ "Sleeved", do: :sleeved_booster, else: :booster)

  def type(%{kind: :blister, name: name}) do
    cond do
      name =~ "Premium Checklane" -> :premium_checklane
      name =~ ~r/\b3-Pack\b/ -> :three_pack
      name =~ ~r/\b1-Pack\b|Checklane/ -> :blister
      # Two-pack blisters, tech sticker collections.
      true -> :other_blister
    end
  end

  def type(%{kind: :elite_trainer_box, name: name}),
    do: if(name =~ "Pokémon Center", do: :pokemon_center_etb, else: :elite_trainer_box)

  def type(%{kind: :collection, name: name}),
    # A Build & Battle Stadium holds two such boxes and more.
    do: if(name =~ ~r/Build & Battle(?! Stadium)/, do: :build_and_battle, else: :collection)

  def type(%{kind: :tin, name: name}), do: if(name =~ "Mini Tin", do: :mini_tin, else: :tin)
  def type(%{kind: kind}), do: kind

  @doc """
  The Booster Boxes among `products` that hold a whole box's boosters
  (`boosters` from their contents): never a half box, a case or a display of
  bundles.
  """
  @spec booster_boxes([map()]) :: [map()]
  def booster_boxes(products),
    do:
      Enum.filter(
        products,
        &(&1.type == :booster_box and &1.boosters == @booster_box_boosters)
      )

  @doc """
  A set's Booster Box among `products`: its whole box, the one most shops
  have.
  """
  @spec booster_box([map()]) :: map() | nil
  def booster_box(products),
    do: products |> booster_boxes() |> Enum.max_by(&length(&1.verdict.shop_prices), fn -> nil end)

  # The cheapest in-stock offer of each basis, from the shop prices the verdict
  # already holds (no query of its own): at home its item price, without
  # delivery; abroad its price with delivery to the market. A lead quotes one
  # basis, and the row's `cheapest` may be either.
  defp with_basis_offers(%{verdict: verdict} = summary, %Market{} = market) do
    Map.merge(summary, %{
      domestic: basis_offer(verdict.shop_prices, market, :domestic),
      abroad: basis_offer(verdict.shop_prices, market, :abroad)
    })
  end

  defp basis_offer(shop_prices, market, basis) do
    shop_prices
    |> Enum.filter(&(Market.domestic?(&1.shop, market) == (basis == :domestic)))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
    |> case do
      nil -> nil
      %{shop: shop, price: price} -> %{shop: shop, price: price}
    end
  end

  defp price(summary), do: typical(summary) || summary.verdict.cheapest.price

  # The shop median only: Cardmarket's reference for a thin product is not a
  # price the shops have, so the row leaves `typical` unset for it. The guide
  # multiplies a booster's price by a box's boosters, so it takes the median
  # without delivery wherever a shop at home has the product, also when the
  # verdict compares prices with delivery.
  defp typical(%{verdict: %{item_typical: nil}}), do: nil
  defp typical(%{domestic: nil, verdict: %{typical: typical}}), do: typical
  defp typical(%{verdict: %{item_typical: typical}}), do: typical

  # The figure a box and a booster are compared at: the same kind of price,
  # never with delivery.
  defp item_price(%{verdict: %{item_typical: nil, cheapest: cheapest}}), do: cheapest.item_price
  defp item_price(%{verdict: %{item_typical: typical}}), do: typical

  defp typical_source(nil, verdict), do: verdict.typical_source
  defp typical_source(_typical, _verdict), do: :shops

  defp priced(%{product: product, verdict: verdict} = summary, single) do
    price = price(summary)
    item_price = item_price(summary)
    cheapest = verdict.cheapest.price
    typical = typical(summary)
    packs = pack_count(product)
    few_shops? = is_nil(typical)
    {boosters, own_set?} = boosters(product)

    set_booster =
      case Map.get(single, product.set_name) do
        nil -> nil
        prices -> if few_shops?, do: prices.cheapest, else: prices.typical
      end

    loose =
      if (product.kind != :booster and own_set? and boosters) && set_booster,
        do: loose(boosters, set_booster)

    Map.merge(summary, %{
      type: type(product),
      price: price,
      item_price: item_price,
      per_pack: per_pack(price, packs),
      cheapest: cheapest,
      cheapest_per_pack: per_pack(cheapest, packs),
      typical: typical,
      typical_per_pack: per_pack(typical, packs),
      typical_source: typical_source(typical, verdict),
      few_shops?: few_shops?,
      boosters: boosters,
      single: set_booster,
      loose: loose,
      extra: loose && surcharge(item_price, loose),
      items: items(product)
    })
  end

  # The boosters a box holds bought loose: its booster count times the price of
  # one booster of its set, the price the guide compares a box with.
  defp loose(boosters, %Decimal{} = single) when is_integer(boosters) and boosters >= 0,
    do: Decimal.mult(single, boosters)

  # What a box costs over its loose boosters: positive for the extras it adds, a
  # negative amount when the box is cheaper than its boosters bought one by one.
  defp surcharge(%Decimal{} = item_price, %Decimal{} = loose), do: Decimal.sub(item_price, loose)

  defp per_pack(%Decimal{} = price, boosters) when is_integer(boosters) and boosters > 0,
    do: price |> Decimal.div(boosters) |> Decimal.round(2)

  defp per_pack(_price, _boosters), do: nil

  @doc """
  How many boosters a product holds: from its contents or else its name
  ("3-Pack Blister"). Nil where neither records it (a tin, a collection, a
  box the catalogue has no contents for), so the guide does not invent a
  count that varies by product.
  """
  @spec pack_count(%{
          required(:kind) => atom(),
          required(:name) => String.t(),
          optional(atom()) => term()
        }) :: non_neg_integer() | nil
  def pack_count(%{kind: _kind, name: _name} = product), do: product |> boosters() |> elem(0)

  # How many boosters a box holds, and whether they are all its own set's:
  # from its contents, else from its name ("3-Pack Blister").
  defp boosters(%{kind: :booster}), do: {1, true}

  defp boosters(%{contents: %{items: items}, set_name: set}) do
    case Enum.filter(items, &(&1.type == :booster)) do
      [] -> {nil, false}
      packs -> {Enum.sum_by(packs, & &1.quantity), Enum.all?(packs, &(&1.name in [nil, set]))}
    end
  end

  defp boosters(%{name: name}) do
    case Regex.run(~r/\b(\d+)-Pack\b/, name) do
      [_, count] -> {String.to_integer(count), true}
      nil -> {nil, false}
    end
  end

  # What a box holds beside its boosters; a single booster's contents are
  # its own cards.
  defp items(%{kind: :booster}), do: []
  defp items(%{contents: %{items: items}}), do: Enum.reject(items, &(&1.type == :booster))
  defp items(_product), do: []

  # Each card a box holds beside its boosters, with its Cardmarket trend in
  # the market's currency when known (nil otherwise).
  defp with_card_values(boxes, rate, %Market{} = market) do
    ids =
      for box <- boxes,
          item <- box.items,
          item.type in @card_types and item.cardmarket_id,
          uniq: true,
          do: item.cardmarket_id

    trends =
      Cards.Price
      |> where([price], price.cardmarket_id in ^ids)
      |> select([price], {price.cardmarket_id, price.trend})
      |> Repo.all()
      |> Map.new()

    Enum.map(boxes, fn box ->
      cards =
        for item <- box.items, item.type in @card_types do
          %{
            item: item,
            value: Market.in_market(Map.get(trends, item.cardmarket_id), rate, market)
          }
        end

      Map.put(box, :cards, cards)
    end)
  end

  # Each set on the booster price page: its release day, booster, own Elite
  # Trainer Box in stock, whether the catalogue has a Booster Box of it (a
  # special set has none) and how many tins and collections it has.
  defp sets(boosters, by_set) do
    names = Enum.map(boosters, & &1.product.set_name)

    released =
      Cards.Set
      |> where([set], set.language == "en" and set.name in ^names)
      |> select([set], {set.name, set.released_on})
      |> Repo.all()
      |> Map.new()

    kinds =
      Product
      |> where([p], p.edition == :en and p.set_name in ^names)
      |> where([p], p.kind in [:booster_box, :tin, :collection])
      |> group_by([p], [p.set_name, p.kind])
      |> select([p], {{p.set_name, p.kind}, count(p.id)})
      |> Repo.all()
      |> Map.new()

    logos = ExpansionLogo.mirrored_urls()

    Enum.map(boosters, fn booster ->
      set = booster.product.set_name

      %{
        name: set,
        released_on: Map.get(released, set),
        logo: Map.get(logos, booster.product.cardmarket_expansion_id),
        booster: booster,
        etb:
          Enum.find(
            Map.get(by_set, set, []),
            &(&1.product.name == set <> " Elite Trainer Box")
          ),
        booster_box?: Map.has_key?(kinds, {set, :booster_box}),
        tins: Map.get(kinds, {set, :tin}, 0),
        collections: Map.get(kinds, {set, :collection}, 0)
      }
    end)
  end
end
