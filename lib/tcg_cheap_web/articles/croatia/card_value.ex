defmodule TcgCheapWeb.Articles.Croatia.CardValue do
  @moduledoc """
  Croatia's "Kako provjeriti vrijednost Pokémon karte?": what a card's page
  prints - the Cardmarket trend, the card's price, the cheapest shop offer
  under it and the price verdict - and what the cards in the guide's shops
  cost today.

  Every figure comes from the guide's market-aware read,
  `TcgCheap.Cards.Value.guide/1`, for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.card_value/1` builds; the layout writes them. The
  read's basis says whose shops the prices are: the market's own singles shops,
  or, when it has none, the shops abroad that sell there, at their item price.
  The page words both cases. Every example tile heads with the shop offer
  its card page shows - the spread's own cheap, middle and dearest cards -
  and names the shop and that offer's delivery basis under it.

  Only when the spread names no dearest card does the trend ranking's
  dearest card with a shop offer stand in as the third example.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.ArticleText

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "kako-provjeriti-vrijednost-pokemon-karte"

  @impl true
  def title(_data), do: "Kako provjeriti vrijednost Pokémon karte?"

  @impl true
  def description(_data) do
    "Kako provjeriti vrijednost Pokémon karte: pronađi je po imenu i broju na popisu " <>
      "karata, pogledaj trend Cardmarketa, najnižu ponudu trgovine i ocjenu cijene."
  end

  # The spread's own day; the page reads today's prices, so it changes daily.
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
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text(rows))

  # The page's words: the layout writes the prices, the counts and the links
  # into them.
  defp text(rows) do
    %{
      lead: lead(rows.basis),
      lead_empty: "Danas nijedna karta u podacima nema cijenu.",
      lead_cardmarket:
        "Nijedna trgovina u našim podacima ne prodaje pojedinačne karte, pa stranica " <>
          "karte pokazuje samo trend Cardmarketa. Isti trend ima i popis karata.",
      market_unknown: "bez trenda Cardmarketa",
      no_offer: "nema ponude trgovine",
      cards_link: "na popisu karata",
      cards_trends: "Karte s trendovima vidiš %{cards}.",
      cards_prices: "Karte s cijenama vidiš %{cards}.",
      cards_line: "Karte tražiš %{cards}, a najskuplje po trendu na %{priciest}.",
      priciest_link: "popisu najskupljih karata",
      median: "Medijan",
      median_caption: "polovica od %{cards}",
      ninetieth: "Devet od deset",
      ninetieth_caption: "stoji toliko ili manje",
      dearest_max: "Najskuplja",
      max_caption: "jedna karta",
      over_detail: "%{cards} iznad %{price}",
      count: "Karata na stanju",
      count_caption: count_caption(rows.spread),
      where_shops: "u hrvatskim trgovinama",
      where_abroad: "u trgovinama iz inozemstva",
      prices_heading: "Koliko karte danas stoje",
      prices_basis: prices_basis(rows.spread),
      examples_heading: "Primjeri karata",
      band_from: "od %{price}",
      band_to: "do %{price}",
      read_heading: "Kako čitati cijenu na stranici karte",
      read_shops:
        "Uz ponudu je i ocjena cijene: cijena hrvatske trgovine je bez dostave, a " <>
          "ponuda iz inozemstva s dostavom kad kartu prodaje i hrvatska trgovina, inače " <>
          "bez dostave. Cardmarketova cijena uz ponudu je s dostavom kad kartu prodaje " <>
          "i hrvatska trgovina, inače bez dostave.",
      read_abroad:
        "Uz ponudu je i ocjena cijene: kartu u našim podacima prodaju samo trgovine " <>
          "iz inozemstva, pa su cijena ponude i Cardmarketova cijena uz nju bez dostave; " <>
          "dostava se plaća uz cijenu.",
      delivery_included: "s dostavom u Hrvatsku",
      delivery_separate: "dostava na stranici karte",
      basis_domestic: "bez dostave",
      good_price: good_price(rows.basis),
      scanner: "Kartu možeš prepoznati i %{link}.",
      scanner_link: "skenerom kamere",
      where: "Gdje kupiti karte, s dostavom i pojedinačnim kartama, sažima %{link}.",
      where_link: "tekst o kupnji"
    }
  end

  # A market with a singles shop of its own can still meet a card only the shops
  # abroad sell: its offer then carries no delivery, and the Cardmarket
  # reference follows the card's own offers. A market without one reads prices
  # from abroad only, so the offer and the reference are both bare.
  defp lead(:shops) do
    "Vrijednost karte vidiš na njezinoj stranici: gore je najniža ponuda obične verzije, ako je na stanju, s " <>
      "ocjenom cijene, a trend Cardmarketa stoji uz nju kao referenca. Na popisu karata " <>
      "cijena je trend. Ako karte nema nijedna trgovina, ostaje samo trend."
  end

  defp lead(_abroad) do
    "Vrijednost karte vidiš na njezinoj stranici: gore je najniža ponuda obične verzije, ako je na stanju, s " <>
      "ocjenom cijene, a trend Cardmarketa stoji uz nju kao referenca. Pojedinačne " <>
      "karte u našim podacima prodaju samo trgovine iz inozemstva. Ako karte nema " <>
      "nijedna trgovina, ostaje samo trend."
  end

  # The verdict's good limit is 95% of the bare trend, whatever the page shows
  # with delivery beside the offer.
  defp good_price(:shops) do
    "Dobra cijena je najmanje 5 % niža od trenda Cardmarketa bez dostave, i kad " <>
      "stranica karte uz ponudu pokazuje cijenu s dostavom. Posebni " <>
      "uzorci, prva izdanja, karte starije od ere Sword & Shield i karte bez trenda ne dobivaju ocjenu cijene."
  end

  defp good_price(_abroad) do
    "Dobra cijena je najmanje 5 % niža od trenda Cardmarketa, koji je bez dostave, " <>
      "kao i cijena ponude. Posebni uzorci, prva izdanja, karte starije od ere Sword & Shield i karte bez " <>
      "trenda ne dobivaju ocjenu cijene."
  end

  # The count's noun agrees with the number; a single card has no numeral.
  defp prices_basis(%{count: 1}) do
    "Cijena na stanju za jednu englesku kartu %{where}; cijena trgovine bez dostave, " <>
      "ne procjena tvoje karte."
  end

  defp prices_basis(%{count: count}) do
    cards = ArticleText.plural(count, ["englesku kartu", "engleske karte", "engleskih karata"])

    "Cijene na stanju za %{count} #{cards} %{where}; cijena trgovine bez " <>
      "dostave, ne procjena tvoje karte."
  end

  # The caption stands under the count, so its form agrees with the number.
  defp count_caption(nil), do: nil

  defp count_caption(%{count: count}),
    do: ArticleText.plural(count, ["engleska karta", "engleske karte", "engleskih karata"])
end
