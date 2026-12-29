defmodule TcgCheapWeb.Articles.Hungary.CardValue do
  @moduledoc """
  Hungary's "Mennyit ér a Pokémon kártyád?": the spread of what the guide's
  card prices say today, and how to read the price on a card's page.

  Every figure comes from the guide's market-aware read,
  `TcgCheap.Cards.Value.guide/1`, for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.card_value/1` builds; the layout writes them. A
  card's price on its page is Cardmarket's trend in forint, without delivery;
  the spread's bars, and the example tiles above them, are the shops' lowest
  offers, and the page says so.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "mennyit-er-a-pokemon-kartyad"

  @impl true
  def title(_data), do: "Mennyit ér a Pokémon kártyád?"

  @impl true
  def description(nil) do
    "A kártya ára a Cardmarket trendje; a kártya oldalán a sima változat " <>
      "legolcsóbb ajánlata áll, ha van raktáron. Példák és bolti árak."
  end

  def description(%{rows: %{spread: spread, basis: basis}}) when is_map(spread) do
    "A kártya ára a Cardmarket trendje; a bolti ajánlatok mediánja " <>
      Format.price(spread.median) <>
      " (" <> short_basis(basis) <> "), a legdrágább lapé " <> Format.price(spread.max) <> "."
  end

  def description(_no_spread) do
    "A kártya ára a Cardmarket trendje; a kártya oldalán a sima változat " <>
      "legolcsóbb ajánlata áll, ha van raktáron. Példák és bolti árak."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's cards, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region, examples: :rule)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text())

  defp short_basis(:shops), do: "magyar boltok, szállítás nélkül"
  defp short_basis(_abroad), do: "külföldi boltok, szállítás nélkül"

  # The page's words: the layout writes the prices, the counts and the links
  # into them.
  defp text do
    %{
      lead:
        "A kártya árát a Cardmarket forintban megadott trendje adja, szállítás nélkül; " <>
          "a boltok ennél többet is kérhetnek egy példányért. Ha egyik boltban sincs " <>
          "raktáron, csak a trend marad.",
      lead_empty: "A mai adatokban egyetlen kártyának sincs bolti ára.",
      lead_cardmarket:
        "A magyar boltok nem árulnak single kártyát, ezért a kártya oldala csak " <>
          "a Cardmarket forintban megadott trendjét mutatja; ugyanez a trend szerepel " <>
          "a kártyák listáján is.",
      cards_link: "kártyák listáján",
      cards_trends: "Trendekkel együtt a %{cards} is megnézheted.",
      cards_prices: "Árakkal együtt a %{cards} is megnézheted.",
      median: "Medián",
      median_caption: "%{cards} fele legfeljebb ennyi",
      ninetieth: "Tízből kilenc",
      ninetieth_caption: "ennyi vagy ennél olcsóbb",
      dearest_max: "Legdrágább",
      max_caption: "egy kártya",
      over_detail: "%{cards} drágább, mint %{price}",
      count: "Raktáron lévő kártya",
      count_caption: "angol kártya",
      where_shops: "magyar boltokban",
      where_abroad: "külföldi boltokban",
      prices_heading: "Mennyibe kerülnek a kártyák",
      prices_basis:
        "A legalacsonyabb raktáron lévő ajánlatok %{count} angol kártyára, " <>
          "%{where}. Ez a boltok mai ajánlata, nem a kártyád értékbecslése.",
      market_unknown: "Cardmarket-trend nélkül",
      no_offer: "nincs bolti ajánlat",
      delivery_included: "szállítással Magyarországra",
      delivery_separate: "szállítás a kártya oldalán",
      basis_domestic: "szállítás nélkül",
      band_from: "%{price}-tól",
      band_to: "%{price}-ig",
      examples_heading: "Példakártyák",
      read_heading: "Hogyan olvasd az árat a kártya oldalán",
      read_shops:
        "Felül a sima változat legolcsóbb ajánlata, ha van raktáron, és az ár értékelése; a bolt ára " <>
          "magyar boltnál szállítás nélkül, külföldi ajánlatnál a szállítással " <>
          "együtt, ha a kártyát magyar bolt is árulja, különben szállítás nélkül. " <>
          "A Cardmarket ára szállítással, ha a kártyát magyar bolt is árulja; ha csak " <>
          "külföldi boltok, szállítás nélkül. A kártyák listáján az ár a trend, mindig " <>
          "szállítás nélkül.",
      read_abroad:
        "Felül a sima változat legolcsóbb ajánlata a külföldi boltból, ha van raktáron, és az ár " <>
          "értékelése; a szállítást az ajánlatnál látod. A Cardmarket ára szállítás " <>
          "nélkül, ha a kártyát csak külföldi boltok árulják; ha magyar bolt is, " <>
          "szállítással.",
      good_price:
        "A jó ár legalább 5%-kal a Cardmarket ára alatt van, magyar ajánlatnál a " <>
          "szállítás nélküli trend alatt is. Különleges mintáknál, " <>
          "első kiadásoknál, a Sword & Shield-korszak előtti kártyáknál és Cardmarket-ár nélkül nincs ár értékelve.",
      scanner: "A kártyát a %{link} is felismeri.",
      scanner_link: "kártyaszkenner",
      where:
        "%{link} megmutatja, hol vedd meg a kártyákat, szállítással és single " <>
          "kártyákkal együtt.",
      where_link: "a vásárlási útmutatónk"
    }
  end
end
