defmodule TcgCheapWeb.Articles.Sweden.CardValue do
  @moduledoc """
  Sweden's "Vad är ditt Pokémonkort värt?": what a card is worth in the guide -
  Cardmarket's trend, the card's one price without delivery, with the cheapest
  in-stock shop offer under it - how today's shop prices spread, a few example
  cards, and how a reader finds a card's own price.

  The rows are `TcgCheapWeb.Article.Rows.card_value/1` - the guide's own
  `TcgCheap.Cards.Value.guide/1` read for the region's market - and the layout
  writes the numbers and names the basis: the market's own shops, or the item
  prices of the shops abroad that sell there. The bars count the shops' lowest
  in-stock prices, which the layout says; the card list filters by the trend.

  What identifies a card and what grading does to its price are third-party
  facts, read from the page listed in the sources, attributed in the sentences
  and dated separately from the day the prices were read.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "vad-ar-ditt-pokemon-kort-vart"

  @impl true
  def title(_data), do: "Vad är ditt Pokémonkort värt?"

  @impl true
  def description(_data) do
    "Så hittar du värdet på ett Pokémonkort: sök kortet på namn och nummer, läs " <>
      "Cardmarkets trend och butikernas billigaste erbjudanden."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region, examples: :rule)

    %{today: rows.today, rows: rows, facts_checked_on: @facts_checked_on}
  end

  @impl true
  def blocks(%{rows: rows} = data) do
    Layouts.card_value(rows, text()) ++
      identification() ++
      grading() ++
      closing(data)
  end

  defp identification do
    [
      {:h2, "Vilket kort du har"},
      {:p,
       "Nummer och setsymbol längst ner pekar ut kortet, enligt TCGkollen; samma Pokémon " <>
         "finns i många set med olika pris."},
      {:p, "Skicket avgör också: enligt TCGkollen drar vita kanter, repor och veck ner priset."}
    ]
  end

  defp grading do
    [
      {:h2, "Gradering"},
      {:p,
       "Enligt TCGkollen kan ett graderat kort vara värt flera gånger mer än samma kort " <>
         "ograderat."}
    ]
  end

  defp closing(data) do
    [
      {:h2, "Källor"},
      {:sources,
       [
         {"TCGkollen: Vad är mitt Pokémonkort värt?",
          "https://tcgkollen.se/guider/vad-ar-mitt-pokemonkort-vart"}
       ]},
      {:note, "Fakta är kontrollerade " <> Format.date(data.facts_checked_on) <> "."}
    ]
  end

  # The page's words: the layout writes the prices, the counts and the links
  # into them.
  defp text do
    %{
      lead:
        "Ett korts pris är Cardmarkets trend i kronor, utan frakt. På den här sidans " <>
          "exempel står det billigaste erbjudandet i lager under trenden, med butik och " <>
          "pris. En svensk butiks pris är utan frakt; erbjudandet från en butik utomlands " <>
          "är med frakt när en svensk butik också säljer kortet, annars står frakten på " <>
          "kortets sida. Saknar kortet erbjudanden finns bara trenden kvar.",
      lead_empty:
        "I dag finns inga kortpriser för Sverige att visa. Priserna läses om varje dag.",
      lead_cardmarket:
        "Ingen av butikerna vi följer säljer löskort, så kortets sida visar bara " <>
          "Cardmarkets trend i kronor.",
      cards_link: "Kortpriser",
      cards_trends: "Listan med kort och Cardmarket-trender finns i %{cards}.",
      cards_prices: "Listan med kort och priser finns i %{cards}.",
      cards_line: "Korten söker du i %{cards}; de dyraste ser du på %{priciest}.",
      priciest_link: "listan över de dyraste korten",
      market_unknown: "utan Cardmarket-trend",
      no_offer: "inget butikserbjudande",
      median: "Median",
      median_caption: "hälften av %{cards}",
      ninetieth: "Nio av tio",
      ninetieth_caption: "kostar högst så mycket",
      dearest_max: "Dyraste",
      max_caption: "ett kort",
      over_detail: "%{cards} över %{price}",
      count: "Kort i listan",
      count_caption: "engelska kort i lager i dag",
      where_shops: "hos svenska butiker",
      where_abroad: "hos butiker utomlands",
      prices_heading: "Vad korten kostar i dag",
      prices_basis:
        "Lägsta priset i lager för %{count} engelska kort %{where}; butikernas pris, " <>
          "inte en värdering av ditt kort.",
      band_from: "från %{price}",
      band_to: "upp till %{price}",
      examples_heading: "Exempel på kort",
      read_heading: "Så läser du priset på kortets sida",
      read_shops:
        "Högst upp står det lägsta erbjudandet i lager och en prisbedömning; en svensk " <>
          "butiks pris är utan frakt, och erbjudandet från en butik utomlands är med frakt " <>
          "till Sverige när en svensk butik också säljer kortet, annars utan. " <>
          "Prisbedömningen jämför med Cardmarket-priset: det är med frakt när en svensk " <>
          "butik också säljer kortet, och utan frakt när bara butiker utomlands har det. " <>
          "Kortets pris i listan är trenden, som alltid är utan frakt.",
      read_abroad:
        "Högst upp står det lägsta erbjudandet i lager från en butik utomlands och en " <>
          "prisbedömning; frakten till Sverige står vid kortets pris. Kortets pris i " <>
          "listan är Cardmarkets trend, som är utan frakt.",
      good_price:
        "Ett bra pris är minst 5 % lägre än Cardmarket-priset; när en svensk butik också " <>
          "säljer kortet är priset med frakt, och butikens pris ska dessutom vara minst " <>
          "5 % lägre än trenden utan frakt. Billiga kort, specialmönster, " <>
          "första upplagor och kort utan trend får ingen prisbedömning. Butikens pris är " <>
          "ett begärt pris, inte ett slutpris.",
      delivery_included: "med frakt till Sverige",
      delivery_separate: "frakt på kortets sida",
      scanner: "Kortet kan du också %{link}.",
      scanner_link: "skanna med kameran",
      where: "Kortets sida visar också %{link}.",
      where_link: "butikerna som har det"
    }
  end
end
