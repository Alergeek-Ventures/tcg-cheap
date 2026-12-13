defmodule TcgCheap.Cards.Priciest do
  @moduledoc """
  The most expensive single cards a market can buy today: each card once, at
  the price its card page prints for it, with its shop, language, condition
  and its Cardmarket trend in the market's currency. The page prices a card
  at the cheapest in-stock, ungraded offer of its first printing with an
  offer (normal, then reverse, then special), the compared price of its
  shops (`TcgCheap.Cards.Guide.compared_query/2`). A graded slab is not the
  card's price: `TcgCheap.Cards.Graded` lists those.

  `basis` says whose prices the rows are: `:shops` for the market's own
  shops, `:abroad` for the shops abroad that sell there when it has no singles
  shop at home (their card pages' item price), and `:cardmarket` when no shop
  sells singles there or none has a card in stock today, where the list is
  Cardmarket's trend alone. A caller thus never presents a trend as a shop
  price.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Card, Expensive, Guide, Image, Price, Set}
  alias TcgCheap.Repo
  alias TcgCheap.Sealed.{Cache, Expansions, Market, Shops}
  alias TcgCheap.Storage

  @limit 25
  @max_limit 100

  # The oldest card a page about old cards can show: the Sword & Shield era
  # starts on 15 November 2019, and the scan reads that far back until it finds
  # one of those cards with a picture.
  @old_before ~D[2019-11-15]
  @old_scan 900
  @old_chunk 100

  @type row :: %{
          card: map(),
          set: map(),
          shop: String.t() | nil,
          shop_name: String.t() | nil,
          offer_url: String.t() | nil,
          home: boolean() | nil,
          price: Decimal.t() | nil,
          domestic_price: Decimal.t() | nil,
          abroad_price: Decimal.t() | nil,
          cardmarket: Decimal.t() | nil,
          language: String.t() | nil,
          condition: atom() | nil,
          variant: atom() | nil,
          shops: non_neg_integer()
        }

  @type basis :: :shops | :abroad | :cardmarket

  @type result :: %{
          basis: basis(),
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          priced_on: Date.t() | nil,
          shop_count: non_neg_integer(),
          cards: [row()]
        }

  @doc """
  The oldest card the catalogue both prices and pictures from before the Sword &
  Shield era, with its Cardmarket trend in the market's currency: a page about
  old cards shows what an old card is. `nil` when no such card has a picture.
  """
  @spec oldest_card(Market.t()) :: row() | nil
  def oldest_card(%Market{} = market) do
    Cache.fetch({:oldest_card, market.code}, fn -> read_oldest(market) end)
  end

  @doc """
  The `limit` most expensive cards the market can buy today (at most
  #{@max_limit}), each with its Cardmarket trend in the market's currency;
  `basis` says whose price it is (see the module doc). Shared for the cache's
  lifetime: the ranking is read once per market and cut here, and the read
  takes the time itself.
  """
  @spec market(Market.t(), keyword()) :: result()
  def market(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)

    market
    |> ranking()
    |> Map.update!(:cards, fn
      [] ->
        []

      cards ->
        cards = Enum.take(cards, limit)

        names =
          cards
          |> Enum.flat_map(fn
            %{set: %{cardmarket_expansion_id: id}} when is_integer(id) -> [id]
            _ -> []
          end)
          |> Enum.uniq()
          |> Expansions.names()

        Enum.map(cards, &canonical_set(&1, names))
    end)
  end

  @doc """
  The `limit` dearest cards by Cardmarket's trend in the market's currency,
  without delivery, each with the cheapest in-stock offer of its first
  printing in the market's shops as the figure beside it. A market whose
  shops have no offer today keeps the trends and no offer; `basis` says
  whose the offers are (see `market/2`), and is `:cardmarket` when there is
  none. The trend is the card's one price (`PRODUCT.md`), so a list of cards
  ranks and headlines by it and never calls a shop's asking price the price
  of a card.
  """
  @spec trend_market(Market.t(), keyword()) :: result()
  def trend_market(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)
    Cache.fetch({:trend_priciest_cards, market.code, limit}, fn -> read_trend(market, limit) end)
  end

  defp read_trend(market, limit) do
    today = DateTime.to_date(DateTime.utc_now())

    base = %{
      market: market.code,
      currency: market.currency,
      on: today,
      priced_on: priced_on()
    }

    # A card is its name here: the printings of one card would fill a shelf
    # with the same card, and the dearest printing is the one that ranks.
    cards =
      market
      |> Expensive.trend_ranking(today, min(limit * 4, @max_limit))
      |> Enum.uniq_by(& &1.card.name)
      |> Enum.take(limit)
      |> with_expansion_names()

    offers = market |> offers_for(Enum.map(cards, & &1.card.id)) |> Enum.group_by(& &1.card.id)

    Map.merge(base, %{
      basis: offers_basis(offers),
      shop_count: Guide.shop_count(market),
      cards:
        Enum.map(cards, &trend_row(&1, Map.get(offers, &1.card.id, []), market))
        |> with_pictures()
    })
  end

  defp read_oldest(market) do
    today = DateTime.to_date(DateTime.utc_now())

    case Market.cardmarket_rate(market, today) do
      nil ->
        nil

      rate ->
        market
        |> old_rows(rate)
        |> Enum.chunk_every(@old_chunk)
        |> Enum.find_value(fn chunk -> chunk |> with_pictures() |> Enum.find(& &1.image) end)
    end
  end

  # The catalogue's cards from before the Sword & Shield era, the oldest set
  # first, each at its trend in the market's currency. Its own pictures decide
  # which of them a page can show, so the scan stops at the first one.
  defp old_rows(market, rate) do
    from(c in Card,
      join: s in Set,
      on: c.tcgdex_set_id == s.id,
      join: p in Price,
      on: p.cardmarket_id == c.cardmarket_id,
      where: s.language == "en" and not is_nil(s.cardmarket_expansion_id),
      where: not is_nil(s.released_on) and s.released_on < ^@old_before,
      where: not is_nil(p.trend),
      order_by: [asc: s.released_on, asc: c.id],
      limit: ^@old_scan,
      select: %{card: c, set: s, trend: p.trend}
    )
    |> Repo.all()
    |> Enum.map(fn row ->
      trend_only_row(row.card, row.set, Market.in_market(row.trend, rate, market))
    end)
  end

  defp with_expansion_names(cards) do
    names =
      cards
      |> Enum.flat_map(fn
        %{set: %{cardmarket_expansion_id: id}} when is_integer(id) -> [id]
        _ -> []
      end)
      |> Enum.uniq()
      |> Expansions.names()

    Enum.map(cards, &canonical_set(&1, names))
  end

  # Whose the offers beside the trends are: the market's own shops when one of
  # them stocks a ranked card, else the shops abroad that sell there.
  defp offers_basis(offers) do
    offers
    |> Enum.flat_map(&elem(&1, 1))
    |> Enum.map(& &1.home)
    |> case do
      [] -> :cardmarket
      homes -> if(true in homes, do: :shops, else: :abroad)
    end
  end

  defp trend_row(%{card: card, set: set, price: trend}, offers, market) do
    {variant, offer} = winning_offer(offers)
    same_variant = same_variant(offers, variant)

    Map.merge(
      %{
        card: card,
        set: set,
        price: trend,
        cardmarket: trend,
        shops: offers |> Enum.uniq_by(& &1.shop) |> length()
      },
      offer_fields(offer, variant, market, same_variant)
    )
  end

  defp same_variant(_offers, nil), do: []
  defp same_variant(offers, variant), do: Enum.filter(offers, &(&1.variant == variant))

  # A ranked card with no offer in stock carries the trend alone: every offer
  # field stays absent, so no shop is named beside a price nobody asks.
  defp offer_fields(nil, variant, _market, _same_variant) do
    %{
      shop: nil,
      shop_name: nil,
      offer_url: nil,
      home: nil,
      offer_price: nil,
      domestic_price: nil,
      abroad_price: nil,
      language: "en",
      condition: nil,
      variant: variant
    }
  end

  defp offer_fields(offer, variant, market, same_variant) do
    domestic = cheapest_at(same_variant, market, :domestic)
    abroad = cheapest_at(same_variant, market, :abroad)

    %{
      shop: offer.shop,
      shop_name: Shops.name(offer.shop),
      offer_url: offer.url,
      home: offer.home,
      offer_price: offer.price,
      domestic_price: domestic && domestic.price,
      abroad_price: abroad && abroad.price,
      language: offer.language || "en",
      condition: offer.condition,
      variant: offer.variant || variant
    }
  end

  # The cheapest offer of the first printing in stock, normal then reverse
  # then special, as a card page prices it.
  defp winning_offer(offers) do
    Enum.find_value([:normal, :reverse, :special], {nil, nil}, fn variant ->
      case winning_offer(offers, variant) do
        nil -> nil
        offer -> {variant, offer}
      end
    end)
  end

  # Two TCGdex sets can share one Cardmarket expansion, and then the card's own
  # set name is not the expansion's: the catalogue's name is, and it is the one
  # the set page answers under. The row's name and link follow it.
  defp canonical_set(%{set: %{cardmarket_expansion_id: id} = set} = row, names)
       when is_integer(id) do
    case Map.get(names, id) do
      nil -> row
      name -> %{row | set: %{set | name: name}}
    end
  end

  defp canonical_set(row, _names), do: row

  defp ranking(%Market{} = market) do
    Cache.fetch({:priciest_cards, market.code}, fn -> read(market, DateTime.utc_now()) end)
  end

  defp read(market, now) do
    today = DateTime.to_date(now)
    shop_cards = if Shops.singles?(market), do: shop_rows(market, today, @max_limit), else: []

    base = %{
      market: market.code,
      currency: market.currency,
      on: today,
      priced_on: priced_on()
    }

    # A market whose shops sell singles but stock none of them today has no
    # shop price to rank: the list is Cardmarket's trend, and says so.
    if shop_cards != [] do
      Map.merge(base, %{
        basis: shop_basis(market),
        shop_count: Guide.shop_count(market),
        cards: with_pictures(shop_cards)
      })
    else
      Map.merge(base, %{
        basis: :cardmarket,
        shop_count: 0,
        cards: market |> trend_rows(today) |> with_pictures()
      })
    end
  end

  # Whose prices the rows are: the market's own shops, or, where it has no
  # singles shop at home, the shops abroad that sell there (their card pages'
  # item price).
  defp shop_basis(market),
    do: if(Shops.own_singles?(market), do: :shops, else: :abroad)

  # Each card's price as its page prints it: the cheapest compared offer of
  # the first printing it has in stock, normal then reverse then special. One
  # row per card, dearest first.
  defp shop_rows(market, today, limit) do
    winners = market |> card_prices() |> Enum.take(limit)
    ids = Enum.map(winners, & &1.card_id)
    offers = market |> offers_for(ids) |> Enum.group_by(& &1.card.id)
    rate = Market.cardmarket_rate(market, today)

    Enum.flat_map(winners, fn winner ->
      offers = Map.get(offers, winner.card_id, [])

      case winning_offer(offers, winner.variant) do
        nil ->
          []

        offer ->
          same_variant = Enum.filter(offers, &(&1.variant == winner.variant))
          domestic = cheapest_at(same_variant, market, :domestic)
          abroad = cheapest_at(same_variant, market, :abroad)

          [
            %{
              card: offer.card,
              set: offer.set,
              shop: offer.shop,
              shop_name: Shops.name(offer.shop),
              offer_url: offer.url,
              home: offer.home,
              price: winner.price,
              domestic_price: domestic && domestic.price,
              abroad_price: abroad && abroad.price,
              cardmarket: Market.in_market(offer.trend, rate, market),
              language: offer.language || "en",
              condition: offer.condition,
              variant: offer.variant,
              shops: offers |> Enum.uniq_by(& &1.shop) |> length()
            }
          ]
      end
    end)
  end

  # The cheapest compared price of each card's first printing in stock (the
  # printing its page answers with), dearest first.
  defp card_prices(market) do
    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      where:
        o.in_stock and is_nil(o.grading) and s.language == "en" and
          not is_nil(s.cardmarket_expansion_id),
      group_by: c.id,
      select: %{
        card_id: c.id,
        normal: filter(min(o.price), o.variant == :normal),
        reverse: filter(min(o.price), o.variant == :reverse),
        special: filter(min(o.price), o.variant == :special)
      }
    )
    |> Repo.all()
    |> Enum.flat_map(fn row ->
      case Guide.printing(row.normal, row.reverse, row.special) do
        nil -> []
        {variant, price} -> [%{card_id: row.card_id, variant: variant, price: price}]
      end
    end)
    |> Enum.sort_by(& &1.price, {:desc, Decimal})
  end

  defp offers_for(_market, []), do: []

  defp offers_for(market, ids) do
    from(o in subquery(Guide.compared_query(market, :some_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      left_join: p in Price,
      on: p.cardmarket_id == c.cardmarket_id,
      where:
        o.in_stock and is_nil(o.grading) and s.language == "en" and
          c.id in ^ids,
      select: %{
        card: c,
        set: s,
        price: o.price,
        shop: o.shop,
        url: o.url,
        home: o.home,
        language: o.language,
        condition: o.condition,
        variant: o.variant,
        trend: p.trend
      }
    )
    |> Repo.all()
  end

  defp winning_offer(offers, variant) do
    offers
    |> Enum.filter(&(&1.variant == variant))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  # A domestic shop's compared price is its item price. A shop abroad's is the
  # compared price too, which carries its delivery only when a shop at home
  # also has the card (`Guide.for_card/2`); otherwise it is the item price.
  # The row's `price` is the cheapest of either, so a lead needs these two
  # figures to keep the bases apart. Both are split by the market's own test
  # (`Market.domestic?/2`), the one their compared prices were built with.
  defp cheapest_at(offers, market, :domestic) do
    offers
    |> Enum.filter(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  defp cheapest_at(offers, market, :abroad) do
    offers
    |> Enum.reject(&Market.domestic?(&1.shop, market))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  # Without singles shops, what the market's card list ranks: Cardmarket's
  # trend, without a shop, as `TcgCheap.Cards.Expensive` reads it.
  defp trend_rows(market, today) do
    market
    |> Expensive.trend_ranking(today, @max_limit)
    |> Enum.map(fn row -> trend_only_row(row.card, row.set, row.price) end)
  end

  # Each card's mirrored picture, so a caller can draw the card itself: the
  # ranking's rows already carry the card and its set, and only the picture is
  # missing. The full enrich path is for readers that also show prices and
  # links; here the card is already priced by its winning offer.
  defp with_pictures(cards) do
    sources =
      Map.new(cards, fn row ->
        {row.card.id,
         row.set |> Image.single_sources(row.card.number) |> Enum.map(&Image.source_hash/1)}
      end)

    urls =
      cards
      |> Enum.flat_map(&Map.fetch!(sources, &1.card.id))
      |> Storage.mirrored_image_urls(:thumbnail)

    Enum.map(cards, fn row ->
      hash = sources |> Map.fetch!(row.card.id) |> Enum.find(&Map.has_key?(urls, &1))
      Map.put(row, :image, hash && Map.fetch!(urls, hash))
    end)
  end

  # A row the market has no shop offer for: Cardmarket's trend alone, in the
  # market's currency.
  defp trend_only_row(card, set, price) do
    %{
      card: card,
      set: set,
      shop: nil,
      shop_name: nil,
      offer_url: nil,
      home: nil,
      price: price,
      domestic_price: nil,
      abroad_price: nil,
      cardmarket: price,
      language: "en",
      condition: nil,
      variant: nil,
      shops: 0
    }
  end

  defp priced_on do
    from(p in Price, select: max(p.priced_on)) |> Repo.one()
  end
end
