defmodule TcgCheapWeb.Articles.Czechia.CardValue do
  @moduledoc """
  Czechia's "Jak zjistit cenu Pokémon karty?": how a reader finds a card in the
  guide and what its page prints — the shop's offer, the price verdict and the
  Cardmarket reference with delivery — and what the Czech shops' English stock
  costs today.

  Every figure comes from the guide's market-aware read,
  `TcgCheap.Cards.Value.guide/1`, for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.card_value/1` builds; the layout writes them. The
  price bands count the lowest in-stock shop price of each card, and each
  example tile heads with the card's Cardmarket trend and prints the cheapest
  shop offer under it, in the shared layout's order.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "jak-zjistit-cenu-pokemon-karty"

  @impl true
  def title(_data), do: "Jak zjistit cenu Pokémon karty?"

  @impl true
  def description(_data) do
    "Jak zjistit cenu Pokémon karty: najdi ji podle jména nebo čísla, přečti " <>
      "nabídku obchodu, hodnocení ceny a cenu Cardmarketu na její stránce."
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
    cards = region |> Rows.expensive_cards() |> Map.fetch!(:cards) |> Enum.take(@example_cards)

    %{rows | cards: cards}
  end

  defp with_examples(rows, _region), do: rows

  @impl true
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text())

  # The page's words: the layout writes the prices, the counts and the links
  # into them.
  defp text do
    %{
      lead:
        "Cenu karty určuje trend Cardmarketu v korunách, bez dopravy. Na stránce karty " <>
          "je nahoře nejnižší nabídka běžné verze, pokud je skladem, s hodnocením, které ji s cenou z " <>
          "Cardmarketu porovnává; v seznamu karet je cena trend, vždy bez dopravy. " <>
          "Když kartu nikdo nemá skladem, zůstane jen cena z Cardmarketu.",
      lead_empty: "V našich datech dnes nemá cenu žádná anglická karta.",
      lead_cardmarket:
        "Kusové karty neprodává žádný obchod, který pro Česko čteme, takže stránka " <>
          "karty ukáže jen trend Cardmarketu v korunách. Stejný trend má i seznam karet.",
      cards_link: "na stránce karet",
      cards_trends: "Seznam karet s trendy %{cards}.",
      cards_prices: "Seznam karet s cenami %{cards}.",
      median: "Medián",
      median_caption: "polovina z %{cards}",
      ninetieth: "Devět z deseti",
      ninetieth_caption: "stojí tolik nebo méně",
      dearest_max: "Nejdražší",
      max_caption: "jedna karta",
      over_detail: "%{cards} nad %{price}",
      count: "Karet skladem",
      count_caption: "anglických karet",
      where_shops: "v českých obchodech",
      where_abroad: "nabízených zahraničními obchody",
      prices_heading: "Kolik karty v Česku stojí",
      prices_basis:
        "Nejnižší ceny skladem u %{count} anglických karet %{where}; cena obchodu, " <>
          "ne odhad hodnoty tvojí karty.",
      market_unknown: "bez trendu Cardmarket",
      no_offer: "žádná nabídka obchodu",
      delivery_included: "s dopravou",
      delivery_separate: "+ doprava",
      basis_domestic: "bez dopravy",
      band_from: "od %{price}",
      band_to: "do %{price}",
      examples_heading: "Příklady karet",
      read_heading: "Jak cenu na stránce číst",
      read_shops:
        "Nahoře je nejnižší nabídka skladem a hodnocení ceny; cena obchodu je bez " <>
          "dopravy u českého obchodu, u nabídky ze zahraničí s dopravou do Česka, " <>
          "když kartu prodává i český obchod, jinak bez dopravy. Cena z Cardmarketu " <>
          "je s dopravou, když kartu prodává i český obchod; když ji nabízejí jen " <>
          "zahraniční obchody, je bez dopravy. V seznamu karet je cena trend, vždy bez " <>
          "dopravy.",
      read_abroad:
        "Nahoře je nejnižší nabídka zahraničního obchodu skladem a hodnocení ceny; " <>
          "dopravu do Česka vidíš vedle ceny karty. Cena z Cardmarketu je bez dopravy, " <>
          "když kartu nabízejí jen zahraniční obchody; když ji prodává i český obchod, " <>
          "je s dopravou.",
      good_price:
        "Dobrá cena je aspoň o 5 % nižší než cena Cardmarketu; u karty, kterou prodává " <>
          "i český obchod, navíc aspoň o 5 % nižší než její cena bez dopravy. U " <>
          "speciálních vzorů, prvních edicí, karet starších než éra Sword & Shield a bez ceny Cardmarketu se cena " <>
          "nehodnotí.",
      scanner: "Kartu pozná i %{link}.",
      scanner_link: "skener kamerou",
      where: "Kde karty koupit, včetně dopravy a kusových karet, shrnuje %{link}.",
      where_link: "článek o nákupech"
    }
  end
end
