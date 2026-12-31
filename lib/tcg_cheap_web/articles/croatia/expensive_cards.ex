defmodule TcgCheapWeb.Articles.Croatia.ExpensiveCards do
  @moduledoc """
  Croatia's "Najskuplje Pokémon karte u našim podacima": the dearest single
  cards by Cardmarket's trend, the one price of a card, each with the cheapest
  in-stock offer of the market's shops beside it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. Where the market's shops stock none of the ranked
  cards, the shelf keeps the trends and says there is no offer beside them.

  The shops behind the tiles are read from the ranking's own rows, not from the
  directory: a foreign shop's offer includes the delivery to Croatia while a
  home shop's does not (see `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "najskuplje-pokemon-karte"

  @impl true
  def title(_data), do: "Najskuplje Pokémon karte u našim podacima"

  @impl true
  def description(nil) do
    "Najskuplje Pokémon karte od ere Sword & Shield (studeni 2019.) po trendu " <>
      "Cardmarketa, s ponudom trgovina koje pratimo kad je na stanju."
  end

  # The ranking's price is the card's trend on every basis, so the first card's
  # figure is the card's price; the shop offer is a line of its own.
  def description(%{rows: %{cards: [first | _]}}) do
    clip(
      "Najskuplja karta od ere Sword & Shield (studeni 2019.) po trendu Cardmarketa je " <>
        "#{first.name}: #{Format.price(first.price)}. " <>
        "Uz nju ide najniža ponuda trgovine, ako je na stanju.",
      "Najskuplja karta od ere Sword & Shield (studeni 2019.) po trendu Cardmarketa je " <>
        "#{first.name}: #{Format.price(first.price)}."
    )
  end

  def description(_no_cards), do: description(nil)

  # A long card name or price keeps the card and drops the rest of the answer.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's trends, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.expensive_cards(rows, text(rows))

  # The page's words: the layout writes the numbers, the shop names and the
  # links into them.
  defp text(rows) do
    %{
      lead:
        "Najskuplja karta od ere Sword & Shield (studeni 2019.) po trendu Cardmarketa je " <>
          "%{name} iz seta %{set}: %{price}. " <>
          "Najjeftinija ponuda na stanju: %{shop}.",
      lead_no_offer:
        "Najskuplja karta od ere Sword & Shield (studeni 2019.) po trendu Cardmarketa je " <>
          "%{name} iz seta %{set}: %{price}. " <>
          "Danas je nema na stanju nijedna trgovina koju pratimo.",
      lead_empty: "Danas nijedna karta u podacima koje pratimo nema trend Cardmarketa.",
      lead_cardmarket:
        "Najskuplja karta od ere Sword & Shield (studeni 2019.) po trendu Cardmarketa je " <>
          "%{name} iz seta %{set}: %{price}. " <>
          "Nijedna od tih karata danas nema ponudu u trgovinama koje pratimo.",
      market_unknown: "bez trenda Cardmarketa",
      no_offer: "nema ponude trgovine",
      photo_missing: "Nema slike",
      cards_link: "na popisu karata",
      cards_prices: "Karte s cijenama vidiš %{cards}.",
      dearest: "Najviša cijena",
      singles: "Trgovine s pojedinačnim kartama",
      singles_caption: singles_caption(rows.shops_total),
      graded: "Ponude ocijenjenih karata",
      graded_caption: nil,
      raw: "Ponude neocijenjenih karata",
      raw_caption: nil,
      delivery_domestic:
        "Pod trendom je najjeftinija ponuda hrvatske trgovine na stanju, bez dostave.",
      delivery_mixed:
        "Pod trendom je najjeftinija ponuda na stanju; kod hrvatske trgovine bez dostave, " <>
          "kod inozemne redak uz cijenu kaže je li dostava u Hrvatsku u cijeni.",
      delivery_abroad:
        "Pod trendom je najjeftinija ponuda na stanju; dostavu u Hrvatsku navodi " <>
          "stranica karte.",
      delivery_included: "s dostavom u Hrvatsku",
      delivery_separate: "dostava zasebno",
      basis_domestic: "bez dostave",
      delivery_labeled:
        "Pod trendom je najjeftinija ponuda na stanju; kod inozemne trgovine redak uz " <>
          "cijenu kaže je li dostava u Hrvatsku u cijeni.",
      graded_note:
        "Ocijenjenih karata u popisu nema: trgovine imaju %{graded} ponuda ocijenjenih " <>
          "i %{raw} ponuda neocijenjenih karata.",
      read_note: "Što trend i ponuda znače, opisuje %{link}.",
      read_link: "tekst o provjeri vrijednosti karte",
      reason_heading: "Kako je popis sastavljen",
      reason_base:
        "Popis broji engleske karte od ere Sword & Shield (studeni 2019.), od svakog imena " <>
          "samo najskuplju, po trendu Cardmarketa bez dostave; uz kartu koju " <>
          "trgovina ima na stanju stoji i njezina najjeftinija ponuda.",
      reason_one:
        "Od hrvatskih trgovina koje pratimo pojedinačne karte ima na stanju samo " <>
          "jedna, %{name}.",
      reason_none:
        "Od hrvatskih trgovina koje pratimo pojedinačne karte nema na stanju " <>
          "nijedna, pa uz karte nema hrvatske ponude.",
      reason_many:
        "Od hrvatskih trgovina koje pratimo pojedinačne karte %{verb} na stanju " <>
          "%{shops} (%{names}).",
      reason_verbs: ["ima", "imaju", "ima"]
    }
  end

  # The noun after "od": "od 1 hrvatske trgovine", "od 3 hrvatske trgovine",
  # "od 5 hrvatskih trgovina".
  defp singles_caption(count) do
    shops =
      ArticleText.plural(count, ["hrvatske trgovine", "hrvatske trgovine", "hrvatskih trgovina"])

    "na stanju od %{shops} " <> shops
  end
end
