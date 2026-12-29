defmodule TcgCheapWeb.Articles.Slovenia.CardValue do
  @moduledoc """
  Slovenia's "Koliko je vredna Pokémon karta?": how a reader finds a card's
  price - the Cardmarket trend, which is the card's one price, with the
  cheapest shop offer under it - how today's stock prices spread, and how to
  read one card's page.

  The figures are today's, from `TcgCheap.Cards.Value.guide/1` for the region's
  market, in the rows `TcgCheapWeb.Article.Rows.card_value/1` builds; the
  layout writes them. The read's basis says whose shops the prices are: a
  market with no singles shop of its own prices the cards of the shops abroad
  that deliver there; the example cards still come from that read.

  A shop price is stock, not a valuation: the layout's basis sentence says so.
  The example tiles head with the shop offer their card pages show, and the
  note under each names the shop and that offer's delivery basis. A card
  without a trend names the gap instead of a price.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.ArticleText

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "koliko-je-vredna-pokemon-karta"

  @impl true
  def title(_data), do: "Koliko je vredna Pokémon karta?"

  @impl true
  def description(_data) do
    "Koliko je vredna Pokémon karta: trend Cardmarket, cene v ponudbi in razpon " <>
      "ter kako ceno prebrati na strani karte."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region, examples: :rule)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text(rows))

  # The page's words: the layout writes the prices, the counts and the links
  # into them. The card's price is the trend; the cheapest shop offer is the
  # second line.
  defp text(rows) do
    %{
      lead:
        "Cena karte je trend Cardmarket. Na njeni strani je zgoraj najnižja ponudba " <>
          "običajne različice, če je na zalogi, z oceno cene; na seznamu kart je cena trend. Če karte " <>
          "nihče nima na zalogi, ostane le trend.",
      lead_empty: "V naših podatkih danes nima cene nobena angleška karta.",
      lead_cardmarket:
        "Trgovine, ki jih beremo, ne prodajajo posameznih kart, zato stran karte " <>
          "pokaže le trend Cardmarket v evrih. Isti trend ima seznam kart.",
      cards_link: "na seznamu kart",
      cards_trends: "Seznam kart s trendi %{cards}.",
      cards_prices: "Vse angleške karte so %{cards}.",
      market_unknown: "brez trenda Cardmarket",
      no_offer: "ni ponudbe trgovine",
      median: "Mediana",
      median_caption: "polovica od %{cards}",
      ninetieth: "Devet od desetih",
      ninetieth_caption: "stane toliko ali manj",
      dearest_max: "Najdražja",
      max_caption: "ena karta",
      over_detail: "%{cards} nad %{price}",
      count: "Kart na zalogi",
      count_caption: count_caption(rows.spread),
      where_shops: "v slovenskih trgovinah",
      where_abroad: "v ponudbi trgovin v tujini",
      prices_heading: "Koliko karte stanejo",
      prices_basis:
        "Najnižje cene pri %{count} angleških kartah %{where}; cena zaloge, ne " <>
          "ocena vrednosti tvoje karte.",
      band_from: "od %{price}",
      band_to: "do %{price}",
      examples_heading: "Primeri kart",
      delivery_included: "s dostavo v Slovenijo",
      delivery_separate: "dostava na strani karte",
      basis_domestic: "brez dostave",
      read_heading: "Kako brati ceno na strani karte",
      read_shops:
        "Zgoraj je najnižja ponudba običajne različice, če je na zalogi, in ocena cene; cena slovenske trgovine " <>
          "je brez dostave, ponudba iz tujine pa z dostavo, kadar karto prodaja tudi " <>
          "slovenska trgovina, sicer brez dostave. Če se tuja ponudba tudi z dostavo " <>
          "uvrsti pod slovensko ceno, stran pokaže njeno ponudbo. Cena na Cardmarketu je z " <>
          "dostavo, kadar karto prodaja tudi slovenska trgovina; kadar jo imajo samo " <>
          "trgovine v tujini, je brez dostave.",
      read_abroad:
        "Zgoraj je najnižja ponudba običajne različice v tuji trgovini, če je na zalogi, in ocena cene. Karto v " <>
          "naših podatkih prodajajo samo trgovine v tujini, zato sta cena ponudbe in " <>
          "cena na Cardmarketu brez dostave; dostava se plača posebej.",
      good_price: good_price(rows.basis),
      scanner: "Karto prepozna tudi %{link}.",
      scanner_link: "skener s kamero",
      where: "Kje karte kupiti, z dostavo in posameznimi kartami, povzema %{link}.",
      where_link: "pregled trgovin"
    }
  end

  # The good price is measured against the bare Cardmarket price, whatever the
  # page shows with delivery.
  defp good_price(:shops) do
    "Dobra cena je vsaj 5 % nižja od cene na Cardmarketu; kadar karto prodaja tudi " <>
      "slovenska trgovina, tudi vsaj 5 % nižja od cene na Cardmarketu brez dostave. Pri " <>
      "posebnih vzorcih, prvih izdajah, kartah izpred ere Sword & Shield in kartah brez cene na Cardmarketu " <>
      "se cena ne oceni."
  end

  defp good_price(_abroad) do
    "Dobra cena je vsaj 5 % nižja od cene na Cardmarketu, ki je brez dostave, " <>
      "enako kot cena ponudbe. Pri posebnih vzorcih, prvih izdajah, kartah izpred ere Sword & Shield in " <>
      "kartah brez cene na Cardmarketu se cena ne oceni."
  end

  # The caption stands under the count, so its form agrees with the number.
  defp count_caption(nil), do: nil

  defp count_caption(%{count: count}),
    do:
      ArticleText.plural(count, [
        "angleška karta",
        "angleški karti",
        "angleške karte",
        "angleških kart"
      ])
end
