defmodule TcgCheap.Cards.Graded do
  @moduledoc """
  Slabs and raw cards in a market's shops today: the priciest in-stock graded
  offers with their company and grade, how many graded and raw offers the
  market has and in how many shops, and, for each slab, the cheapest ungraded
  offer of the same print.

  A slab and a raw card are not one market: the guide separates them, and
  never presents a graded ask as the card's value. A market whose shops sell
  no graded cards comes back with an empty list, not with raw prices called
  graded.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Card, Guide, Image, Price, Set}
  alias TcgCheap.{Repo, Storage}
  alias TcgCheap.Sealed.{Cache, Expansions, Market, Shops}

  @limit 25
  @max_limit 100

  # The photographed read scans the dearest graded offers with an image, enough
  # that the mirrored ones among them still fill the largest page a caller takes.
  @photographed_scan @max_limit * 5

  @type offer :: %{
          shop: String.t(),
          shop_name: String.t(),
          url: String.t() | nil,
          price: Decimal.t(),
          variant: atom() | nil,
          language: String.t(),
          condition: atom() | nil
        }

  @type slab :: %{
          card: map(),
          card_id: any(),
          set: map(),
          shop: String.t(),
          shop_name: String.t(),
          url: String.t() | nil,
          price: Decimal.t(),
          cardmarket: Decimal.t() | nil,
          grading: String.t(),
          language: String.t(),
          variant: atom() | nil,
          condition: atom() | nil,
          raw: offer() | nil,
          image: String.t() | nil,
          photo: String.t() | nil,
          expansion_name: String.t() | nil,
          path: String.t() | nil,
          in_stock: boolean()
        }

  @typedoc """
  The card both graded and ungraded in stock whose slab asks the most over its
  cheapest ungraded copy, for an article's "the largest difference" sentence.
  """
  @type comparison :: %{
          card: map(),
          set: map(),
          graded: Decimal.t(),
          raw: Decimal.t(),
          premium: Decimal.t(),
          grading: String.t(),
          shop: String.t(),
          shop_name: String.t()
        }

  @type result :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          graded: non_neg_integer(),
          raw: non_neg_integer(),
          graded_shops: non_neg_integer(),
          raw_shops: non_neg_integer(),
          slabs: [slab()],
          comparison: comparison() | nil
        }

  @doc """
  Whether the market's shops have a graded card today, for a link or a
  sitemap entry: the same cached read the page counts from (`graded/2`), so
  the page, its sitemap entry, its alternates and the card list's link agree.
  """
  @spec any?(Market.t()) :: boolean()
  def any?(%Market{} = market), do: graded(market).graded > 0

  @doc """
  The market's graded offers, at most `limit` slabs (at most #{@max_limit}),
  dearest first, each with its cheapest ungraded offer of the same print.
  Shared for the cache's lifetime: the ranking is read once per market and
  cut here, and the read takes the time itself.
  """
  @spec graded(Market.t(), keyword()) :: result()
  def graded(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)

    result = Cache.fetch({:graded_cards, market.code}, fn -> read(market) end)

    Map.put(result, :slabs, Enum.take(result.slabs, limit))
  end

  @doc """
  The slabs whose shop photograph the site has mirrored, dearest first, at most
  `limit` (at most #{@max_limit}), in stock or not: what a gallery can still show
  when no slab in the shops is for sale today. Every one carries `in_stock`, so
  a page prints a price for a live offer and only its name and grade otherwise.
  Read once per cache lifetime, like the ranking.
  """
  @spec photographed(Market.t(), keyword()) :: [slab()]
  def photographed(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)

    case Cache.fetch({:graded_photos, market.code}, fn -> read_photographed(market) end) do
      slabs when is_list(slabs) -> Enum.take(slabs, limit)
      _none -> []
    end
  end

  defp read(market) do
    today = Date.utc_today()

    if Shops.singles?(market) do
      counts = counts(market)

      %{
        market: market.code,
        currency: market.currency,
        on: today,
        graded: counts.graded,
        raw: counts.raw,
        graded_shops: counts.graded_shops,
        raw_shops: counts.raw_shops,
        slabs: slabs(market, today),
        comparison: comparison(market)
      }
    else
      %{
        market: market.code,
        currency: market.currency,
        on: today,
        graded: 0,
        raw: 0,
        graded_shops: 0,
        raw_shops: 0,
        slabs: [],
        comparison: nil
      }
    end
  end

  # The market's in-stock graded and ungraded offers that count in its
  # prices, without what they show yet.
  defp counted(market) do
    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      where: o.in_stock and s.language == "en"
    )
  end

  # The same offers, in stock or not: what a gallery may show when nothing is
  # for sale, so a slab's own photograph still stands on the page.
  defp graded_offers(market) do
    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      where: s.language == "en"
    )
  end

  defp counts(market) do
    from([o, _c, _s] in counted(market),
      select: %{
        graded: filter(count(o.id), not is_nil(o.grading)),
        raw: filter(count(o.id), is_nil(o.grading)),
        graded_shops: filter(count(o.shop, :distinct), not is_nil(o.grading)),
        raw_shops: filter(count(o.shop, :distinct), is_nil(o.grading))
      }
    )
    |> Repo.one()
  end

  # The mirrored photographs first: a slab with no picture cannot stand in a
  # gallery, and the shop's own photograph is mirrored only for some offers.
  defp read_photographed(market) do
    if Shops.singles?(market) do
      rate = Market.cardmarket_rate(market, Date.utc_today())

      offers =
        from([o, c, s] in graded_offers(market),
          left_join: p in Price,
          on: p.cardmarket_id == c.cardmarket_id,
          where: not is_nil(o.grading) and not is_nil(o.image_url),
          order_by: [desc: o.price, asc: c.id],
          limit: ^@photographed_scan,
          select: %{
            card: c,
            set: s,
            shop: o.shop,
            url: o.url,
            price: o.price,
            grading: o.grading,
            language: o.language,
            variant: o.variant,
            condition: o.condition,
            home: o.home,
            image_url: o.image_url,
            in_stock: o.in_stock,
            trend: p.trend,
            trend_holo: p.trend_holo
          }
        )
        |> Repo.all()

      hashes =
        offers
        |> Enum.map(&photo_hash/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      mirrored = Storage.mirrored_image_urls(hashes, :detail)

      offers
      |> Enum.filter(&(photo_hash(&1) && Map.has_key?(mirrored, photo_hash(&1))))
      |> Enum.take(@max_limit)
      |> views(market, rate)
      |> Enum.filter(& &1.photo)
    else
      []
    end
  end

  defp photo_hash(offer) do
    case Image.photo_source_url(offer.image_url) do
      nil -> nil
      url -> Image.source_hash(url)
    end
  end

  # The priciest slabs the market has in stock, one per offer, with the
  # Cardmarket trend of both prints converted once.
  defp slabs(market, today) do
    rate = Market.cardmarket_rate(market, today)

    offers =
      from([o, c, s] in counted(market),
        left_join: p in Price,
        on: p.cardmarket_id == c.cardmarket_id,
        where: not is_nil(o.grading),
        order_by: [desc: o.price, asc: c.id],
        limit: ^@max_limit,
        select: %{
          card: c,
          set: s,
          shop: o.shop,
          url: o.url,
          price: o.price,
          grading: o.grading,
          language: o.language,
          variant: o.variant,
          condition: o.condition,
          home: o.home,
          image_url: o.image_url,
          in_stock: o.in_stock,
          trend: p.trend,
          trend_holo: p.trend_holo
        }
      )
      |> Repo.all()

    views(offers, market, rate)
  end

  # What a page shows of each slab: the card's image, its set's name and path,
  # and the cheapest ungraded offer of the same print and language.
  defp views([], _market, _rate), do: []

  defp views(offers, market, rate) do
    card_ids = offers |> Enum.map(& &1.card.id) |> Enum.uniq()
    raws = raw_offers(market, card_ids)

    expansion_ids =
      offers
      |> Enum.map(& &1.set.cardmarket_expansion_id)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    names = Expansions.names(expansion_ids)
    collisions = Guide.collisions(expansion_ids, Enum.map(offers, & &1.card.number))

    mirrored =
      offers
      |> Enum.flat_map(&Image.single_sources(&1.set, &1.card.number))
      |> Enum.map(&Image.source_hash/1)
      |> Storage.mirrored_image_urls(:thumbnail)

    photos =
      offers
      |> Enum.map(&Image.photo_source_url(&1.image_url))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()
      |> Enum.map(&Image.source_hash/1)
      |> Storage.mirrored_image_urls(:detail)

    Enum.map(offers, fn offer ->
      expansion_id = offer.set.cardmarket_expansion_id
      expansion_name = expansion_id && Map.get(names, expansion_id)
      variant = offer.variant || :normal
      language = offer.language || "en"
      trend = if variant == :reverse, do: offer.trend_holo, else: offer.trend

      image =
        offer.set
        |> Image.single_sources(offer.card.number)
        |> Enum.find_value(&Map.get(mirrored, Image.source_hash(&1)))

      photo_source = Image.photo_source_url(offer.image_url)
      photo = photo_source && Map.get(photos, Image.source_hash(photo_source))

      %{
        card: offer.card,
        card_id: offer.card.id,
        set: offer.set,
        shop: offer.shop,
        abroad_only?: offer.home == false,
        shop_name: Shops.name(offer.shop),
        url: offer.url,
        price: offer.price,
        cardmarket: Market.in_market(trend, rate, market),
        grading: offer.grading,
        language: language,
        variant: variant,
        condition: offer.condition,
        raw: Map.get(raws, {offer.card.id, variant, language}),
        image: image,
        photo: photo,
        expansion_name: expansion_name,
        path: card_path(offer.card, expansion_name, expansion_id, collisions),
        in_stock: offer.in_stock
      }
    end)
  end

  defp card_path(_card, nil, _id, _collisions), do: nil
  defp card_path(card, name, id, collisions), do: Guide.path(card, name, id, collisions)

  # The card with both a graded and a normal ungraded offer in stock whose
  # cheapest slab asks the most over its cheapest ungraded copy, with the slab
  # that price is for: the articles' "largest difference", never a card without
  # its ungraded side.
  defp comparison(market) do
    best =
      from([o, _c, _s] in counted(market),
        group_by: o.card_id,
        select: %{
          card_id: o.card_id,
          graded: filter(min(o.price), not is_nil(o.grading)),
          raw: filter(min(o.price), is_nil(o.grading) and o.variant == :normal)
        }
      )
      |> Repo.all()
      |> Enum.flat_map(fn row ->
        if row.graded && row.raw,
          do: [Map.merge(row, %{premium: Decimal.sub(row.graded, row.raw)})],
          else: []
      end)
      |> Enum.max_by(& &1.premium, Decimal, fn -> nil end)

    with %{} = row <- best,
         %{} = slab <- cheapest_slab(market, row.card_id) do
      %{
        card: slab.card,
        set: slab.set,
        graded: row.graded,
        raw: row.raw,
        premium: row.premium,
        grading: slab.grading,
        shop: slab.shop,
        shop_name: Shops.name(slab.shop)
      }
    else
      _none -> nil
    end
  end

  defp cheapest_slab(market, card_id) do
    from([o, c, s] in counted(market),
      where: not is_nil(o.grading) and o.card_id == ^card_id,
      order_by: [asc: o.price, asc: c.id],
      limit: 1,
      select: %{card: c, set: s, grading: o.grading, shop: o.shop}
    )
    |> Repo.one()
  end

  # The cheapest in-stock ungraded offer of each card, print and language:
  # one query for all of the page's cards. A slab whose print or language has
  # no ungraded offer has no comparison rather than another print's price.
  defp raw_offers(_market, []), do: %{}

  defp raw_offers(market, card_ids) do
    from([o, _c, _s] in counted(market),
      where: o.card_id in ^card_ids and o.in_stock and is_nil(o.grading),
      order_by: [asc: o.price],
      select: %{
        card_id: o.card_id,
        variant: o.variant,
        language: o.language,
        condition: o.condition,
        home: o.home,
        shop: o.shop,
        url: o.url,
        price: o.price
      }
    )
    |> Repo.all()
    |> Enum.group_by(&{&1.card_id, &1.variant || :normal, &1.language || "en"})
    |> Map.new(fn {key, [cheapest | _]} ->
      {key,
       cheapest
       |> Map.put(:shop_name, Shops.name(cheapest.shop))
       |> Map.put(:abroad_only?, cheapest.home == false)}
    end)
  end
end
