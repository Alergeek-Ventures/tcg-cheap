defmodule TcgCheap.Cards.Deck do
  @moduledoc """
  A pasted decklist priced in the market's shops: every card at its cheapest
  playable printing in stock, bought from the few shops that make the whole
  deck cheapest with their deliveries. A sealed product whose cards are known
  (`TcgCheap.Sealed.ProductContents`) joins the basket when it is cheaper than
  its cards one by one.
  """
  import Ecto.Query

  alias TcgCheap.Cards.{Card, Expensive, Guide, Image, Reference, Set}
  alias TcgCheap.{Repo, Sealed, Storage}
  alias TcgCheap.Sealed.{Cache, Market, Shops}

  @basic_energy ~r/\A(basic )?(\{\w\}|grass|fire|water|lightning|psychic|fighting|darkness|metal|dragon|fairy) energy\z/i
  # "4 Dreepy TWM 128", as TCG Live and Limitless write it; TCG Live ends the
  # line of a reverse holo with "PH".
  @line ~r/\A(?:\*\s*)?([0-9]{1,2})x?\s+(.+?)(?:\s+([A-Z][A-Z0-9-]{1,5})\s+([A-Z]*\d+[a-z]?)(?:\s+PH)?)?\z/u
  # What TCG Live calls a set that the guide knows by another code.
  @set_codes %{"PR-SV" => "SVP"}
  # A deck's cards, and the bytes no list of them and no line of it needs.
  @max_cards 60
  @max_bytes 20_000
  @max_line_bytes 200
  @max_shops 4
  # The sealed products tried in a basket, the most promising first.
  @max_boxes 5
  # A shop's place in the basket search is kept in the low digits of its price.
  @places 1000
  # More than any basket costs, in cents of any currency.
  @no_other_way 1_000_000_000

  @type line :: %{
          count: pos_integer(),
          name: String.t(),
          set: String.t() | nil,
          number: String.t() | nil,
          kind: :pokemon | :trainer | :energy | nil
        }

  @type decklist :: %{cards: [line()], energy: non_neg_integer()}

  @doc """
  The lines of a decklist, basic Energy only counted: every shop gives it away
  or sells it for next to nothing. `:too_long` for more cards than a deck has.
  """
  @spec parse(String.t()) :: {:ok, decklist()} | {:error, :no_cards | :too_long}
  def parse(text) when byte_size(text) > @max_bytes, do: {:error, :too_long}

  def parse(text) do
    {energy, cards} =
      text
      |> String.replace("\0", "")
      |> String.split(["\n", "\r"], trim: true)
      |> Enum.map(&(&1 |> String.trim() |> plain()))
      |> Enum.reject(&(byte_size(&1) > @max_line_bytes))
      |> Enum.reduce({nil, []}, &read_line/2)
      |> elem(1)
      |> Enum.reverse()
      |> Enum.split_with(&(&1.name =~ @basic_energy))

    cond do
      cards == [] -> {:error, :no_cards}
      copies(cards) + copies(energy) > @max_cards -> {:error, :too_long}
      true -> {:ok, %{cards: cards, energy: copies(energy)}}
    end
  end

  defp read_line(text, {kind, lines}) do
    case {heading(text), Regex.run(@line, text)} do
      {nil, [_, count, name | print]} when count not in ["0", "00"] ->
        {set, number} = if print == [], do: {nil, nil}, else: List.to_tuple(print)

        line = %{
          count: String.to_integer(count),
          name: name,
          set: Map.get(@set_codes, set, set),
          number: number,
          kind: kind
        }

        {kind, [line | lines]}

      {nil, _no_card} ->
        {kind, lines}

      {heading, _} ->
        {heading, lines}
    end
  end

  defp heading(text) do
    cond do
      text =~ ~r/\Apok[eé]mon\s*[:(]?\s*\d*\)?\z/iu -> :pokemon
      text =~ ~r/\Atrainers?\s*[:(]?\s*\d*\)?\z/i -> :trainer
      text =~ ~r/\Aenergy\s*[:(]?\s*\d*\)?\z/i -> :energy
      true -> nil
    end
  end

  defp plain(name), do: String.replace(name, "’", "'")

  @doc """
  The deck in the market's shops: the `baskets` of one shop, of two and so on,
  the place of the `cheapest` among them, and the cards of the list and their
  pictures by card id (`cards`, `images`). The whole deck in one order at
  Cardmarket is `whole_order` and the last of the `baskets`, never the
  `cheapest`: its price is an estimate, as one seller rarely has every card at
  its trend. It is nil when Cardmarket has a price for fewer of the cards, or
  when no shop is in the baskets and they are that order already.

  A basket's `parcels` hold the shop's `rows` (`{line, count, offer}`) and
  `boxes` (a sealed product with the lines it `covers`). The cards its shops
  do not sell are an order at Cardmarket (`cardmarket`, nil without one), and
  `left` are the lines without a price there either. `total` is all of it with
  every delivery. A parcel's `to_free` is what is missing to its free delivery
  when that is less than the delivery. Prices are in the market's currency.
  """
  @spec price(decklist(), Market.t()) :: map()
  def price(%{cards: cards, energy: energy}, %Market{} = market) do
    today = Date.utc_today()
    found = printings(cards, market)
    lines = found |> merge() |> with_offers(market, today)
    all = lines |> Enum.flat_map(& &1.printings) |> Enum.uniq_by(& &1.id)

    baskets = baskets(lines, boxes(market, today), market, today)
    cheapest = cheapest_basket(baskets)
    whole_order = whole_order(lines, Enum.at(baskets, cheapest), market, today)

    %{
      total: copies(lines),
      energy: energy,
      cards: Map.new(all, &{&1.id, &1}),
      images: images(all),
      baskets: baskets ++ List.wrap(whole_order),
      cheapest: cheapest,
      whole_order: whole_order
    }
  end

  @doc "Pictures of three of the list's Pokémon, the one that names the deck last, on top."
  @spec fan(decklist(), String.t(), Market.t()) :: [String.t()]
  def fan(%{cards: lines}, lead, market) do
    cards =
      lines
      |> Enum.filter(&(&1.kind == :pokemon))
      |> Enum.uniq_by(& &1.name)
      |> Enum.sort_by(&{&1.name != lead, not String.ends_with?(&1.name, " ex")})
      |> Enum.take(3)
      |> printings(market)
      |> Enum.map(& &1.card)
      |> Enum.reject(&is_nil/1)

    images = images(cards)
    cards |> Enum.map(&images[&1.id]) |> Enum.reject(&is_nil/1) |> Enum.reverse()
  end

  # Each line with the cards it may be played as (`printings`, and `every_set?`
  # when they were looked for in all of them), the one it
  # names (`card`), nil for a card the guide does not know, and the cheapest at
  # Cardmarket (`market_card`), nil when none has a price there.
  defp printings(lines, market) do
    names = lines |> Enum.map(&String.downcase(&1.name)) |> Enum.uniq()

    cards =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id),
        where: fragment("lower(replace(?, '’', ''''))", c.name) in ^names
      )
      |> Repo.all()
      |> Ash.load!([:tcgdex_set, :cardmarket_price])

    sets = cards |> Enum.map(& &1.tcgdex_set) |> Enum.uniq_by(& &1.id)

    by_name =
      cards
      |> Guide.enrich(sets, market)
      |> Enum.group_by(&(&1.name |> plain() |> String.downcase()))

    for line <- lines do
      {printings, every_set?} =
        playable(line, Map.get(by_name, String.downcase(line.name), []))

      market_card = cheapest_at_cardmarket(printings)

      Map.merge(line, %{
        printings: printings,
        every_set?: every_set?,
        market_card: market_card,
        card: Enum.find(printings, &exact?(line, &1)) || market_card || List.first(printings)
      })
    end
  end

  # The prints the line may be played as, and whether they were looked for in
  # every set. A Trainer or a special Energy plays the same from any set. Two
  # Pokémon of one name can differ, also within a set (four Deoxys in Chaos
  # Rising), so a Pokémon is any print with the text of the one the list names.
  # Where that text is not known, it is the named print, or another of its set
  # where the set numbers only one card of the name.
  defp playable(line, cards) do
    in_set = Enum.filter(cards, &(&1.tcgdex_set.abbreviation == line.set))
    key = Enum.find_value(in_set, &(exact?(line, &1) && &1.play_key))

    cond do
      key -> {Enum.filter(cards, &(&1.play_key == key)), true}
      is_nil(line.set) or line.kind in [:trainer, :energy] -> {cards, true}
      Enum.count(in_set, &numbered?/1) > 1 -> {Enum.filter(in_set, &exact?(line, &1)), false}
      true -> {in_set, false}
    end
  end

  # Whether the card is within its set's printed count: secret rares, which
  # reprint its cards, come after it. Promos have no such count.
  defp numbered?(%{number: number, tcgdex_set: %{official_card_count: count}}) do
    case Integer.parse(number) do
      {number, _rest} -> count in [nil, 0] or number <= count
      :error -> false
    end
  end

  # An old card's trend does not say what it costs, so it only stands in when no
  # newer print has a price.
  defp cheapest_at_cardmarket(printings),
    do:
      printings
      |> Enum.filter(&Guide.price/1)
      |> Enum.min_by(
        &{Expensive.old_card?(&1), cents(Guide.price(&1))},
        fn -> nil end
      )

  defp exact?(line, card),
    do:
      card.tcgdex_set.abbreviation == line.set and
        String.trim_leading(card.number, "0") == String.trim_leading(line.number || "", "0")

  # A list may name one card in two lines (two prints of a Trainer).
  defp merge(lines) do
    key = fn
      %{printings: []} = line -> {line.name, line.set, line.number}
      %{printings: printings} -> printings |> Enum.map(& &1.id) |> Enum.sort()
    end

    counts = lines |> Enum.group_by(key, & &1.count) |> Map.new(fn {k, v} -> {k, Enum.sum(v)} end)

    lines
    |> Enum.uniq_by(key)
    |> Enum.with_index(fn line, id -> Map.merge(line, %{id: id, count: counts[key.(line)]}) end)
  end

  # A collector's print is not what a player looks for: a card in stock only as
  # one has no offer here, and `dear` names its price.
  defp with_offers(lines, market, today) do
    offers =
      lines
      |> Enum.flat_map(& &1.printings)
      |> Enum.map(& &1.id)
      |> Enum.uniq()
      |> Guide.current_offers()
      |> Enum.filter(&(&1.in_stock and is_nil(&1.grading)))
      |> at_item_price(market, today)
      |> Enum.group_by(& &1.card_id)

    # In złoty as the limits were chosen, in the market's currency.
    [margin, flat] = for pln <- [20, 60], do: Market.pln_limit(Decimal.new(pln), market, today)

    for line <- lines do
      limit = usual_to(line, margin, flat)

      {usual, dear} =
        line.printings
        |> Enum.flat_map(&Map.get(offers, &1.id, []))
        |> Enum.split_with(&(is_nil(limit) or Decimal.lte?(&1.price, limit)))

      Map.merge(line, %{offers: cheapest_by_shop(usual), dear: cheapest(dear)})
    end
  end

  # Over this price an offer is of a collector's print, against the cheapest
  # printing at Cardmarket; flat when the one the list names has no price there.
  defp usual_to(line, margin, flat) do
    cond do
      is_nil(line.market_card) or is_nil(Guide.price(line.card)) -> flat
      is_nil(margin) -> nil
      true -> line.market_card |> Guide.price() |> Decimal.mult(4) |> Decimal.add(margin)
    end
  end

  # The offers of the market's shops at the price of the item alone: a parcel
  # has one delivery for all its cards.
  defp at_item_price(offers, market, today),
    do: for({offer, item, _} <- Market.priced(offers, market, today), do: %{offer | price: item})

  # At one price the ordinary print, as on a card's page: a patterned copy is
  # not what the list asks for. A sealed product's offer has no print.
  defp cheapest(offers),
    do:
      Enum.min_by(
        offers,
        &{cents(&1.price), Map.get(&1, :variant, :normal) != :normal},
        fn -> nil end
      )

  defp cheapest_by_shop(offers),
    do:
      offers |> Enum.group_by(& &1.shop) |> Map.new(fn {shop, list} -> {shop, cheapest(list)} end)

  # The sealed products in the market's shops whose cards are known. The World
  # Championships decks have their own card backs and are not allowed in play.
  defp boxes(market, today) do
    Cache.fetch({__MODULE__, :boxes, market.code}, fn ->
      products =
        [
          query: [
            filter: [edition: :en, contents: [is_nil: false]],
            select: [:name, :slug, :kind, :contents]
          ],
          load: [:stored_photo_small_url]
        ]
        |> Sealed.list_products!()
        |> Enum.reject(&String.starts_with?(&1.name, "WCD "))
        |> Enum.map(
          &%{
            product: Map.take(&1, [:id, :name, :slug, :kind, :stored_photo_small_url]),
            cards: fixed_cards(&1)
          }
        )
        |> Enum.reject(&(&1.cards == %{}))

      offers =
        DateTime.utc_now()
        |> Sealed.current_offers(Enum.map(products, & &1.product.id),
          select: [
            :product_id,
            :url,
            :price,
            :shop_price,
            :currency,
            :market_prices,
            :in_stock,
            :preorder
          ]
        )
        |> Enum.filter(&(&1.in_stock and not &1.preorder))
        |> at_item_price(market, today)
        |> Enum.map(&Map.take(&1, [:product_id, :shop, :url, :price]))
        |> Enum.group_by(& &1.product_id)

      for box <- products,
          own = offers[box.product.id],
          do: Map.put(box, :offers, cheapest_by_shop(own))
    end)
  end

  # Copies by TCGdex id. A deck's list is for one deck, a row of cards' for the
  # whole row; a random deck promises none of its cards.
  defp fixed_cards(%{contents: %{items: items}}) do
    items
    |> Enum.flat_map(fn
      %{type: :deck, cards: [_ | _] = cards, quantity: decks} ->
        Enum.map(cards, &{&1.tcgdex_id, &1.quantity * decks})

      %{type: :card, cards: [_ | _] = cards} ->
        Enum.map(cards, &{&1.tcgdex_id, &1.quantity})

      %{type: type, tcgdex_id: id, quantity: quantity} when type in [:card, :promo_card] ->
        [{id, quantity}]

      _other ->
        []
    end)
    |> Enum.reject(fn {id, _copies} -> is_nil(id) end)
    |> Enum.reduce(%{}, fn {id, copies}, sum -> Map.update(sum, id, copies, &(&1 + copies)) end)
  end

  # The best basket of one shop, of two, and so on, as long as another parcel
  # is worth it (`gap/2`).
  defp baskets(lines, boxes, market, today) do
    deliveries = deliveries(lines, boxes, market, today)
    priced = Enum.map(lines, &%{&1 | offers: Map.take(&1.offers, Map.keys(deliveries))})

    [nil | promising(boxes, priced, deliveries)]
    |> Enum.flat_map(&best_by_size(priced, &1, deliveries))
    |> Enum.filter(&(&1.cost < without_shops(priced, deliveries)))
    |> Enum.group_by(& &1.size)
    |> Enum.sort()
    |> Enum.map(fn {_size, plans} -> Enum.min_by(plans, & &1.cost) end)
    |> Enum.reduce([], fn plan, kept ->
      if kept == [] or plan.cost < hd(kept).cost, do: [plan | kept], else: kept
    end)
    |> Enum.reverse()
    |> or_none(lines)
    |> Enum.map(&basket(&1, lines, deliveries, market, today))
    |> then(fn baskets ->
      Enum.reject(baskets, fn basket -> Enum.any?(baskets, &better?(&1, basket)) end)
    end)
  end

  # Whether a basket is cheaper with no more to order at Cardmarket.
  defp better?(basket, other) do
    basket.found >= other.found and from_cardmarket(basket) <= from_cardmarket(other) and
      Decimal.lt?(basket.total, other.total)
  end

  @doc "How many of the basket's cards are ordered at Cardmarket."
  @spec from_cardmarket(map()) :: non_neg_integer()
  def from_cardmarket(%{cardmarket: nil}), do: 0
  def from_cardmarket(%{cardmarket: %{copies: copies}}), do: copies

  # What no parcel at all costs in the comparison: every card is missing.
  defp without_shops(lines, deliveries) do
    delivery = usual_delivery(deliveries)
    Enum.sum_by(lines, &gap({&1, &1.count}, delivery))
  end

  # A deck no shop has a card of, or only with a delivery that costs far more
  # than the cards, is ordered whole at Cardmarket.
  defp or_none([], lines), do: [no_shops(lines)]
  defp or_none(plans, _lines), do: plans

  defp no_shops(lines), do: %{box: nil, choices: Map.new(lines, &{&1.id, {&1.count, nil}})}

  defp whole_order(_lines, %{parcels: []}, _market, _today), do: nil

  defp whole_order(lines, basket, market, today) do
    order = lines |> no_shops() |> basket(lines, %{}, market, today)
    if order.found >= basket.found, do: order
  end

  # The place of the cheapest basket among those with the most cards priced.
  defp cheapest_basket(baskets) do
    baskets
    |> Enum.with_index()
    |> Enum.min_by(fn {basket, _place} -> {-basket.found, cents(basket.total)} end)
    |> elem(1)
  end

  # What each shop charges for its cheapest delivery to the market and from
  # which sum it is free, in cents. A shop that does not say is left out: a
  # basket with it has no total to compare.
  defp deliveries(lines, boxes, market, today) do
    keys = Enum.flat_map(lines ++ boxes, &Map.keys(&1.offers))

    for key <- Enum.uniq(keys),
        %{shipping_from: %Decimal{} = price, free_shipping_from: free} <-
          [delivery(Shops.fetch(key), market, today)],
        into: %{},
        do: {key, {cents(price), free && cents(free)}}
  end

  defp delivery({:ok, shop} = fetched, market, today) do
    case Market.terms(fetched, market) do
      :domestic -> if shop.currency == market.currency, do: shop
      terms -> Market.delivery_cost(terms, market, today)
    end
  end

  defp delivery(:error, _market, _today), do: nil

  # The sealed products worth trying: ones that cost no more than the cards the
  # deck takes from them and a delivery saved.
  defp promising(boxes, lines, deliveries) do
    saved =
      deliveries |> Enum.map(fn {_shop, {price, _free}} -> price end) |> Enum.max(fn -> 0 end)

    boxes
    |> Enum.flat_map(fn box ->
      offers = Map.take(box.offers, Map.keys(deliveries))
      covers = covers(box, lines)

      if offers == %{} or covers == %{},
        do: [],
        else: [Map.merge(box, %{offers: offers, covers: covers})]
    end)
    |> Enum.map(fn box ->
      worth = Enum.sum_by(lines, &(Map.get(box.covers, &1.id, 0) * worth(&1)))
      {worth + saved - cents(cheapest(Map.values(box.offers)).price), box}
    end)
    |> Enum.filter(fn {gain, _box} -> gain > 0 end)
    |> Enum.sort_by(&elem(&1, 0), :desc)
    |> Enum.take(@max_boxes)
    |> Enum.map(&elem(&1, 1))
  end

  defp covers(box, lines) do
    for line <- lines,
        copies = Enum.sum_by(line.printings, &Map.get(box.cards, &1.tcgdex_id, 0)),
        copies > 0,
        into: %{},
        do: {line.id, min(copies, line.count)}
  end

  # One copy of the card, in a shop or at Cardmarket, whichever is cheaper.
  defp worth(line) do
    offer = line.offers |> Map.values() |> cheapest()

    [offer && offer.price, line.market_card && Guide.price(line.market_card)]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&cents/1)
    |> Enum.min(fn -> 0 end)
  end

  # What a basket pays, in comparison only, for a card it does not have: half
  # as much again as the card and half a usual delivery, as the cards ordered at
  # Cardmarket share one. So a card joins the basket when a shop sells it near
  # its price, and not with a parcel from abroad that costs more than the card.
  # With a smaller share nearly every deck would be a Cardmarket order alone.
  # One without a price at Cardmarket comes from a shop or not at all.
  defp gap({%{market_card: nil}, _need}, _delivery), do: @no_other_way
  defp gap({line, need}, delivery), do: div(worth(line) * need * 3 + delivery, 2)

  # The middle one of the deliveries, in cents.
  defp usual_delivery(deliveries) when deliveries == %{}, do: 0

  defp usual_delivery(deliveries) do
    prices = deliveries |> Enum.map(fn {_shop, {price, _free}} -> price end) |> Enum.sort()
    Enum.at(prices, div(length(prices), 2))
  end

  # The cheapest choice of one shop, of two and so on up to @max_shops, among
  # all of them. Each shop is a list of its prices, one for every line still to
  # buy and the sealed product first; choosing a shop takes the lower price of
  # each. An atom sorts after every number, so `:none` never wins.
  defp best_by_size(lines, box, deliveries) do
    delivery = usual_delivery(deliveries)

    needs =
      for line <- lines,
          need = line.count - ((box && Map.get(box.covers, line.id)) || 0),
          need > 0,
          do: {line.id, need, line.offers, gap({line, need}, delivery)}

    needs = if box, do: [{:box, 1, box_offers(box, needs, deliveries), 0} | needs], else: needs
    shops = needs |> Enum.flat_map(fn {_, _, offers, _} -> Map.keys(offers) end) |> Enum.uniq()

    vectors = for {shop, place} <- Enum.with_index(shops), do: vector(needs, shop, place)

    context = %{
      needs: Enum.map(needs, fn {_id, need, _offers, gap} -> {need, gap} end),
      deliveries: shops |> Enum.map(&deliveries[&1]) |> List.to_tuple(),
      box?: box != nil
    }

    vectors
    |> choose(Enum.map(needs, fn _ -> :none end), 1, %{}, context)
    |> Enum.map(fn {size, {cost, total, prices}} ->
      %{size: size, cost: cost, total: total, box: box, choices: choices(needs, prices, shops)}
    end)
  end

  defp vector(needs, shop, place) do
    for {_id, _need, offers, _gap} <- needs,
        do: if(offer = offers[shop], do: cents(offer.price) * @places + place, else: :none)
  end

  # Of each line, how many to buy and in which shop, nil for none.
  defp choices(needs, prices, shops) do
    for {{id, need, _offers, _gap}, price} <- Enum.zip(needs, prices),
        into: %{},
        do: {id, {need, if(price != :none, do: Enum.at(shops, rem(price, @places)))}}
  end

  # A product is in many more shops than cards are: besides the shops that sell
  # the deck's cards, only the two cheapest with their delivery can win.
  defp box_offers(box, needs, deliveries) do
    selling = needs |> Enum.flat_map(fn {_, _, offers, _} -> Map.keys(offers) end) |> MapSet.new()
    {beside, others} = Map.split_with(box.offers, fn {shop, _} -> shop in selling end)

    others
    |> Enum.sort_by(fn {shop, offer} -> cents(offer.price) + elem(deliveries[shop], 0) end)
    |> Enum.take(2)
    |> Map.new()
    |> Map.merge(beside)
  end

  defp choose([], _prices, _size, best, _context), do: best

  defp choose([vector | rest], prices, size, best, context) do
    taken = Enum.zip_with(prices, vector, &min/2)

    best =
      case score(taken, context) do
        nil -> best
        score -> Map.update(best, size, score, &min(&1, score))
      end

    best = if size < @max_shops, do: choose(rest, taken, size + 1, best, context), else: best
    choose(rest, prices, size, best, context)
  end

  # `{total with the gaps, total, prices}`; nil for shops without the sealed product.
  defp score([:none | _], %{box?: true}), do: nil

  defp score(prices, %{needs: needs, deliveries: deliveries}) do
    {gaps, spent} = spend(prices, needs, 0, %{})

    total =
      Enum.reduce(spent, 0, fn {place, items}, sum ->
        sum + items + shipping(elem(deliveries, place), items)
      end)

    {total + gaps, total, prices}
  end

  defp spend([], [], gaps, spent), do: {gaps, spent}

  defp spend([:none | prices], [{_need, gap} | needs], gaps, spent),
    do: spend(prices, needs, gaps + gap, spent)

  defp spend([price | prices], [{need, _gap} | needs], gaps, spent) do
    cost = div(price, @places) * need
    spent = Map.update(spent, rem(price, @places), cost, &(&1 + cost))
    spend(prices, needs, gaps, spent)
  end

  defp shipping({_price, free}, items) when is_integer(free) and items >= free, do: 0
  defp shipping({price, _free}, _items), do: price

  defp to_free({price, free}, items)
       when is_integer(free) and items < free and free - items < price,
       do: amount(free - items)

  defp to_free(_delivery, _items), do: nil

  defp basket(%{box: box, choices: choices}, lines, deliveries, market, today) do
    bought =
      for line <- lines, {need, shop} when shop != nil <- [choices[line.id]] do
        {shop, {line, need, line.offers[shop]}}
      end

    rows = Enum.group_by(bought, &elem(&1, 0), &elem(&1, 1))

    boxes =
      case choices[:box] do
        nil ->
          %{}

        {1, shop} ->
          covers = for line <- lines, copies = box.covers[line.id], do: {line, copies}
          %{shop => [%{product: box.product, offer: box.offers[shop], covers: covers}]}
      end

    parcels =
      for shop <- Enum.uniq(Map.keys(boxes) ++ Map.keys(rows)) do
        rows = Map.get(rows, shop, [])
        boxes = Map.get(boxes, shop, [])

        items =
          Enum.sum_by(rows, fn {_line, count, offer} -> count * cents(offer.price) end) +
            Enum.sum_by(boxes, &cents(&1.offer.price))

        %{
          shop: shop,
          rows: rows,
          boxes: boxes,
          items: amount(items),
          delivery: amount(shipping(deliveries[shop], items)),
          to_free: to_free(deliveries[shop], items)
        }
      end

    missing = for line <- lines, {need, nil} <- [choices[line.id]], do: %{line | count: need}
    {cardmarket, left} = order(missing, market, today)
    orders = Enum.reject([cardmarket | parcels], &is_nil/1)
    items = sum(orders, & &1.items)
    deliveries = sum(orders, & &1.delivery)

    %{
      parcels: Enum.sort_by(parcels, &{&1.boxes == [], -length(&1.rows), &1.shop}),
      cardmarket: cardmarket,
      left: left,
      found: copies(lines) - copies(left),
      items: items,
      deliveries: deliveries,
      total: Decimal.add(items, deliveries)
    }
  end

  # The cards at Cardmarket at their trend, sent as one parcel of that value,
  # and the lines without a price there.
  defp order(lines, market, today) do
    {priced, left} = Enum.split_with(lines, & &1.market_card)
    value = sum(priced, &Decimal.mult(&1.market_card.cardmarket_price.trend, &1.count))

    case priced != [] and Reference.shipping_eur(value, market) do
      %Decimal{} = shipping ->
        {%{
           lines: priced,
           copies: copies(priced),
           items: sum(priced, &Decimal.mult(Guide.price(&1.market_card), &1.count)),
           delivery: Market.in_market(shipping, Market.cardmarket_rate(market, today), market)
         }, left}

      _none ->
        {nil, lines}
    end
  end

  defp copies(lines), do: Enum.sum_by(lines, & &1.count)
  defp sum(list, value), do: Enum.reduce(list, Decimal.new(0), &Decimal.add(value.(&1), &2))

  defp cents(price), do: price |> Decimal.mult(100) |> Decimal.round() |> Decimal.to_integer()
  defp amount(cents), do: Decimal.new(1, cents, -2)

  # The mirrored thumbnail of each card.
  defp images(cards) do
    mirrored =
      cards
      |> Enum.flat_map(& &1.image_sources)
      |> Enum.map(&Image.source_hash/1)
      |> Storage.mirrored_image_urls(:thumbnail)

    for card <- cards,
        url = Enum.find_value(card.image_sources, &mirrored[Image.source_hash(&1)]),
        into: %{},
        do: {card.id, url}
  end
end
