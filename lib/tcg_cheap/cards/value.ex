defmodule TcgCheap.Cards.Value do
  @moduledoc """
  What the guide "Jak sprawdzić wartość karty Pokémon" reads: every English
  card in stock in a market today at its cheapest offer there, how those
  prices spread, and a typical card for each of a few prices. Its page, its
  markdown version and its link preview read the same `guide/0`; a caller
  reads `guide/1` for another market.

  Every card counts once at its cheapest in-stock, ungraded offer in a shop of
  the market, at the price the market compares
  (`TcgCheap.Cards.Guide.compared_query/2`). A market with no singles shop of
  its own has none of its own to read, so there each card counts at the item
  price of the shops abroad that sell it, as its card pages price it too. A
  market where no shop sells singles at all reads no prices: `basis` is
  `:cardmarket` (the word `TcgCheap.Cards.Priciest` uses too), with no spread
  and no examples. Without the rates to put the prices in the market's
  currency there is no spread either: the guide says it does not know rather
  than chart another country's amounts.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Bands, Card, Expensive, Guide, Price, Set}
  alias TcgCheap.Repo

  alias TcgCheap.Sealed.{Cache, Market, Shops}

  # "Co kupisz za złotówkę, a co za tysiąc?": a card for each price, in the
  # market's currency, scaled to its size by `scale/2`.
  @example_prices [1, 10, 100, 1000]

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

  @type example :: %{price: integer(), row: map()}

  @type basis :: :shops | :abroad | :cardmarket

  @type guide :: %{
          market: String.t(),
          currency: String.t(),
          basis: basis(),
          scale: pos_integer() | nil,
          spread: spread() | nil,
          examples: [example()]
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
  own shops, so `examples` is empty for `:abroad` and `:cardmarket`. Shared
  by every reader for the cache's lifetime: the stock is a scan of every
  current offer, and the read takes the time itself.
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
        Map.merge(base, %{scale: nil, spread: nil, examples: []})

      scale ->
        stock = stock(market, today)

        Map.merge(base, %{
          scale: scale,
          spread: spread(stock, today, market, scale),
          examples: examples(stock, Enum.map(@example_prices, &(&1 * scale)), market, now)
        })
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
      select: {c.tcgdex_id, min(o.price), max(p.trend)}
    )
    |> at_home(market)
    |> Repo.all()
    |> Enum.map(fn {tcgdex_id, price, trend} ->
      %{tcgdex_id: tcgdex_id, price: price, cardmarket: Market.in_market(trend, rate, market)}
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
    candidates = Enum.filter(stock, &comparable?/1)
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
