defmodule TcgCheap.Cards.Graded do
  @moduledoc """
  Slabs and raw cards in a market's shops today: the priciest in-stock graded
  offers with their company and grade, how many graded and raw offers the
  market has and in how many shops, and, for each slab, the cheapest ungraded
  offer of the same print.

  A slab and a raw card are not one market: the guide separates them, and
  never presents a graded ask as the card's value. A market whose shops sell
  no graded cards comes back with an empty list, not with raw prices called
  graded. `examples/2` answers the other question a page can ask: what a slab
  looks like, from the photographs shops last published, with no price.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Card, Guide, Image, Price, Set}
  alias TcgCheap.{Repo, Storage}
  alias TcgCheap.Sealed.{Cache, Expansions, Market, Shops}

  @limit 25
  @max_limit 100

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
          seen_on: Date.t(),
          expansion_name: String.t() | nil,
          path: String.t() | nil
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
  The market's graded offers that carry a shop photograph, for a page that
  needs a picture of a real slab rather than a price: in stock first, then the
  most recently seen, at most one offer per grade while the list has room, so
  the pictures show different grades. Each carries the card's name, the grade
  as the shop wrote it, the photograph and the day it was last seen; a price is
  not part of it, because these are examples, not offers for sale today.
  """
  @spec examples(Market.t(), keyword()) :: [map()]
  def examples(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, 4) |> max(1) |> min(8)

    market
    |> example_rows()
    |> one_per_grade(limit)
  end

  defp example_rows(market) do
    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      where: not is_nil(o.grading) and not is_nil(o.image_url) and s.language == "en",
      order_by: [desc: o.in_stock, desc: o.last_seen_at, asc: o.price],
      limit: ^@max_limit,
      select: %{
        name: c.name,
        grading: o.grading,
        shop: o.shop,
        image: o.image_url,
        seen_on: o.last_seen_at,
        in_stock: o.in_stock
      }
    )
    |> Repo.all()
    |> Enum.map(fn row ->
      row
      |> Map.put(:shop_name, Shops.name(row.shop))
      |> Map.put(:seen_on, DateTime.to_date(row.seen_on))
    end)
  end

  # One offer per grade first, so the list shows the scale rather than four
  # tens; the remaining places take the next most recent offers.
  defp one_per_grade(rows, limit) do
    {picked, _grades} =
      Enum.reduce(rows, {[], MapSet.new()}, fn row, {picked, grades} ->
        if length(picked) < limit and not MapSet.member?(grades, row.grading) do
          {[row | picked], MapSet.put(grades, row.grading)}
        else
          {picked, grades}
        end
      end)

    picked = Enum.reverse(picked)

    picked ++
      (rows
       |> Enum.reject(&(&1 in picked))
       |> Enum.take(limit - length(picked)))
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
          trend: p.trend,
          trend_holo: p.trend_holo,
          photo: o.image_url,
          seen_on: o.last_seen_at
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
        # The shop's own photograph of the slab comes first: it is the card in
        # its case, not a catalogue picture of the raw printing.
        photo: offer.photo,
        seen_on: DateTime.to_date(offer.seen_on),
        image: offer.photo || image,
        expansion_name: expansion_name,
        path: card_path(offer.card, expansion_name, expansion_id, collisions)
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
