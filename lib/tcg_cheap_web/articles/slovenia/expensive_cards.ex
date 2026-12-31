defmodule TcgCheapWeb.Articles.Slovenia.ExpensiveCards do
  @moduledoc """
  Slovenia's "Najdražje Pokémon karte v naših podatkih": the dearest single
  cards by Cardmarket's trend, the one price of a card, each with the cheapest
  in-stock offer of the market's shops under it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. A tile's price is the trend without delivery; the
  shop's offer stands beside it with its own price and basis. Where the
  market's shops stock none of the ranked cards, the shelf keeps the trends and
  says there is no offer with them.

  The offers behind the tiles are read from the ranking's own rows, not from the
  directory: a foreign shop's offer includes the delivery to the region while a
  home shop's does not (see `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description_limit 160

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "najdrazje-pokemon-karte"

  @impl true
  def title(_data), do: "Najdražje Pokémon karte v naših podatkih"

  @impl true
  def description(nil) do
    "Najdražje Pokémon karte od ere Sword & Shield (november 2019) po trendu " <>
      "Cardmarket: cena vsake karte in najcenejša ponudba trgovine, kadar jo ima."
  end

  # The first card's price is its trend, so the answer quotes the trend; the
  # shop and its offer are the tile's second line.
  def description(%{rows: %{cards: [%{price: %Decimal{} = price} = first | _]}}) do
    text =
      "Najdražja karta od ere Sword & Shield (november 2019) po trendu Cardmarket je " <>
        "#{first.name}: #{Format.price(price)}. Kjer trgovina karto ima, je pod ceno njena ponudba."

    if String.length(text) <= @description_limit, do: text, else: description(nil)
  end

  def description(_no_rows), do: description(nil)

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.expensive_cards(rows, text(rows))

  # The page's words: the layout writes the numbers, the shop names and the
  # links into them. Every price the page heads a tile with is the trend, and
  # the shop's cheapest offer is the line under it.
  defp text(rows) do
    %{
      lead:
        "Najdražja karta od ere Sword & Shield (november 2019) po trendu Cardmarket je " <>
          "%{name} iz seta %{set}: %{price}. " <>
          "Najcenejša ponudba na zalogi: %{shop}.",
      lead_no_offer:
        "Najdražja karta od ere Sword & Shield (november 2019) po trendu Cardmarket je " <>
          "%{name} iz seta %{set}: %{price}. " <>
          "Danes je nima na zalogi nobena od trgovin, ki jih spremljamo.",
      lead_empty: "Danes v naših podatkih nima trenda nobena angleška karta.",
      lead_cardmarket:
        "Posameznih kart danes ne prodaja nobena trgovina, ki jo beremo, zato so na " <>
          "seznamu le trendi Cardmarket v evrih, brez ponudb.",
      market_unknown: "brez trenda Cardmarket",
      no_offer: "ni ponudbe trgovine",
      photo_missing: "Ni slike",
      cards_link: "na seznamu kart",
      cards_prices: "Vse angleške karte so %{cards}.",
      dearest: "Najvišji trend",
      singles: "Trgovine s posameznimi kartami",
      singles_caption: singles_caption(rows.shops_total),
      graded: "Ponudbe ocenjenih kart",
      graded_caption: nil,
      raw: "Ponudbe neocenjenih kart",
      raw_caption: nil,
      delivery_domestic: "Pod trendom je najcenejša ponudba slovenske trgovine, brez dostave.",
      delivery_mixed:
        "Pod trendom je najcenejša ponudba na zalogi; pri slovenski trgovini brez " <>
          "dostave, pri tuji vrstica ob ceni pove, ali je dostava v Slovenijo v ceni.",
      delivery_abroad:
        "Pod trendom je najcenejša ponudba na zalogi; dostavo do Slovenije navaja " <>
          "stran karte.",
      delivery_included: "z dostavo v Slovenijo",
      delivery_separate: "dostava posebej",
      basis_domestic: "brez dostave",
      delivery_labeled:
        "Pod trendom je najcenejša ponudba na zalogi; pri tuji trgovini vrstica ob " <>
          "ceni pove, ali je dostava v Slovenijo v ceni.",
      graded_note:
        "Ocenjenih kart v seznamu ni: med ponudbami trgovin, ki jih beremo, je v " <>
          "ohišju %{graded}, brez ohišja pa %{raw}.",
      read_note: "Kako brati trend in ponudbo, opisuje %{link}.",
      read_link: "članek o vrednosti karte",
      reason_heading: "Kako je seznam sestavljen",
      reason_base:
        "Seznam razvrsti angleške karte od ere Sword & Shield (november 2019), od vsakega " <>
          "imena le najdražjo, po trendu Cardmarket brez dostave in pod trend " <>
          "vsake karte postavi najcenejšo ponudbo trgovine, ki jo ima na zalogi.",
      reason_one:
        "Posamezne karte iz slovenskih trgovin ima na zalogi le ena trgovina, " <>
          "%{name}.",
      reason_none:
        "V naših podatkih nima posameznih kart na zalogi nobena slovenska trgovina; " <>
          "ponudbe na seznamu so iz tujine.",
      reason_many:
        "Posamezne karte iz slovenskih trgovin %{verb} na zalogi %{shops} " <>
          "(%{names}).",
      reason_verbs: ["imajo", "ima", "imata", "imajo"]
    }
  end

  defp singles_caption(1), do: "na zalogi od %{shops} slovenske trgovine"
  defp singles_caption(_count), do: "na zalogi od %{shops} slovenskih trgovin"
end
