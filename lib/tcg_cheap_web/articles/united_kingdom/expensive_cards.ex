defmodule TcgCheapWeb.Articles.UnitedKingdom.ExpensiveCards do
  @moduledoc """
  The United Kingdom: "The most expensive Pokémon cards and boxes in the UK" -
  the most expensive single cards by Cardmarket's trend among English cards
  from sets released since November 2019, in stock or not, and then the most
  expensive sealed products a shop in the market has in stock today.

  The card list comes from `TcgCheap.Cards.Expensive.trend_ranking/3` in the
  market's currency, with the one singles shop's ask beside it where the shop
  has the card. The sealed list comes from `TcgCheap.Sealed.Priciest.list/2`.
  A UK shop's price is its item price: the delivery each shop charges is on
  the shops page and is never added here. The article keeps the trend and a
  shop's ask apart, because one is a reference and the other is a price.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Expensive, Graded, Guide, Priciest}
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Expansions, Market, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @shown 8
  @slabs 3

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "most-expensive-pokemon-cards"

  @impl true
  def title(_data), do: "The most expensive Pokémon cards and boxes in the UK"

  @impl true
  def description(%{cards: [top | _], sealed: [box | _]}) do
    "The most expensive card by the Cardmarket trend from 2019 on is " <>
      "#{Format.price(top.price)}. The most expensive box is " <>
      "#{Format.price(box.price)} at #{box.shop_name}, without delivery."
  end

  def description(%{cards: [top | _]}) do
    "The most expensive card by the Cardmarket trend from 2019 on is " <>
      "#{Format.price(top.price)}. The box list follows, with every shop's price."
  end

  def description(%{sealed: [top | _]}) do
    "The most expensive box in a UK shop today is #{Format.price(top.price)} at " <>
      "#{top.shop_name}, without delivery. The card list follows."
  end

  def description(_no_stock) do
    "The most expensive Pokémon cards by the Cardmarket trend and the most " <>
      "expensive sealed products in UK shops, with every shop's price."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    sealed = Sealed.Priciest.list(region.market, limit: @shown)
    shop_top = Priciest.market(region.market, limit: 1)
    graded = Graded.graded(region.market, limit: @slabs)
    trend = Expensive.trend_ranking(region.market, sealed.on, @shown)
    asks = domestic_asks(trend, region.market, sealed.on)

    names =
      (Enum.map(trend, & &1.set) ++ Enum.map(shop_top.cards, & &1.set))
      |> Enum.map(& &1.cardmarket_expansion_id)
      |> Enum.reject(&is_nil/1)
      |> Expansions.names()

    %{
      today: sealed.on,
      sealed: Enum.map(sealed.products, &sealed_row(region, &1)),
      cards: Enum.map(trend, &card_row(region, &1, names, asks)),
      shop_count: Guide.shop_count(region.market),
      shop_top: shop_row(region, List.first(shop_top.cards), names),
      shop_ask: asks != %{},
      graded: graded.graded,
      graded_path: graded_path(region, graded),
      products_path: Paths.products(sort: :desc),
      cards_path: Paths.cards_sorted(:desc),
      booster_path: Paths.page_path(region, {:article, :booster_prices})
    }
  end

  # The one singles shop's asking price for each card it has in stock today,
  # at the price the card page compares: its item price at home, without
  # delivery. Empty for a card the shop does not have.
  defp domestic_asks(rows, market, today) do
    rows
    |> Enum.map(& &1.card.id)
    |> Guide.current_offers()
    |> Enum.filter(&(&1.in_stock and is_nil(&1.grading) and &1.variant == :normal))
    |> Market.compared(market, today)
    |> Enum.filter(&Market.domestic?(&1.shop, market))
    |> Enum.group_by(& &1.card_id)
    |> Map.new(fn {card_id, offers} -> {card_id, Enum.min_by(offers, & &1.price, Decimal)} end)
  end

  defp sealed_row(region, row) do
    %{
      name: row.name,
      path: Paths.page_path(region, {:product, row.slug}),
      price: row.price,
      shop_name: row.shop_name,
      shops: row.shops,
      cardmarket: row.cardmarket_price
    }
  end

  defp card_row(region, row, names, asks) do
    set = expansion_name(row.set, names)
    ask = Map.get(asks, row.card.id)

    %{
      name: row.card.name,
      number: row.card.number,
      set: set,
      price: row.price,
      ask: ask && ask.price,
      ask_shop: ask && Shops.name(ask.shop),
      path: card_path(region, row, set)
    }
  end

  defp shop_row(_region, nil, _names), do: nil

  defp shop_row(region, row, names) do
    set = expansion_name(row.set, names)

    %{
      name: row.card.name,
      number: row.card.number,
      set: set,
      price: row.price,
      shop_name: row.shop_name,
      path: card_path(region, row, set)
    }
  end

  defp expansion_name(set, names) do
    case set.cardmarket_expansion_id do
      nil -> set.name
      id -> Map.get(names, id, set.name)
    end
  end

  # A card page needs its expansion id; without one the card is named, not linked.
  defp card_path(_region, %{set: %{cardmarket_expansion_id: nil}}, _set_name), do: nil

  defp card_path(region, row, set_name) do
    Paths.localize(region, Guide.path(row.card, set_name, row.set.cardmarket_expansion_id))
  end

  # The graded page answers 404 while no shop has a graded offer, so the link
  # exists only when a slab does.
  defp graded_path(_region, %{graded: 0}), do: nil
  defp graded_path(region, _graded), do: Paths.page_path(region, :graded_cards)

  @impl true
  def blocks(%{sealed: [], cards: []} = data) do
    [
      {:lead,
       "Today no shop we check in the UK has a card or a sealed product in stock. " <>
         "The list returns with the next read."},
      links_section(data)
    ]
    |> List.flatten()
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      cards_section(data),
      sealed_section(data),
      {:h2, "What the figures are"},
      {:p, basis_text()},
      graded_note(data),
      links_section(data)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{cards: [], sealed: sealed}) do
    "Without today's exchange rate, Cardmarket's trend is not in pounds, so the " <>
      "card table waits for the next read." <> sealed_lead(sealed)
  end

  defp lead(%{cards: cards, sealed: sealed}) do
    "The most expensive single card by the Cardmarket trend among English cards " <>
      "from sets released since 15 November 2019, in stock or not, is " <>
      card_lead(cards) <> sealed_lead(sealed)
  end

  defp card_lead([top | _]) do
    "#{top.name} (#{top.number}, #{top.set}): #{Format.price(top.price)}."
  end

  defp sealed_lead([box | _]) do
    " The most expensive sealed product is the #{box.name}: #{Format.price(box.price)} " <>
      "at #{box.shop_name}, without delivery." <> shop_scope(box.shops)
  end

  defp sealed_lead([]), do: " No sealed product is in stock today."

  defp shop_scope(1), do: " One shop has it in stock."
  defp shop_scope(_count), do: ""

  defp cards_section(%{cards: []}), do: []

  defp cards_section(data) do
    [
      {:h2, "The most expensive single cards"},
      {:p, cards_intro()},
      {:table, cards_header(data), Enum.map(data.cards, &card_cells(&1, data))},
      {:note, cards_note(data)}
    ]
  end

  defp cards_intro do
    "This table ranks English cards from sets released since 15 November 2019 by " <>
      "Cardmarket's trend in pounds, without delivery, whether a shop has them in " <>
      "stock or not. A card that shares its Cardmarket product with another is " <>
      "left out rather than ranked at a price that may not be its. It is a " <>
      "reference for the card, not a price a UK shop asks."
  end

  defp cards_header(%{shop_ask: true} = data),
    do: ["Card", "Cardmarket trend", ask_header(data.cards)]

  defp cards_header(_no_ask), do: ["Card", "Cardmarket trend"]

  # The ask is the lowest a UK shop has for the card. Name that shop when one
  # shop supplies every ask in the table; otherwise the column covers them all.
  defp ask_header(cards) do
    case cards |> Enum.map(& &1.ask_shop) |> Enum.reject(&is_nil/1) |> Enum.uniq() do
      [shop] -> "#{shop} ask"
      _several -> "UK shop ask"
    end
  end

  defp card_cells(row, %{shop_ask: true}) do
    [card_with_set(row), Format.price(row.price), ask_cell(row.ask)]
  end

  defp card_cells(row, _no_ask) do
    [card_with_set(row), Format.price(row.price)]
  end

  # The set stands in the card's own cell: at a phone width a separate Set
  # column pushed the trend off the screen.
  defp card_with_set(%{set: nil} = row), do: card_label(row)

  defp card_with_set(%{set: set} = row), do: card_label(row) <> ", " <> set

  defp ask_cell(%Decimal{} = price), do: Format.price(price)
  defp ask_cell(_no_ask), do: "–"

  defp card_label(%{path: nil, name: name, number: number}), do: "#{name} (#{number})"

  defp card_label(%{path: path, name: name, number: number}),
    do: ArticleText.link("#{name} (#{number})", path)

  defp cards_note(%{shop_ask: true}) do
    "The last column is the lowest ask a UK shop has for the card, without " <>
      "delivery. Where no shop has it, the cell stays empty rather than filled " <>
      "with the trend."
  end

  defp cards_note(%{shop_count: 0}) do
    "No singles shop we read has any of these cards in stock, so every figure here " <>
      "is Cardmarket's trend alone."
  end

  defp cards_note(%{shop_count: 1} = data) do
    "The one singles shop we read in the UK has none of these cards in stock today" <>
      shop_top_sentence(data.shop_top) <> "."
  end

  defp cards_note(data) do
    "The #{Format.number(data.shop_count)} singles shops we read have none of these " <>
      "cards in stock today" <> shop_top_sentence(data.shop_top) <> "."
  end

  defp shop_top_sentence(nil), do: ""

  defp shop_top_sentence(%{name: name, number: number, price: price, shop_name: shop}) do
    ". Its most expensive single-card ask is #{name} (#{number}), at #{shop}, for " <>
      "#{Format.price(price)}: a shop's price, not a card's trend"
  end

  defp sealed_section(%{sealed: []}), do: []

  defp sealed_section(data) do
    with_cardmarket = Enum.any?(data.sealed, & &1.cardmarket)

    [
      {:h2, "The most expensive sealed products"},
      {:p, sealed_intro(with_cardmarket)},
      {:table, sealed_header(with_cardmarket),
       Enum.map(data.sealed, &sealed_cells(&1, with_cardmarket))}
    ]
  end

  defp sealed_intro(with_cardmarket) do
    "Each product's cell names the shop with the cheapest ask and its price: at a " <>
      "UK shop the item price, so without delivery; from a shop abroad with delivery " <>
      "to the UK. The number in brackets is how many shops have it in stock." <>
      if(with_cardmarket,
        do:
          " The last column is Cardmarket's price for the product, in pounds at " <>
            "today's rate: a reference, not a shop's price.",
        else: ""
      )
  end

  defp sealed_header(true), do: ["Product, shop and price", "Cardmarket trend"]
  defp sealed_header(false), do: ["Product, shop and price"]

  defp sealed_cells(row, with_cardmarket) do
    cell = label(row.name, row.path) <> ", " <> sealed_price(row)

    if with_cardmarket, do: [cell, cardmarket_cell(row.cardmarket)], else: [cell]
  end

  defp sealed_price(%{price: price, shop_name: shop, shops: shops}),
    do: Format.price(price) <> " at " <> shop <> " (" <> Format.shops(shops) <> ")"

  defp cardmarket_cell(%Decimal{} = price), do: Format.price(price)
  defp cardmarket_cell(_no_trend), do: "–"

  defp basis_text do
    "The card figures are Cardmarket's trend, the reference the card pages compare " <>
      "against. The sealed figures are what a shop asks. The guide does not track " <>
      "what cards or boxes sold for, so a completed sale is not quoted here."
  end

  defp graded_note(%{graded: 0}), do: nil

  defp graded_note(%{graded: graded} = data) do
    {:p,
     "The shops also have #{Format.number(graded)} graded offers in stock. A graded " <>
       "card is not part of either list; " <>
       case data.graded_path do
         nil -> "the card pages show one beside the raw offers."
         path -> ArticleText.link("the graded list", path) <> " names the grader on each."
       end}
  end

  defp links_section(data) do
    [
      {:h2, "Where the list comes from"},
      products_line(data),
      cards_line(data),
      booster_line(data)
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp products_line(%{products_path: path}) when is_binary(path) do
    {:p,
     "The " <>
       ArticleText.link("products list", path) <>
       " orders every product most expensive first, with every shop's offer on the " <>
       "product's own page."}
  end

  defp products_line(_no_path), do: nil

  defp cards_line(%{cards_path: path}) when is_binary(path) do
    {:p,
     "The " <>
       ArticleText.link("card list", path) <>
       " opens with the cards a UK shop has in stock, most expensive first by the " <>
       "same trend; the out-of-stock cards sit in a separate list below, and each " <>
       "card's page has the shops' offers and the guide's verdict."}
  end

  defp cards_line(_no_path), do: nil

  defp booster_line(%{booster_path: path}) when is_binary(path) do
    {:p,
     "What a single booster costs per set is in " <>
       ArticleText.link("how much a Pokémon booster costs", path) <> "."}
  end

  defp booster_line(_no_path), do: nil

  defp label(text, path) when is_binary(path), do: ArticleText.link(text, path)
  defp label(text, _no_path), do: text
end
