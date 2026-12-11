defmodule TcgCheapWeb.Articles.Sweden.CardValue do
  @moduledoc """
  Sweden's "Vad är ditt Pokémonkort värt?": how the prices in stock today
  spread, whose prices those are, and what decides the price of one card.

  The spread is \`TcgCheap.Cards.Value.guide/1\` for the region's market, the
  same read as the guide's card list: every English card in stock once, at its
  cheapest ungraded offer. The text names the basis: \`:shops\` is the market's
  own shops, \`:abroad\` the item prices of the shops abroad that sell there.

  What decides a card's price and what grading does to it are third-party
  facts read from the pages linked at the bottom, attributed in the sentences
  and dated, separate from the day the prices were read.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Value}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "vad-ar-ditt-pokemon-kort-vart"

  @impl true
  def title(_data), do: "Vad är ditt Pokémonkort värt?"

  @impl true
  def description(%{spread: %{median: median}, basis: :shops}) do
    "De flesta Pokémonkort kostar några kronor: hälften av korten i lager hos svenska " <>
      "butiker kostar #{Format.price(median)} eller mindre i dag. Så läser du priset."
  end

  def description(%{spread: %{median: median}}) do
    "De flesta Pokémonkort kostar några kronor: hälften av korten i lager hos butiker " <>
      "utomlands kostar #{Format.price(median)} eller mindre i dag. Så läser du priset."
  end

  def description(_no_prices) do
    "Så läser du värdet på ett Pokémonkort, och vad som avgör priset."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    guide = Value.guide(region.market)

    %{
      today: (guide.spread && guide.spread.on) || Date.utc_today(),
      basis: guide.basis,
      spread: guide.spread,
      graded: Graded.graded(region.market, limit: 1),
      expensive_path: Paths.page_path(region, :expensive_cards),
      cards_path: Paths.page_path(region, :cards),
      scanner_path: Paths.page_path(region, :scanner),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(%{spread: nil} = data) do
    [
      {:lead,
       "I dag kan guiden inte räkna ut några kortpriser för Sverige. Priserna läses om " <>
         "varje dag."},
      identification(),
      lookup(data),
      asking_price(),
      grading(data),
      expensive_link(data.expensive_path),
      closing(data)
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  def blocks(data) do
    [
      {:lead, lead(data.spread, data.basis)},
      {:p, distribution(data.spread, data.basis)},
      identification(),
      lookup(data),
      asking_price(),
      grading(data),
      expensive_link(data.expensive_path),
      closing(data)
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  # Whose stock the spread covers; :abroad prices are item prices without the
  # delivery of the shops that sell there.
  defp lead(spread, :shops) do
    "De flesta Pokémonkort kostar några kronor. Hälften av de " <>
      "#{Format.number(spread.count)} engelska kort som finns i lager hos svenska " <>
      "butiker i dag kostar #{Format.price(spread.median)} eller mindre, och bara " <>
      "#{Format.number(spread.over_count)} kostar över #{Format.price(Decimal.new(spread.over))}."
  end

  defp lead(spread, _abroad) do
    "De flesta Pokémonkort kostar några kronor. Hälften av de " <>
      "#{Format.number(spread.count)} engelska kort som finns i lager hos butiker " <>
      "utomlands i dag kostar #{Format.price(spread.median)} eller mindre, och bara " <>
      "#{Format.number(spread.over_count)} kostar över #{Format.price(Decimal.new(spread.over))}. " <>
      "Priserna är butikernas priser utan frakt."
  end

  defp distribution(spread, :shops) do
    "Nio av tio kort hos svenska butiker kostar högst " <>
      "#{Format.price(spread.ninetieth)}, och det dyraste kostar " <>
      "#{Format.price(spread.max)}. Det som avgör är vilket kort du har och i vilket skick " <>
      "det är."
  end

  defp distribution(spread, _abroad) do
    "Nio av tio kort hos butikerna utomlands kostar högst " <>
      "#{Format.price(spread.ninetieth)}, och det dyraste kostar " <>
      "#{Format.price(spread.max)}. Det som avgör är vilket kort du har och i vilket skick " <>
      "det är."
  end

  defp identification do
    [
      {:h2, "Vilket kort du har"},
      {:p,
       "Enligt TCGkollen står nummer och setsymbol längst ner på kortet, och tillsammans " <>
         "med namnet pekar de ut exakt vilket kort du har. Samma Pokémon finns i många set, " <>
         "och priset kan skilja hundra gånger mellan två Pikachu. Guiden visar priset på " <>
         "ograderade kort."},
      {:p,
       "Skicket avgör också: enligt TCGkollen drar vita kanter, repor och veck ner priset, " <>
         "och ett felfritt exemplar kan vara värt mer."}
    ]
  end

  # This site answers the question card by card, so the page hands the reader
  # to the list and the scanner instead of stopping at the spread.
  defp lookup(data) do
    [
      {:h2, "Sök upp ditt kort"},
      {:p,
       "Sök kortet på namn eller nummer i " <>
         ArticleText.link("Kortpriser", data.cards_path) <>
         ". Varje kortsida visar en prisbedömning, Cardmarkets trend och det billigaste " <>
         "erbjudandet i butikerna. Har du kortet framför dig går det också att " <>
         ArticleText.link("skanna det med kameran", data.scanner_path) <> "."}
    ]
  end

  defp asking_price do
    [
      {:h2, "Begärt pris är inte betalt pris"},
      {:p,
       "Priserna på den här sidan är vad butikerna begär i dag, inte vad kort har sålts " <>
         "för. Ett kort kan därför gå för mindre än det billigaste erbjudandet."}
    ]
  end

  # One sourced line on grading, then what our data can and cannot show: the
  # price list of a single grading company reads as a recommendation of it.
  defp grading(data) do
    [
      {:h2, "Gradering"},
      {:p,
       "Enligt TCGkollen kan ett graderat kort vara värt flera gånger mer än samma kort " <>
         "ograderat, medan låga betyg ibland är värda mindre. Enligt TopCards betyder samma " <>
         "siffra på två etiketter inte automatiskt samma marknadsvärde."},
      {:p, break_even(data.graded)}
    ]
  end

  defp break_even(%{comparison: nil, graded: 0}) do
    "Guiden hittar inte ett enda graderat kort i lager i dag, så den kan inte jämföra ett " <>
      "graderat kort med ett ograderat."
  end

  defp break_even(%{comparison: nil, graded: graded}) do
    "Guiden hittar #{Format.number(graded)} graderade kort i lager i dag, men inget av dem " <>
      "finns också ograderat, så den kan inte jämföra dem."
  end

  defp break_even(%{comparison: gap}) do
    "Ett kort finns både graderat och ograderat i lager: #{gap.card.name}. Det billigaste " <>
      "ograderade exemplaret begärs för #{Format.price(gap.raw)}, och det billigaste " <>
      "graderade för #{Format.price(gap.graded)} (#{gap.grading} hos #{gap.shop_name}). " <>
      "Det är två butikers begärda priser, inte ett mått på vad graderingen är värd."
  end

  defp expensive_link(nil), do: nil

  defp expensive_link(path) do
    {:p,
     "Toppen av de dyraste korten i lager i dag står i " <>
       ArticleText.link("De dyraste Pokémonkorten just nu", path) <> "."}
  end

  defp closing(data) do
    [
      {:h2, "Källor"},
      {:sources, sources()},
      {:note, note(data)}
    ]
  end

  # No prices on the page means the note must not claim to have checked any.
  defp note(%{spread: nil} = data) do
    "Fakta är kontrollerade " <> Format.date(data.facts_checked_on) <> "."
  end

  defp note(data) do
    "Priserna och fakta är kontrollerade " <> Format.date(data.facts_checked_on) <> "."
  end

  defp sources do
    [
      {"TCGkollen: Vad är mitt Pokémonkort värt?",
       "https://tcgkollen.se/guider/vad-ar-mitt-pokemonkort-vart"},
      {"TopCards: guide till PSA-gradering", "https://www.topcards.se/guider/psa-grading"}
    ]
  end
end
