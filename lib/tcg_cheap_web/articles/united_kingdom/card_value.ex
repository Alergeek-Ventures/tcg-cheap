defmodule TcgCheapWeb.Articles.UnitedKingdom.CardValue do
  @moduledoc """
  The United Kingdom: "How much is my Pokémon card worth?": what a card's page
  shows - the cheapest offer in stock and the price verdict against the
  Cardmarket price - and what single cards in the shops we check cost today.

  Every figure comes from the guide's market-aware read,
  `TcgCheap.Cards.Value.guide/1`, for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.card_value/1` builds; the layout writes them. The
  read's basis says whose shops the prices are: the UK's own single-card
  shops, or, when there is none, the shops abroad that sell here at their item
  price. The page words both cases, and says that the Cardmarket price is
  without UK import charges, as the guide's other UK pages do.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "how-much-is-my-pokemon-card-worth"

  @impl true
  def title(_data), do: "How much is my Pokémon card worth?"

  @impl true
  def description(_data) do
    "Find your Pokémon card by name or number: what it costs in UK shops " <>
      "today and what it sells for on Cardmarket."
  end

  # The spread's own day; the page reads today's prices, so it changes daily.
  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = region |> Rows.card_value(examples: :rule) |> with_examples(region)

    %{today: rows.today, rows: rows}
  end

  # The value read names an example only for a card a shop offers; a market
  # where none fits still shows the dearest cards its ranking knows, so the
  # page carries pictures of the cards it is about.
  @example_cards 3

  defp with_examples(%{cards: []} = rows, region) do
    cards =
      region
      |> Rows.expensive_cards()
      |> Map.fetch!(:cards)
      |> Enum.take(@example_cards)

    %{rows | cards: cards}
  end

  defp with_examples(rows, _region), do: rows

  @impl true
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text())

  # The page's words: the layout writes the prices, the counts and the links
  # into them. The Cardmarket reference adds the cheaper of two deliveries,
  # Royal Mail in the UK or from Germany, as the guide's card pages do, and
  # the Cardmarket price is without UK import charges.
  defp text do
    %{
      lead:
        "Find your card by name or number. Its page shows what shops ask for " <>
          "it today and whether that price is good. When no shop has the card, " <>
          "you see its Cardmarket price in pounds, if there is one.",
      lead_empty: "We have no shop prices of English cards to compare today.",
      lead_cardmarket:
        "No shop we check sells single cards to the UK, so a card's page shows " <>
          "only its Cardmarket trend, if it has one, in pounds and without " <>
          "delivery or UK import charges.",
      cards_link: "on the card list page",
      cards_trends: "Every card's Cardmarket trend is %{cards}.",
      cards_prices: "You can look up a card's price %{cards}.",
      median: "Median",
      median_caption: "half of %{cards} cost this or less",
      ninetieth: "Nine in ten",
      ninetieth_caption: "cost this or less",
      dearest_max: "Dearest",
      max_caption: "one card",
      over_detail: "%{cards} over %{price}",
      count: "Cards in stock",
      count_caption: "English cards",
      where_shops: "in UK shops",
      where_abroad: "offered by shops abroad",
      prices_heading: "What cards cost in the UK",
      prices_basis:
        "The lowest in-stock prices of %{count} English cards %{where}; a " <>
          "shop's price, not an estimate of what your card is worth.",
      market_unknown: "without a Cardmarket trend",
      no_offer: "no shop offer",
      delivery_included: "with delivery to the UK",
      delivery_separate: "+ delivery",
      basis_domestic: "without delivery",
      band_from: "from %{price}",
      band_to: "to %{price}",
      examples_heading: "Example cards",
      read_heading: "How to read the price on the card page",
      read_shops:
        "At the top is the cheapest ordinary copy in stock and whether its " <>
          "price is good; a cheaper special print is named beside it. UK " <>
          "shops' prices are without delivery, and a shop abroad's price says " <>
          "whether delivery is in it. We compare the price with Cardmarket: " <>
          "with delivery when a UK shop sells the card, without it when only " <>
          "shops abroad do, and never with UK import charges.",
      read_abroad:
        "At the top is the cheapest copy a shop abroad has in stock and " <>
          "whether its price is good; delivery to the UK is shown beside it. " <>
          "We compare the price with Cardmarket, without delivery or UK import " <>
          "charges.",
      good_price:
        "A good price is at least 5% below the Cardmarket price, without " <>
          "delivery and, when we count it, with delivery too. We do not rate " <>
          "special prints, first editions, cards from before Sword & Shield " <>
          "(November 2019) or cards with no Cardmarket price. The trend " <>
          "comes from sales on Cardmarket. A shop buying your card will usually " <>
          "pay less.",
      scanner: "You can also point your camera at the card: the %{link} recognises it.",
      scanner_link: "scanner",
      where:
        "The %{link} lists the shops that sell single cards and what they " <>
          "charge for delivery.",
      where_link: "buying guide",
      cards_line:
        "You can browse all cards %{cards}; the dearest by Cardmarket trend are on %{priciest}.",
      priciest_link: "the most expensive cards page"
    }
  end
end
