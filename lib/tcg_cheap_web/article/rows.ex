defmodule TcgCheapWeb.Article.Rows do
  @moduledoc """
  The rows the shared article layouts read, built once from the guide's own
  reads: the booster guide's price page, the dearest-card ranking, the card
  value spread and the shop directory.

  A row is plain data - a `Date`, `Decimal` amounts, counts, shop keys and
  names, paths and photos - never a formatted price or a composed label. The
  layout (`TcgCheapWeb.Article.Layouts`) writes the numbers in the region's
  currency and language, and the region's article supplies the words.

  The row shapes are the layout's (`TcgCheapWeb.Article.Layouts`): a product
  row is a newest-set product with its cheapest in-stock offer, a card row is
  one ranking or example card, and a shop row is a directory row with its
  stock and delivery in the market's currency. Every read here is the same
  cached one the guide's own pages use, and the counts are today's.
  """

  alias TcgCheap.Cards.{Expensive, Graded, Guide, Priciest, Value}
  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{
    BoosterGuide,
    Cache,
    Catalogue,
    Expansions,
    Market,
    ProductList,
    RetailDeal,
    SetPage,
    SetStock,
    ShopDirectory,
    Shops,
    Summary
  }

  alias TcgCheapWeb.{Article, ListingComponents, OfferComponents, Paths}

  # The kinds the newest set is compared in, in the order a buyer reads them.
  # The guide's kinds the newest set is compared in, in the order a buyer reads
  # them (`BoosterGuide.type/1` names them).
  @shown_kinds [:booster, :booster_bundle, :elite_trainer_box, :booster_box]

  # The kinds a reader orders from abroad: the pack itself and the boxes a set
  # comes in beside it, up to the Booster Box.
  @abroad_kinds [:booster, :booster_bundle, :elite_trainer_box, :booster_box]

  # The chip names the shops with the most products, not every shop with stock:
  # a market with fourteen of them filled a phone's half cell with names the
  # shop rows under it repeat with each shop's stock and delivery.
  @chip_shops 3
  @card_rows 10
  @example_cards 3
  # How deep the value page reads the trend ranking for its dearest example:
  # the top card with a shop offer can sit past the first few.
  @dear_scan 25

  @doc """
  The booster page's rows for the market: its day, the cheapest booster (a home
  shop first), the newest set's name, that set's products in stock, the tile
  row (the cheapest booster, then the newest set's Bundle, ETB and Booster
  Box) and one row per set with its cheapest booster and shop count.
  """
  @spec booster_prices(TcgCheapWeb.Region.t()) :: TcgCheapWeb.Article.Layouts.booster_rows()
  def booster_prices(%TcgCheapWeb.Region{} = region) do
    page = BoosterGuide.guide(region.market)
    newest = List.first(page.boosters)

    cheapest = page.cheapest_domestic || page.cheapest_abroad

    %{
      today: page.today,
      cheapest: cheapest_offer(cheapest, region),
      abroad: cheapest_offer(page.cheapest_abroad, region),
      newest: newest && newest.product.set_name,
      products: products(page, region),
      tiles: tiles(cheapest, page, region),
      sets: Enum.map(page.boosters, &set_row(region, &1))
    }
  end

  # The kinds a coming set is taken on pre-order in, in the order a buyer
  # reads them: the pack itself first, then the boxes it comes in beside it,
  # a blister last.
  @preorder_kinds [
    :booster,
    :booster_bundle,
    :build_and_battle,
    :elite_trainer_box,
    :booster_box,
    :blister
  ]

  # How many released sets the releases page lists under its last releases.
  @recent_releases 6

  @doc """
  The releases page's rows for the market: every coming set with a known
  release day, nearest first, each with the cheapest pre-order of every kind a
  shop takes pre-orders for and the shops taking them; the next set; and the
  newest released sets the market's shops have had (`TcgCheap.Sealed.SetStock`)
  with today's cheapest in-stock booster, nil when no shop has one in stock.

  The days are the publisher days of TcgCheap.Sealed.Expansions. A set's
  pre-orders are its set page's own product read (ProductList.browse/4 for the
  expansion, which rates a product with only pre-orders on those), so the page
  quotes the figures the set page does.
  """
  @spec releases(TcgCheapWeb.Region.t()) :: TcgCheapWeb.Article.Layouts.releases_rows()
  def releases(%TcgCheapWeb.Region{} = region) do
    market = region.market
    now = DateTime.utc_now()
    today = DateTime.to_date(now)
    names = Expansions.names()

    recent =
      for %{released_on: %Date{} = day} = set <- SetStock.stock(market).sets,
          not Date.after?(day, today),
          do: recent_set(set, region)

    upcoming =
      for({id, day} <- Expansions.released_on(), names[id], Date.after?(day, today)) do
        %{id: id, name: names[id], released_on: day}
      end
      |> Enum.sort_by(& &1.released_on, Date)
      |> Enum.flat_map(&upcoming_set(&1, region, now))

    %{
      today: today,
      next: List.first(upcoming),
      upcoming: upcoming,
      recent: Enum.take(recent, @recent_releases)
    }
  end

  defp released_set(%{id: id, name: name, released_on: day}, region) do
    %{
      name: name,
      released_on: day,
      path: Paths.page_path(region, {:expansion, Catalogue.slug(name, id)})
    }
  end

  # A coming set's pre-orders from its set page's product read: the cheapest
  # of each kind, and every shop taking one. Whatever a shop sells of a set that
  # is not out yet is a pre-order, also where the shop calls it stock. A set
  # without English products (a Japanese one) is not a release here.
  defp upcoming_set(%{id: id} = set, region, now) do
    {summaries, _more?, _count} =
      ProductList.browse(
        %{query: "", kind: nil, edition: :en, expansion: id},
        0,
        now,
        region.market
      )

    preordered = Enum.filter(summaries, & &1.verdict.cheapest)

    tiles =
      @preorder_kinds
      |> Enum.map(&cheapest_preorder(preordered, &1))
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&product_row(&1, region))

    shops =
      preordered
      |> Enum.flat_map(& &1.verdict.shop_prices)
      |> MapSet.new(& &1.shop)
      |> MapSet.size()

    if summaries == [],
      do: [],
      else: [Map.merge(released_set(set, region), %{tiles: tiles, preorder_shops: shops})]
  end

  # The cheapest pre-order of one kind: a set's own booster pack, never a
  # sleeved or fun one; its whole Booster Box, never a half box named by the
  # smaller count.
  defp cheapest_preorder(summaries, :booster) do
    summaries
    |> Enum.filter(&BoosterGuide.regular_booster?(&1.product))
    |> cheapest_summary()
  end

  defp cheapest_preorder(summaries, :booster_box) do
    summaries
    |> Enum.filter(&(&1.product.kind == :booster_box and not half_box?(&1.product.name)))
    |> cheapest_summary()
  end

  # The catalogue files it under collections.
  defp cheapest_preorder(summaries, :build_and_battle) do
    summaries
    |> Enum.filter(&(BoosterGuide.type(&1.product) == :build_and_battle))
    |> cheapest_summary()
  end

  defp cheapest_preorder(summaries, kind) do
    summaries
    |> Enum.filter(&(&1.product.kind == kind))
    |> cheapest_summary()
  end

  defp cheapest_summary(summaries) do
    Enum.min_by(summaries, & &1.verdict.cheapest.price, Decimal, fn -> nil end)
  end

  defp recent_set(set, region),
    do: set |> released_set(region) |> Map.put(:booster, in_stock_booster(set, region))

  # The set's cheapest booster in stock today, on SetStock's basis (a home
  # shop first): a pre-order is not stock, so a set with only pre-orders, or
  # none at all, keeps no booster.
  defp in_stock_booster(%{} = set, region) do
    [set.domestic, set.abroad]
    |> Enum.find(&(&1 && not &1.preorder?))
    |> stock_offer(region)
  end

  defp stock_offer(nil, _region), do: nil

  defp stock_offer(%{price: price, shop: shop}, region) do
    %{
      set: nil,
      product: nil,
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      path: nil
    }
  end

  @doc """
  One booster of each edition for the edition comparison: the cheapest booster
  the market prices in stock and whose picture the catalogue holds, with that
  picture as its product page shows it, the shop's price on the row's own basis
  and the product's own page. When no booster of the edition is both, the
  cheapest in-stock one without a picture keeps its name and price alone
  (`image: nil`); an edition no shop has in stock is left out (`nil`). Shared
  for the cache's lifetime, like every read here.
  """
  @spec edition_pair(TcgCheapWeb.Region.t()) :: %{en: map() | nil, ja: map() | nil}
  def edition_pair(%TcgCheapWeb.Region{} = region) do
    Cache.fetch({__MODULE__, :edition_pair, region.market.code}, fn ->
      read_edition_pair(region)
    end)
  end

  defp read_edition_pair(region) do
    market = region.market
    now = DateTime.utc_now()

    products =
      Sealed.list_products!(
        query: [
          filter: [kind: :booster, edition: [in: [:en, :ja]]],
          select: Summary.fields()
        ],
        load: [:stored_photo_small_url, :photo_placeholder]
      )
      # The comparison is of one set's own booster pack on each side, not of
      # the smaller, sleeved or fun packs the catalogue also types as boosters.
      |> Enum.filter(&BoosterGuide.regular_booster?/1)

    offers =
      now
      |> Sealed.current_offers(Enum.map(products, & &1.id),
        select: [:product_id, :in_stock, :price, :shop_price, :currency, :market_prices]
      )
      |> Market.compared(market, DateTime.to_date(now))
      |> Enum.filter(& &1.in_stock)
      |> Enum.group_by(& &1.product_id)
      |> Map.new(fn {product_id, offers} ->
        {product_id, Enum.min_by(offers, & &1.price, Decimal)}
      end)

    %{
      en: edition_booster(products, offers, region, :en),
      ja: edition_booster(products, offers, region, :ja)
    }
  end

  # In stock with a picture first, then in stock without one: the page leaves
  # out an edition whose boosters no shop has in stock, and a name alone is
  # better than a tile of something nobody sells.
  defp edition_booster(products, offers, region, edition) do
    rows =
      products
      |> Enum.filter(&(&1.edition == edition))
      |> Enum.map(&edition_row(&1, Map.get(offers, &1.id), region))
      |> Enum.filter(& &1.stocked)

    pictured = rows |> Enum.filter(& &1.image) |> cheapest_row()

    pictured || cheapest_row(rows)
  end

  defp cheapest_row([]), do: nil

  defp cheapest_row(rows) do
    priced = Enum.filter(rows, & &1.price)

    case priced do
      [] -> Enum.min_by(rows, & &1.name)
      priced -> Enum.min_by(priced, & &1.price, Decimal)
    end
  end

  defp edition_row(product, offer, region) do
    %{
      edition: product.edition,
      name: product.name,
      path: product_path(region, product),
      price: offer && offer.price,
      shop: offer && offer.shop,
      basis: offer && basis(offer.shop, region.market),
      stocked: offer != nil,
      image: product.stored_photo_small_url,
      placeholder: product.photo_placeholder
    }
  end

  @doc """
  The dearest-cards page's rows for the market, at most `limit` cards: the
  ranking's day and basis, the cards ranked by Cardmarket's trend with the
  cheapest shop offer beside each, the market's graded and raw offer counts,
  the shops that sell singles and the two guide pages beside the note.
  """
  @spec expensive_cards(TcgCheapWeb.Region.t(), keyword()) ::
          TcgCheapWeb.Article.Layouts.card_ranking_rows()
  def expensive_cards(%TcgCheapWeb.Region{} = region, opts \\ []) do
    limit = Keyword.get(opts, :limit, @card_rows)
    priciest = Priciest.trend_market(region.market, limit: limit)
    graded = Graded.graded(region.market)
    directory = ShopDirectory.directory(region.market)
    singles = singles(directory.shops)
    collisions = card_collisions(priciest.cards)

    %{
      today: priciest.on,
      basis: priciest.basis,
      cards: Enum.map(priciest.cards, &card_row(&1, region, collisions)),
      graded: graded.graded,
      raw: graded.raw,
      shops_total: directory.shops |> read_shops(:singles) |> length(),
      singles_shops: Enum.map(singles, & &1.name),
      cards_path: Paths.page_path(region, :cards),
      card_value_path: Article.path(region, :card_value)
    }
  end

  @doc """
  The card value page's rows for the market: the spread's day and basis, the
  spread itself, a few example cards, and the guide pages the page links.

  A value page asks for the one example rule with `examples: :rule`: a cheap
  card near the spread's median, a middle one near its ninetieth percentile,
  all three from the spread's own in-stock read, headed by the cheapest
  offer the spread counts (a shop at home where the market has its own); only when the spread names no dearest card
  does the dearest card of the trend ranking with a shop offer stand in, and
  the trend alone, with the no-shop wording, only when no read prices it at
  a shop. The spread prints no empty band at either end of
  its range.
  """
  @spec card_value(TcgCheapWeb.Region.t(), keyword()) ::
          TcgCheapWeb.Article.Layouts.value_rows()
  def card_value(%TcgCheapWeb.Region{} = region, opts \\ []) do
    value = Value.guide(region.market)
    examples = Keyword.get(opts, :examples, :typical)

    %{
      today: (value.spread && value.spread.on) || Date.utc_today(),
      basis: value.basis,
      spread: value.spread && trim_empty_bands(value.spread),
      cards: shelf(card_examples(value, region, examples)),
      cards_path: Paths.page_path(region, :cards),
      priciest_path: Paths.page_path(region, :expensive_cards),
      scanner_path: Paths.scanner(),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  @doc """
  One card from the catalogue from before the Sword & Shield era, the oldest one
  the catalogue prices and pictures, as a card row: a page about old cards shows
  what an old card is. `nil` when the catalogue has no such card.
  """
  @spec old_card_example(TcgCheapWeb.Region.t()) :: map() | nil
  def old_card_example(%TcgCheapWeb.Region{} = region) do
    case Priciest.oldest_card(region.market) do
      nil ->
        nil

      row ->
        id = row.set.cardmarket_expansion_id
        collisions = Guide.collisions([id], [row.card.number])

        %{
          name: row.card.name,
          set: row.set.name,
          meta: [row.card.rarity, row.card.number, row.set.name],
          price: row.price,
          offer_price: nil,
          shop_name: nil,
          basis: nil,
          delivery: nil,
          cardmarket: row.cardmarket,
          image: row.image,
          path: Paths.localize(region, Guide.path(row.card, row.set.name, id, collisions))
        }
    end
  end

  @doc """
  The where-to-buy page's rows for the market: the shops with stock, the
  cheapest booster, Bundle and Elite Trainer Box, the delivery floors, the home
  shops in order of stock and the shops abroad that deliver there.

  Every shop with stock is listed, and every shop abroad that publishes a
  delivery price; the layout folds the rows past the fifth. `:shops` and
  `:abroad` are a caller's own cap. The home shops are those with sealed
  products, as the page is about them; `stock: :any` counts and lists the shops
  with only single cards too, for a page about any order's delivery.

  `abroad` counts the shops abroad whose delivery price to the market is known,
  the same count the buying-abroad page prints, and `abroad_total` every shop
  abroad that ships here; `unpriced_abroad` is the difference between them,
  because only a price with a delivery rate can be compared with a home shop's.
  A shop abroad without current offers is in none of them.
  """
  @spec where_to_buy(TcgCheapWeb.Region.t(), keyword()) :: TcgCheapWeb.Article.Layouts.buy_rows()
  def where_to_buy(%TcgCheapWeb.Region{} = region, opts \\ []) do
    page = BoosterGuide.guide(region.market)
    directory = ShopDirectory.directory(region.market)

    stock = Keyword.get(opts, :stock, :sealed)

    shops =
      directory.shops
      |> Enum.filter(&(in_stock(&1, stock) > 0))
      |> Enum.sort_by(&{-in_stock(&1, stock), &1.name})

    singles = singles(directory.shops)
    shop_limit = Keyword.get(opts, :shops)
    abroad_limit = Keyword.get(opts, :abroad)
    abroad = with_offers(directory.abroad)
    priced = priced_abroad(abroad)

    %{
      today: page.today,
      cheapest: cheapest_offer(page.cheapest_domestic || page.cheapest_abroad, region),
      stocked: length(shops),
      domestic: directory.shops |> read_shops(stock) |> length(),
      largest: shops |> Enum.take(@chip_shops) |> Enum.map(& &1.name),
      products: buy_products(page, region),
      delivery_from: min_price(shops, & &1.shipping_from),
      free_from: min_price(shops, & &1.free_shipping_from),
      shops: shops |> take(shop_limit) |> Enum.map(&shop_row/1),
      abroad: length(priced),
      abroad_total: length(abroad),
      abroad_shops: priced |> take(abroad_limit) |> Enum.map(&abroad_row/1),
      unpriced_abroad: length(abroad) - length(priced),
      singles_count: length(singles),
      singles_names: Enum.map(singles, & &1.name),
      cheapest_booster: page.cheapest_domestic
    }
  end

  @doc """
  The home shops a stock count is out of, one rule for every page: of those that
  sell sealed products, single cards (`:singles`) or either (`:any`), the ones
  read in the last days or with stock. While none is read, every one that sells
  them.
  """
  @spec read_shops([map()], :sealed | :singles | :any) :: [map()]
  def read_shops(shops, kind) do
    case Enum.filter(shops, &read?(&1, kind)) do
      [] -> Enum.filter(shops, &sells?(&1, kind))
      read -> read
    end
  end

  defp read?(shop, :any), do: read?(shop, :sealed) or read?(shop, :singles)

  defp read?(shop, :sealed),
    do: sells?(shop, :sealed) and (shop.sealed_read == :current or shop.sealed.in_stock > 0)

  defp read?(shop, :singles),
    do: sells?(shop, :singles) and (shop.singles_read == :current or shop.singles.in_stock > 0)

  defp sells?(_shop, :any), do: true
  defp sells?(shop, :sealed), do: not shop.singles_only?
  defp sells?(shop, :singles), do: shop.singles?

  defp in_stock(shop, :sealed), do: shop.sealed.in_stock
  defp in_stock(shop, :any), do: shop.sealed.in_stock + shop.singles.in_stock

  @doc """
  The where-to-buy page's comparison of one card with the packs that hold it:
  the newest expansion the dearest-cards read prices whose own pull rates are
  recorded, the dearest of its cards whose rarity has a stated rate, that
  card's Cardmarket trend, the expansion's single booster, and the average
  number of boosters that yield the card with what they cost. nil when no
  priced expansion has its own rates and a rated card, so the page renders no
  comparison at all.

  The card's price is its trend, without delivery, and the booster's the
  cheapest in-stock offer in the market on its own `basis` (a shop abroad's
  price holds its delivery); pulling costs that same offer times the packs. The
  dearest-cards read ranks Polish prices only, so another market gets nil
  rather than a figure in the wrong currency.
  """
  @spec newest_chase(TcgCheapWeb.Region.t()) :: map() | nil
  def newest_chase(%TcgCheapWeb.Region{market: %{code: "pl"}} = region) do
    page = BoosterGuide.guide(region.market)

    Expensive.overview().new_sets
    |> Enum.find_value(fn row ->
      with booster when not is_nil(booster) <-
             Enum.find(
               page.boosters,
               &(&1.product.cardmarket_expansion_id == row.set.cardmarket_expansion_id)
             ),
           %{packs: packs} = top when is_integer(packs) <-
             rated_card(row, region) do
        chase_row(row, top, booster, region)
      else
        _no_booster_or_rate -> nil
      end
    end)
  end

  def newest_chase(%TcgCheapWeb.Region{}), do: nil

  # The booster's price, its basis and the cost of pulling come from one offer,
  # so the cost is always the printed price times the printed packs.
  defp chase_row(row, top, booster, region) do
    offer = booster.verdict.cheapest

    %{
      set: row.set.name,
      card: %{
        name: top.card.name,
        number: top.card.number,
        rarity: top.card.rarity,
        price: top.price,
        path: Paths.localize(region, top.card.public_path)
      },
      booster: %{
        name: booster.product.name,
        price: offer.price,
        basis: basis(offer.shop, region.market),
        path: product_path(region, booster.product)
      },
      packs: top.packs,
      cost: Decimal.mult(offer.price, top.packs)
    }
  end

  # The dearest card of the set whose rarity has a rate the set itself states,
  # with the boosters that yield it: the cards are read only when the set's own
  # pull rates are recorded, so a set whose odds are borrowed or unknown never
  # becomes the example.
  defp rated_card(row, region) do
    id = row.set.cardmarket_expansion_id

    if own_rates?(id) do
      case SetPage.read(id, row.set.name, DateTime.utc_now(), region.market).set do
        %{top_cards: tops} -> Enum.find(tops, & &1.packs)
        _no_cards -> nil
      end
    end
  end

  defp own_rates?(expansion_id) do
    TcgCheap.Cards.list_sets!(
      query: [filter: [cardmarket_expansion_id: expansion_id, language: :en]]
    )
    |> Enum.any?(&(&1.pull_rates && is_nil(&1.pull_rates.borrowed_from)))
  end

  @doc """
  The retail chains' Pokémon prices running today, for the Polish market: the
  chain, the leaflet's title, the price, the days it runs and the page it was
  read in. A market whose chains this table does not cover gets none.
  """
  @spec retail_deals(TcgCheapWeb.Region.t()) :: [map()]
  def retail_deals(%TcgCheapWeb.Region{market: %{code: "pl"}}) do
    Date.utc_today()
    |> Sealed.list_current_retail_deals!()
    |> Enum.map(fn deal ->
      %{
        chain: RetailDeal.chain_name(deal.chain),
        title: deal.title,
        price: deal.price,
        starts_on: deal.starts_on,
        ends_on: deal.ends_on,
        source_url: deal.source_url
      }
    end)
  end

  def retail_deals(%TcgCheapWeb.Region{}), do: []

  @doc """
  The buying-abroad page's rows for the market: its day, the shops abroad that
  publish a delivery price here (the cheapest first), how many publish one and
  how many not, the lowest free-delivery threshold and their stock, and the
  cheapest product of each kind a reader orders from abroad, priced with its
  delivery.

  A shop abroad's price already includes its delivery to the market, so its
  products are priced on that basis and the tiles name it.
  """
  @spec delivery_abroad(TcgCheapWeb.Region.t(), keyword()) ::
          TcgCheapWeb.Article.Layouts.delivery_rows()
  def delivery_abroad(%TcgCheapWeb.Region{} = region, opts \\ []) do
    page = BoosterGuide.guide(region.market)
    directory = ShopDirectory.directory(region.market)
    abroad = with_offers(directory.abroad)
    priced = priced_abroad(abroad)

    shops =
      priced
      |> take(Keyword.get(opts, :shops))
      |> Enum.map(&delivery_row/1)

    %{
      today: directory.on,
      count: length(priced),
      unpriced: Enum.count(abroad, &is_nil(&1.delivery)),
      cheapest: List.first(shops),
      free_from: min_price(priced, & &1.delivery.free_shipping_from),
      stock: Enum.sum(Enum.map(priced, &(&1.sealed.in_stock + &1.singles.in_stock))),
      shops: shops,
      products: shelf(abroad_products(page, region))
    }
  end

  defp abroad_products(page, region) do
    @abroad_kinds
    |> Enum.map(&cheapest_abroad(page, &1))
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&abroad_product_row(&1, region))
  end

  defp cheapest_abroad(page, kind) do
    page.by_type
    |> Map.get(kind, [])
    |> full_size(kind)
    |> Enum.filter(& &1.abroad)
    |> Enum.min_by(& &1.abroad.price, Decimal, fn -> nil end)
  end

  # The guide's raw kind holds a half box and a case too. A whole box is the
  # one its contents confirm; a foreign product's contents are often unknown,
  # so there the name has to say it is not a box of fewer boosters.
  defp full_size(rows, :booster_box) do
    whole = BoosterGuide.booster_boxes(rows)
    Enum.filter(rows, &(&1 in whole or (is_nil(&1.boosters) and not half_box?(&1.product.name))))
  end

  # A three-card Fun Pack is filed under boosters too, and is always cheaper.
  defp full_size(rows, :booster),
    do: Enum.filter(rows, &BoosterGuide.regular_booster?(&1.product))

  defp full_size(rows, _kind), do: rows

  defp half_box?(name), do: name =~ ~r/\(\s*\d+\s*Boosters?\s*\)/i

  defp abroad_product_row(%{product: product, abroad: %{shop: shop, price: price}}, region) do
    %{
      kind: product.kind,
      name: product.name,
      path: product_path(region, product),
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      boosters: nil,
      photo: photo(product)
    }
  end

  defp delivery_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      country: shop.country,
      singles_only?: shop.singles_only?,
      delivery: shop.delivery.shipping_from,
      free_from: shop.delivery.free_shipping_from,
      stock: shop.sealed.in_stock + shop.singles.in_stock
    }
  end

  # The lead's offer, then the cheapest Bundle and Elite Trainer Box: every
  # tile shows the offer its price line names, so the first one is the very
  # offer the page's lead and chip quote.
  defp buy_products(page, region) do
    [
      page.cheapest_domestic || page.cheapest_abroad,
      cheapest_of(page, :booster_bundle),
      cheapest_of(page, :elite_trainer_box)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&buy_row(&1, region))
  end

  # The page's lead offer is a `page_offer`; a kind's row is its summary. Both
  # become a tile priced on the basis the tile names (`priced_offer/1`).
  defp buy_row(%{summary: _summary, product: product, price: price, shop: shop}, region) do
    %{
      kind: product.kind,
      name: product.name,
      path: product_path(region, product),
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      boosters: BoosterGuide.pack_count(product),
      photo: photo(product)
    }
  end

  defp buy_row(summary, region), do: product_row(summary, region)

  # The kind's cheapest offer on the basis its tile will show: a summary's own
  # `verdict.cheapest` can be either shop, and its item price may beat the
  # delivered one while the tile would show the latter.
  defp cheapest_of(page, kind) do
    page.by_type
    |> Map.get(kind, [])
    |> Enum.filter(& &1.verdict.cheapest)
    |> Enum.min_by(&elem(cheaper_offer(&1), 1), Decimal, fn -> nil end)
  end

  # The newest set's own products in stock, one row a kind, in the order a
  # buyer compares them.
  defp products(page, region) do
    page
    |> latest_kinds()
    |> Enum.map(&product_row(&1, region))
  end

  # One row per kind the guide shows: the cheapest product of a kind, except
  # the Booster Box, which is its whole 36-booster box as
  # `BoosterGuide.booster_box/1` defines it, never a half box or a case.
  #
  # The kind is the guide's own `BoosterGuide.type/1`, not the catalogue's
  # raw kind: a sleeved booster's kind is `:booster` too, but the guide types
  # it `:sleeved_booster` and the booster page has always counted only the
  # set's own loose pack.
  defp latest_kinds(%{latest: %{products: products}}) do
    for type <- @shown_kinds,
        row = pick_kind(products, type),
        do: row
  end

  defp latest_kinds(_no_latest_set), do: []

  # The guide's whole box first; when the catalogue cannot confirm a box's
  # boosters, the box most shops price stands for the kind, and the kind block
  # then prints no count rather than a made-up 36. A half box (its name says
  # so) is no box and never stands under the "Booster Box" label.
  defp pick_kind(products, :booster_box) do
    boxes =
      products
      |> Enum.filter(&(BoosterGuide.type(&1.product) == :booster_box))
      |> full_size(:booster_box)

    BoosterGuide.booster_box(boxes) ||
      Enum.max_by(boxes, &length(&1.verdict.shop_prices), fn -> nil end)
  end

  defp pick_kind(products, type) do
    products
    |> Enum.filter(&(BoosterGuide.type(&1.product) == type and &1.verdict.cheapest))
    |> full_size(type)
    |> Enum.min_by(& &1.verdict.cheapest.price, Decimal, fn -> nil end)
  end

  # The tile row: the cheapest booster the page's first chip shows, then the
  # newest set's boxes, so a reader comparing the chips and the tiles meets one
  # product, not two.
  defp tiles(cheapest, page, region) do
    [cheapest_tile(cheapest, region) | box_rows(page, region)]
    |> Enum.reject(&is_nil/1)
  end

  defp cheapest_tile(nil, _region), do: nil

  defp cheapest_tile(%{product: product, price: price, shop: shop}, region) do
    %{
      kind: product.kind,
      name: product.name,
      path: product_path(region, product),
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      boosters: BoosterGuide.pack_count(product),
      photo: photo(product)
    }
  end

  # The newest set's own boxes in stock, one row a kind, the booster left out:
  # the tile row already opens with the page's cheapest booster.
  defp box_rows(page, region) do
    page
    |> latest_kinds()
    |> Enum.reject(&(BoosterGuide.type(&1.product) == :booster))
    |> Enum.map(&product_row(&1, region))
  end

  defp product_row(product, region) do
    {shop, price} = cheaper_offer(product)

    %{
      kind: product.product.kind,
      name: product.product.name,
      path: product_path(region, product.product),
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      boosters: Map.get(product, :boosters),
      photo: photo(product.product)
    }
  end

  # A product row shows the offer a buyer can act on cheapest: the home shop's
  # item price, or the shop abroad's price with its delivery when that is
  # lower. The row names its basis either way, so a delivered price and an item
  # price are never read as the same figure. The set rows keep the home-first
  # choice (`priced_offer/1`) so the chart's two groups stay apart.
  defp cheaper_offer(%{domestic: %{price: domestic}, abroad: %{price: abroad}} = product) do
    if Decimal.compare(abroad, domestic) == :lt do
      priced_offer(%{product | domestic: nil})
    else
      priced_offer(product)
    end
  end

  defp cheaper_offer(product), do: priced_offer(product)

  # A row's price is the offer on the basis its line names: the market's own
  # shop at its item price, delivery not counted, or a shop abroad with its
  # delivery to the market included. `verdict.cheapest` alone can be either
  # shop, so a row that took it would label an abroad item price as delivered.
  defp priced_offer(%{domestic: %{shop: shop, price: price}}), do: {shop, price}
  defp priced_offer(%{abroad: %{shop: shop, price: price}}), do: {shop, price}

  defp priced_offer(%{verdict: %{cheapest: %{shop: shop, price: price}}}),
    do: {shop, price}

  # The page's cheapest booster of the set: the same test as the lead and
  # chips, on the basis the bar names. A bar's counter may then name the shops
  # on the bar's own basis, so the count is split by basis beside the total.
  defp set_row(region, summary) do
    {shop, price} = priced_offer(summary)
    priced = summary.verdict.shop_prices
    domestic? = &Market.domestic?(&1.shop, region.market)

    %{
      name: summary.product.name,
      path: product_path(region, summary.product),
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      shops: length(priced),
      stocked_domestic: Enum.count(priced, domestic?),
      stocked_abroad: Enum.count(priced, &(not domestic?.(&1)))
    }
  end

  # A decorative shelf - the value page's examples, the buying-abroad products -
  # needs two items to read as a comparison: with one it would only repeat the
  # card or product the lead already names. The where-to-buy tiles are not a
  # shelf: each one is the page's way through to its product, even alone.
  # A row list shorter than two is not worth a row of tiles, whatever it
  # holds; the contract keeps each caller's element type.
  @spec shelf([element]) :: [element] when element: var
  defp shelf([_, _ | _] = rows), do: rows
  defp shelf(_rows), do: []

  # The page's cheapest offer as one row: the summary it prices, its product,
  # the basis price, its shop and the product's page.
  defp cheapest_offer(nil, _region), do: nil

  defp cheapest_offer(%{product: product, price: price, shop: shop}, region) do
    %{
      set: product.set_name,
      product: product.name,
      price: price,
      shop: shop,
      basis: basis(shop, region.market),
      path: product_path(region, product)
    }
  end

  # The slug decision for the shown cards, in one catalogue query for the
  # whole ranking rather than one per tile (Guide.path/4 takes the set).
  defp card_collisions(cards) do
    ids =
      cards
      |> Enum.map(& &1.set.cardmarket_expansion_id)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    numbers = cards |> Enum.map(& &1.card.number) |> Enum.reject(&is_nil/1) |> Enum.uniq()

    if ids == [], do: nil, else: Guide.collisions(ids, numbers)
  end

  defp card_row(row, region, collisions) do
    %{
      name: row.card.name,
      set: row.set.name,
      meta: [row.card.number, row.set.name],
      price: row.price,
      offer_price: row.offer_price,
      shop_name: row.shop_name,
      basis: row.shop && basis(row.shop, region.market),
      delivery: delivery(row, region),
      cardmarket: row.cardmarket,
      image: Map.get(row, :image),
      path:
        Paths.localize(
          region,
          Guide.path(row.card, row.set.name, row.set.cardmarket_expansion_id, collisions)
        )
    }
  end

  # A band at the edge with no cards is an empty bar on a phone that reads as a
  # defect; the bands inside the range stay, as the gap between two prices is
  # what the chart shows. The counts, the median and the dearest card are the
  # whole spread's.
  defp trim_empty_bands(%{bins: bins} = spread) do
    bins =
      bins
      |> Enum.drop_while(&(&1.count == 0))
      |> Enum.reverse()
      |> Enum.drop_while(&(&1.count == 0))
      |> Enum.reverse()

    %{spread | bins: bins}
  end

  # The three examples of `:rule` span the chart: cheap near the median, middle
  # near the ninetieth percentile, dear the dearest of the same read, so no
  # value page shows only its dearest cards. Every tile heads with the cheapest
  # offer the spread counts and the note names that offer's delivery basis
  # (see `dear_example/2`); only a dear card no read can price at a shop keeps
  # its trend and the page's no-shop wording.
  defp card_examples(value, region, :rule) do
    cheap_and_middle =
      value.spread_examples
      |> Enum.take(2)
      |> Enum.map(&spread_row(&1, region))

    case Enum.uniq_by(cheap_and_middle ++ List.wrap(dear_example(value, region)), & &1.path) do
      [_, _ | _] = rows -> rows
      _too_few -> fallback_examples(value, region)
    end
  end

  # The examples a page that does not ask for the rule reads: the typical cards
  # the value read names for its market, or, where it names none and the market
  # is priced abroad, the ranking's ranks after the first, else the spread's own
  # cards. Pages outside the rule (`examples: :typical`, the default) keep them
  # unchanged.
  defp card_examples(%{basis: :abroad, examples: []} = value, region, :typical) do
    case expensive_cards(region, limit: @example_cards + 1) do
      %{basis: :abroad, cards: cards} ->
        cards |> Enum.drop(1) |> Enum.take(@example_cards)

      _no_ranking_offers ->
        value
        |> Map.get(:spread_examples, [])
        |> Enum.take(@example_cards)
        |> Enum.map(&spread_row(&1, region))
    end
  end

  defp card_examples(%{examples: examples}, region, :typical) do
    examples |> Enum.take(@example_cards) |> Enum.map(&example_row(&1, region))
  end

  # The dearest example, built like the cheap and middle tiles: first the
  # spread's own dearest card, through `spread_row/2`. Only when the spread
  # names none does the trend ranking's dearest card with a shop offer stand
  # in, headed by that offer with its trend left off the tile; its note names
  # the offer's delivery basis through the tile's own `delivery` (included
  # when a home shop also stocks the card, separate when only shops abroad
  # do, and the domestic wording when the shop is at home), which every
  # card-value text map must phrase. With neither, the ranking's top card
  # keeps the trend alone and the tile says that no shop has it.
  defp dear_example(value, region) do
    case Map.get(value, :spread_dearest) do
      %{} = example ->
        spread_row(example, region)

      nil ->
        %{cards: cards} = expensive_cards(region, limit: @dear_scan)

        case Enum.find(cards, & &1.offer_price) do
          %{} = row ->
            offer_head(row)

          nil ->
            List.first(cards)
        end
    end
  end

  # A market whose read leaves fewer than two of the rule's cards keeps the
  # old fallbacks rather than an empty shelf: its own examples, else the
  # ranking's ranks after the first. The shelf is built like the rule's own
  # tiles wherever a card has a shop offer: headed by that offer, its trend
  # left off; a card without an offer keeps its trend and the no-shop note.
  defp fallback_examples(%{examples: [_ | _] = examples}, region) do
    examples
    |> Enum.take(@example_cards)
    |> Enum.map(&example_row(&1, region))
    |> Enum.map(&offer_head/1)
  end

  defp fallback_examples(_value, region) do
    %{cards: cards} = expensive_cards(region, limit: @example_cards + 1)
    cards |> Enum.drop(1) |> Enum.take(@example_cards) |> Enum.map(&offer_head/1)
  end

  # A ranking tile headed by its shop offer, like a spread tile: the price
  # the card's page shows for that shop, the trend and the duplicated offer
  # price off the tile. A card with no offer keeps its row unchanged.
  defp offer_head(%{offer_price: %Decimal{}} = row) do
    Map.merge(row, %{
      price: row.offer_price,
      price_from: :offer,
      offer_price: nil,
      cardmarket: nil
    })
  end

  defp offer_head(row), do: row

  defp example_row(%{row: row}, region) do
    %{
      name: row.card.name,
      set: row.card.expansion_name,
      meta: [row.card.rarity, row.card.number, row.card.expansion_name, print_note(row.offer)],
      price: row.card.cardmarket_trend,
      offer_price: row.offer.price,
      shop_name: Shops.name(row.offer.shop),
      basis: basis(row.offer.shop, region.market),
      delivery: example_delivery(row, region),
      cardmarket: row.card.cardmarket_trend,
      image: row.image_large || row.image,
      path: Paths.localize(region, row.card.public_path)
    }
  end

  # The print an offer's price is of, as the card's page names it; the plain
  # print, and an offer read without its print, need no name.
  defp print_note(%{variant: variant}) when variant != :normal,
    do: ListingComponents.card_variant_label(variant)

  defp print_note(_offer), do: nil

  # The spread's read says only that the delivery is not in the price
  # (`TcgCheap.Cards.Value`). An offer at home names only a free delivery.
  defp example_delivery(%{offer: offer} = row, region) do
    cond do
      row[:delivery] != :separate and not Market.domestic?(offer.shop, region.market) -> nil
      OfferComponents.free_delivery?(offer, region.market) -> :free
      true -> row[:delivery]
    end
  end

  # An example of a market the dearest-cards ranking cannot price: its one
  # price is the shop offer the value read counts, as the chips and the bars
  # print it, and the note names the shop it is from. The trend stays off the
  # tile: it is not that price, and this market's trends sit far below its
  # shop offers, so printing one beside the other would read as a cheaper card.
  defp spread_row(%{row: row} = example, region) do
    example
    |> example_row(region)
    |> Map.merge(%{
      price: row.offer.price,
      price_from: :offer,
      offer_price: nil,
      cardmarket: nil
    })
  end

  defp shop_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      in_stock: shop.sealed.in_stock,
      cards_in_stock: shop.singles.in_stock,
      free_from: shop.free_shipping_from,
      delivery_from: shop.shipping_from
    }
  end

  defp abroad_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      country: shop.country,
      singles_only?: shop.singles_only?,
      delivery: shop.delivery.shipping_from
    }
  end

  # A shop whose last read has expired, or matched nothing, has no offer on any
  # page, so a guide does not send a buyer there.
  defp with_offers(shops),
    do: Enum.filter(shops, &(&1.sealed.offers + &1.singles.offers > 0))

  # The shops abroad whose delivery to the market is known, the cheapest
  # first; one whose delivery is unknown is counted, not priced.
  defp priced_abroad(abroad) do
    abroad
    |> Enum.filter(&(&1.delivery && &1.delivery.shipping_from))
    |> Enum.sort_by(& &1.delivery.shipping_from, Decimal)
  end

  defp singles(shops), do: Enum.filter(shops, &(&1.singles.in_stock > 0))

  defp min_price(shops, field) do
    shops
    |> Enum.map(field)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(Decimal, fn -> nil end)
  end

  # A shop abroad's price carries its delivery only when a shop at home stocks
  # the same card; otherwise it is the item price and the card's page prints
  # the delivery beside it (`TcgCheap.Cards.Guide.compared_query/2`), free
  # from the shop's own order value.
  defp delivery(%{shop: nil}, _region), do: nil

  defp delivery(%{shop: shop, home: home, offer_price: price}, %TcgCheapWeb.Region{} = region) do
    domestic? = Market.domestic?(shop, region.market)

    cond do
      home == true and not domestic? -> :included
      OfferComponents.free_delivery?(%{shop: shop, price: price}, region.market) -> :free
      domestic? -> nil
      true -> :separate
    end
  end

  defp delivery(_row, _region), do: nil

  defp basis(nil, _market), do: nil

  # The same predicate the pricing uses (`Market.domestic?/2`).
  defp basis(shop, %Market{} = market) do
    if Market.domestic?(shop, market), do: :domestic, else: :abroad
  end

  # A shelf lists every shop the page's count names; the layout folds the rows
  # past the fifth, so a limit is only a caller's own cap.
  defp take(rows, nil), do: rows
  defp take(rows, limit), do: Enum.take(rows, limit)

  defp product_path(region, product), do: Paths.page_path(region, {:product, product.slug})

  defp photo(product) do
    %{
      image: product.stored_photo_small_url,
      placeholder: product.photo_placeholder,
      kind: product.kind
    }
  end
end
