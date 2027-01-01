defmodule TcgCheap.Cards.Value do
  @moduledoc """
  What the guide "Jak sprawdzić wartość karty Pokémon" reads: every English
  card in stock in a market today at its cheapest offer there, how those
  prices spread, and a typical card for each of a few prices. Its page, its
  markdown version and its link preview read the same `guide/0`; a caller
  reads `guide/1` for another market.

  Every card counts once at its cheapest in-stock, ungraded offer in a shop of
  the market, at the price the market compares
  (`TcgCheap.Cards.Guide.compared_query/2`). A special print (a stamp, a ball
  pattern) gives the card's price only when no other print is in stock, as on
  its page, so the count is the card list's of the same shops; such a card is
  no cheap or middle example. A market with no singles shop of its own has none of its own to read, so there each card counts at the item
  price of the shops abroad that sell it, as its card pages price it too. A
  market where no shop sells singles at all reads no prices: `basis` is
  `:cardmarket` (the word `TcgCheap.Cards.Priciest` uses too), with no spread
  and no examples. Without the rates to put the prices in the market's
  currency there is no spread either: the guide says it does not know rather
  than chart another country's amounts.

  A market the shops abroad price has no dearest-cards rows whose offers the
  ranking can use, so its examples come from the spread's own read
  (`spread_examples`): a cheap card near its median and a middle one near its
  ninetieth percentile, each at the cheapest shop offer the spread counts, with
  a mirrored picture of that same card. A value page's dearest example is the
  spread's own dearest card, from the same read and built the same way; the
  market's trend ranking is only a fallback (`TcgCheapWeb.Article.Rows`).
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Bands, Card, Expensive, Guide, Image, Price, Set}
  alias TcgCheap.{Repo, Storage}

  alias TcgCheap.Sealed.{Cache, Market, Shops}

  # "Co kupisz za złotówkę, a co za tysiąc?": a card for each price, in the
  # market's currency, scaled to its size by `scale/2`.
  @example_prices [1, 10, 100, 1000]

  # How many of a spread price's nearest cards a tile may look at, deepest
  # first: the offers are dense at the low bands and sparse above, so the
  # nearest few always hold a mirrored picture.
  @example_candidates 12

  @typedoc """
  A band's edge as the guide reads it: a whole amount of the market's currency
  where the region's band names one, or a `Decimal` where the band starts
  below a unit ("0.25 €").
  """
  @type edge :: integer() | Decimal.t()

  @type spread :: %{
          on: Date.t(),
          count: non_neg_integer(),
          median: Decimal.t(),
          ninetieth: Decimal.t(),
          max: Decimal.t(),
          over: non_neg_integer(),
          over_count: non_neg_integer(),
          bins: [%{from: edge(), to: edge() | nil, count: non_neg_integer()}]
        }

  @type example :: %{price: integer() | Decimal.t(), row: map()}

  @type basis :: :shops | :abroad | :cardmarket

  @type guide :: %{
          market: String.t(),
          currency: String.t(),
          basis: basis(),
          scale: pos_integer() | nil,
          spread: spread() | nil,
          examples: [example()],
          # The spread's own cheap and middle cards, for the value pages'
          # example rule (`Rows.card_value/2`), with their dearest beside them.
          spread_examples: [example()],
          # The dearest card of the spread's own read, at the dearest price
          # the spread counts; the value pages' third example, built like the
          # cheap and middle ones.
          spread_dearest: example() | nil,
          # The card `spread.max` is the price of, with that offer, whether or
          # not it has a picture to show.
          dearest: map() | nil
        }

  @doc "The guide's figures for Poland, as its page reads them."
  @spec guide() :: guide()
  def guide, do: guide(Market.poland())

  @doc """
  The spread (nil without stock, without the rates to scale it, or without a
  shop selling singles in the market) and the examples for the market, in its
  currency. Every English card in stock in the market counts once at its
  cheapest ungraded offer there (see the module doc); `basis` says which shops
  those prices are: `:shops`, the market's own singles shops; `:abroad`, the
  shops abroad that sell there when it has none at home; or `:cardmarket`
  when no shop sells singles in the market at all, the word
  `TcgCheap.Cards.Priciest` uses for that market, whose spread and examples
  are empty. The prices' spread is charted in ranges scaled to the currency
  (`scale/2`). A few typical cards stand for a few prices, from the market's
  own shops, so `examples` is empty for `:abroad` and `:cardmarket`; every
  market's value pages read their cheap and middle cards from the same read
  instead (`spread_examples`). Shared by every reader for the cache's lifetime:
  the stock is a scan of every current offer, and the read takes the time
  itself.
  """
  @spec guide(Market.t()) :: guide()
  def guide(%Market{} = market) do
    Cache.fetch({:card_value, market.code}, fn -> read(market, DateTime.utc_now()) end)
  end

  defp read(market, now) do
    today = DateTime.to_date(now)
    base = %{market: market.code, currency: market.currency, basis: basis(market)}

    case scale(market, today) do
      nil ->
        Map.merge(base, %{
          scale: nil,
          spread: nil,
          examples: [],
          spread_examples: [],
          spread_dearest: nil,
          dearest: nil
        })

      scale ->
        stock = stock(market, today)
        spread = spread(stock, today, market, scale)

        base
        |> Map.merge(%{
          scale: scale,
          spread: spread,
          examples: examples(stock, Enum.map(@example_prices, &(&1 * scale)), market, now),
          # The cheap and middle examples of the one rule every value page
          # reads: near the median and near the ninetieth percentile, from the
          # same stock read as the spread.
          spread_examples: spread_examples(stock, spread, market)
        })
        |> Map.merge(dearest(stock, spread, market))
    end
  end

  # The shops the cards are priced from, which their card pages price them at
  # (`TcgCheap.Cards.Guide.compared_query/2`): the market's own singles shops
  # when it has one, else the shops abroad that sell there, at their item
  # price (see `TcgCheap.Sealed.Shops.own_singles?/1`). A market where no shop
  # sells singles at all has no shop price, `:cardmarket`, as in
  # `TcgCheap.Cards.Priciest`.
  defp basis(market) do
    cond do
      not Shops.singles?(market) -> :cardmarket
      Shops.own_singles?(market) -> :shops
      true -> :abroad
    end
  end

  # How many units of the market's currency one złoty is worth, rounded to a
  # decade (at least 1): a forint market charts its cards in hundreds of
  # forints, a koruna market in tens of korunas, as the Polish chart does in
  # złoty. Nil without the rates to know: a chart in złoty-sized ranges would
  # be wrong, so the guide shows none.
  defp scale(%Market{code: "pl"}, _today), do: 1

  defp scale(market, today) do
    with %{rate: local} <- Market.cardmarket_rate(market, today),
         %{rate: pln} <- Market.eur_pln(today) do
      case local |> Decimal.div(pln) |> Decimal.to_float() do
        factor when factor > 0 ->
          factor |> :math.log10() |> round() |> then(&:math.pow(10, &1)) |> round() |> max(1)

        _not_positive ->
          nil
      end
    else
      _unknown -> nil
    end
  end

  # Every English card in stock in a shop of the market, once, at its cheapest
  # in-stock ungraded offer there at the price the market compares
  # (`Guide.compared_query/2`), with its Cardmarket price in the market's
  # currency when it has one. Poland reads its own shops, as it always has; a
  # market with no singles shop at home has none to read, so there the shops
  # abroad that sell it count, at the item price their card pages print.
  defp stock(market, today) do
    rate = Market.cardmarket_rate(market, today)

    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      left_join: p in Price,
      on: p.cardmarket_id == c.cardmarket_id,
      where:
        o.in_stock and is_nil(o.grading) and s.language == "en" and
          not is_nil(s.cardmarket_expansion_id),
      group_by: c.tcgdex_id,
      select:
        {c.tcgdex_id, filter(min(o.price), o.variant != :special), min(o.price), max(p.trend)}
    )
    |> at_home(market)
    |> Repo.all()
    |> Enum.map(fn {tcgdex_id, ordinary, any, trend} ->
      %{
        tcgdex_id: tcgdex_id,
        price: ordinary || any,
        special?: is_nil(ordinary),
        cardmarket: Market.in_market(trend, rate, market)
      }
    end)
  end

  # The shops whose prices a card is read at: the market's own singles shops
  # where it has one, else the shops abroad that sell there (the compared
  # query's item price), which its card pages price it at too.
  defp at_home(query, market) do
    if Shops.own_singles?(market) do
      home = Enum.filter(Shops.keys(), &Market.domestic?(&1, market))
      where(query, [o], o.shop in ^home)
    else
      query
    end
  end

  # Half cost the median or less, nine in ten the ninetieth percentile or
  # less; `over` is 100 złoty in the market's currency (scaled by `scale`) and
  # `over_count` how many cards cost more, then how many fall in each of the
  # currency's bands (`TcgCheap.Cards.Bands`), each edge a whole amount or,
  # below a unit, a `Decimal`. A market with no bands has no spread.
  defp spread([], _today, _market, _scale), do: nil

  defp spread(stock, today, market, scale) do
    case Bands.edges(market) do
      [] -> nil
      band_edges -> counted_spread(stock, today, band_edges, scale)
    end
  end

  defp counted_spread(stock, today, band_edges, scale) do
    prices = stock |> Enum.map(& &1.price) |> Enum.sort(Decimal)
    count = length(prices)
    at = fn share -> Enum.at(prices, min(count - 1, floor(count * share))) end
    edges = Enum.map(band_edges, &edge/1)
    ends = tl(edges) ++ [nil]
    over = 100 * scale

    bins =
      for {from, to} <- Enum.zip(edges, ends) do
        in_range =
          Enum.count(prices, fn price ->
            not Decimal.lt?(price, from) and (is_nil(to) or Decimal.lt?(price, to))
          end)

        %{from: from, to: to, count: in_range}
      end

    %{
      on: today,
      count: count,
      median: at.(0.5),
      ninetieth: at.(0.9),
      max: List.last(prices),
      over: over,
      over_count: Enum.count(prices, &Decimal.gt?(&1, over)),
      bins: bins
    }
  end

  defp edge(%Decimal{} = value),
    do: if(Decimal.integer?(value), do: Decimal.to_integer(value), else: value)

  # A card for about each of `prices` (in the market's currency), with a
  # picture. Of the cards a shop of the market sells within 15% of the price,
  # the one priced most like on Cardmarket, so the example is a typical card
  # rather than an odd offer; without any, the nearest. Offers far from their
  # Cardmarket price are never examples, and a price with no card is left out.
  # The example's tile shows a shop's offer (`TcgCheap.Cards.Expensive.cards/3`),
  # which is the market's own shops: a market that has no singles shop at home
  # gets the spread without examples, never another country's offers.
  defp examples(stock, prices, market, now) do
    candidates = Enum.filter(stock, &(comparable?(&1) and not &1.special?))
    nearest = for target <- prices, do: {target, typical(candidates, target)}

    # The presented rows: the card's link, picture and cheapest offer of its
    # normal print in the market's shops.
    rows =
      nearest
      |> Enum.flat_map(fn {_target, near} -> Enum.map(near, & &1.tcgdex_id) end)
      |> Enum.uniq()
      |> Expensive.cards(market, now)
      |> Map.new(&{&1.card.tcgdex_id, &1})

    {examples, _used} = Enum.flat_map_reduce(nearest, MapSet.new(), &pick(&1, &2, rows))
    examples
  end

  # Two cards of the spread's own read, one cheap near its median and one in
  # the middle near its ninetieth percentile: a rule that spans the range for
  # every market, own shops or shops abroad. Each is a card with a mirrored
  # picture of its own and the cheapest offer of the same read, so a tile never
  # shows another country's picture or a price the chart does not count.
  defp spread_examples(_stock, nil, _market), do: []

  defp spread_examples(stock, spread, market) do
    stock = Enum.reject(stock, & &1.special?)
    targets = [spread.median, spread.ninetieth]

    nearest =
      Enum.map(targets, fn target ->
        stock
        |> Enum.sort_by(&distance(&1.price, target))
        |> Enum.take(@example_candidates)
      end)

    shown = nearest |> List.flatten() |> picturing(market)

    {examples, _used} =
      Enum.flat_map_reduce(nearest, MapSet.new(), fn near, used ->
        case example(near, shown, used) do
          nil -> {[], used}
          example -> {[example], MapSet.put(used, example.row.card.tcgdex_id)}
        end
      end)

    examples
  end

  # The dearest card of the spread's own read, at the price the spread's
  # dearest figure counts: the value pages' third example, built like the
  # cheap and middle ones. Same candidates and picture rule as
  # `spread_examples/3`.
  # `dearest` is the card of that figure itself, picture or none.
  defp dearest(_stock, nil, _market), do: %{spread_dearest: nil, dearest: nil}

  defp dearest(stock, spread, market) do
    near =
      stock
      |> Enum.sort_by(&distance(&1.price, spread.max))
      |> Enum.take(@example_candidates)

    shown = picturing(near, market)

    dearest = shown[hd(near).tcgdex_id]
    # The offer is read after the spread: one that changed since is not named.
    unchanged? = dearest && dearest.offer && Decimal.equal?(dearest.offer.price, spread.max)

    %{
      spread_dearest: example(near, shown, MapSet.new()),
      dearest: if(unchanged?, do: dearest)
    }
  end

  # The nearest of a price's candidates a tile can show: a mirrored picture
  # and a shop offer of the same read, not already another price's example.
  # The row keeps the shape of `TcgCheap.Cards.Expensive.cards/3`'s, so the
  # layout draws both pages' cards alike.
  defp example(near, shown, used) do
    Enum.find_value(near, fn candidate ->
      row = shown[candidate.tcgdex_id]

      if row && row.image && row.offer && not MapSet.member?(used, row.card.tcgdex_id),
        do: %{price: row.offer.price, row: row}
    end)
  end

  # The candidates as their tiles need them, in one read: the card's public
  # identity and its pictures (`Guide.enrich/3`) and the cheapest in-stock
  # offer of the shops the spread counts. A market with singles shops of its
  # own counts those shops alone (`at_home/2`), so its tiles head with the
  # cheapest offer of a shop at home and carry no delivery label of their
  # own: the domestic phrase the layout already names that basis with. A
  # market without shops of its own counts the shops abroad at their item
  # price, as `Guide.enrich/3` heads them, and keeps the separate-delivery
  # label those prices carry.
  defp picturing(candidates, market) do
    ids = candidates |> Enum.map(& &1.tcgdex_id) |> Enum.uniq()

    rows =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        left_join: p in Price,
        on: p.cardmarket_id == c.cardmarket_id,
        where: c.tcgdex_id in ^ids,
        select: {c, s, p}
      )
      |> Repo.all()

    sets = rows |> Enum.map(&elem(&1, 1)) |> Enum.uniq_by(& &1.id)
    cards = rows |> Enum.map(fn {card, _set, price} -> %{card | cardmarket_price: price} end)
    cards = Guide.enrich(cards, sets, market)
    domestic = domestic_offers(cards, market)
    thumbnails = mirrored(cards, :thumbnail)
    details = mirrored(cards, :detail)

    Map.new(cards, fn card ->
      hash =
        card.image_sources
        |> Enum.map(&Image.source_hash/1)
        |> Enum.find(&Map.has_key?(thumbnails, &1))

      at_home = Map.get(domestic, card.id)

      offer = at_home || spread_offer(card)

      {card.tcgdex_id,
       %{
         card: card,
         offer: offer,
         delivery: if(at_home, do: nil, else: :separate),
         image: hash && thumbnails[hash],
         image_large: hash && details[hash]
       }}
    end)
  end

  # The offer the spread counts a card at: a special print only where it is all
  # there is.
  defp spread_offer(%{ordinary_offer: %{} = offer}),
    do: Map.take(offer, [:price, :shop, :variant])

  defp spread_offer(%{offer_price: nil}), do: nil

  defp spread_offer(card),
    do: %{price: card.offer_price, shop: card.offer_shop, variant: card.offer_variant}

  # The cheapest in-stock, ungraded offer of a shop at home, priced as the
  # market compares it, per card: the same shops and prices the spread
  # counts in a market that has shops of its own. Empty in a market without
  # them, whose tiles keep the enrich read above. A candidate without such
  # an offer keeps that read too.
  defp domestic_offers(cards, market) do
    if Shops.own_singles?(market) do
      home = Shops.keys() |> Enum.filter(&Market.domestic?(&1, market)) |> MapSet.new()

      cards
      |> Enum.map(& &1.id)
      |> Guide.current_offers()
      |> Enum.filter(&(&1.in_stock and is_nil(&1.grading) and MapSet.member?(home, &1.shop)))
      |> Market.compared(market, Date.utc_today())
      |> Enum.group_by(& &1.card_id)
      |> Map.new(fn {id, offers} -> {id, cheapest_offer(offers)} end)
    else
      %{}
    end
  end

  # A special print only where it is all there is, as in the spread's count.
  defp cheapest_offer(offers) do
    ordinary = Enum.reject(offers, &(&1.variant == :special))
    cheapest = Enum.min_by(if(ordinary == [], do: offers, else: ordinary), & &1.price, Decimal)
    Map.take(cheapest, [:price, :shop, :variant])
  end

  defp mirrored(cards, variant) do
    cards
    |> Enum.flat_map(& &1.image_sources)
    |> Enum.map(&Image.source_hash/1)
    |> Storage.mirrored_image_urls(variant)
  end

  # A shop price within twice its Cardmarket price either way.
  defp comparable?(%{price: price, cardmarket: %Decimal{} = cardmarket}),
    do: Decimal.positive?(price) and Decimal.positive?(cardmarket) and near?(price, cardmarket, 2)

  defp comparable?(_card), do: false

  defp typical(candidates, target) do
    ordered =
      case Enum.filter(candidates, &near?(&1.price, target, 1.15)) do
        [] -> Enum.sort_by(candidates, &distance(&1.price, target))
        window -> Enum.sort_by(window, &distance(&1.price, &1.cardmarket))
      end

    Enum.take(ordered, 8)
  end

  # The first near card with a picture and an offer near the price, not
  # already an example of another price.
  defp pick({target, near}, used, rows) do
    case Enum.find_value(near, &shown(rows[&1.tcgdex_id], target, used)) do
      nil -> {[], used}
      row -> {[%{price: target, row: row}], MapSet.put(used, row.card.tcgdex_id)}
    end
  end

  defp shown(%{offer: %{price: price}, image: "" <> _, card: card} = row, target, used) do
    if not MapSet.member?(used, card.tcgdex_id) and near?(price, target, 4 / 3), do: row
  end

  defp shown(_row, _target, _used), do: nil

  # Within `factor` of each other either way.
  defp near?(price, other, factor), do: distance(price, other) <= :math.log(factor)

  defp distance(price, other),
    do: abs(:math.log(Decimal.to_float(price) / to_float(other)))

  defp to_float(%Decimal{} = value), do: Decimal.to_float(value)
  defp to_float(value), do: value / 1
end
