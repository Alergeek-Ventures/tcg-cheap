defmodule TcgCheapWeb.Articles.Croatia.BuyingAbroad do
  @moduledoc """
  Croatia's "Kupnja Pokémon karata iz inozemstva i carina": the customs answer
  for a parcel from outside the EU, today's delivery prices to Croatia, and the
  products a reader orders from abroad at their delivered prices.

  The rows are `TcgCheapWeb.Article.Rows.delivery_abroad/2` - the shops abroad
  that publish a delivery price to Croatia, their stock, and the cheapest
  booster, Bundle and Elite Trainer Box - and `Layouts.delivery_abroad/2`
  writes them. The customs figures are law rather than a daily read, so the
  page dates them in its note instead of pricing them in a chip.

  The carrier's clearance fee is Hrvatska pošta's own published charge, not a
  customs duty.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # Checked on their own pages on this day, not read from the database.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :buying_abroad

  @impl true
  def slug, do: "kupnja-iz-inozemstva-carina"

  @impl true
  def title(_data), do: "Kupnja Pokémon karata iz inozemstva i carina"

  @impl true
  def description(nil) do
    "Carina i PDV na Pokémon karte iz inozemstva: što se plaća na pošiljke izvan " <>
      "Europske unije i koliko stoji dostava u Hrvatsku."
  end

  def description(%{rows: %{cheapest: %{delivery: delivery}}}) do
    "Najniža dostava u Hrvatsku iz inozemstva je #{Format.price(delivery)}; izvan EU-a " <>
      "plaćaju se PDV od 25 %, naknada od 2 € i carina, do 150 € vrijednosti 3 € po stavci."
  end

  def description(_no_shops), do: description(nil)

  # The page prints today's delivery prices; the day they were read is its date.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.delivery_abroad(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.delivery_abroad(rows, text())

  # The page's words: the layout writes the delivery prices, the shop names and
  # the counts into them. The customs amounts are the same in every state, so
  # they carry their own date in the note.
  defp text do
    %{
      lead:
        "Na pošiljke izvan Europske unije plaćaju se PDV od 25 %, naknada od 2 € po stavci i " <>
          "carina, koja je do 150 € vrijednosti 3 € po stavci; iz Europske unije carine nema.",
      heading: "Dostava iz inozemstva",
      basis: "Niže su trgovine poredane od najniže cijene dostave u Hrvatsku.",
      unpriced:
        "Za %{count} od njih cijenu dostave ne znamo ili je ne možemo preračunati u " <>
          "eure.",
      cheapest_label: "Najniža dostava",
      shops_label: "Trgovine iz inozemstva",
      shops_caption: "s objavljenom cijenom dostave",
      free_label: "Besplatna dostava od",
      free_caption: "najniži prag među trgovinama s cijenom dostave",
      stock_label: "Proizvodi i karte na stanju",
      stock_caption: "u trgovinama s cijenom dostave",
      customs_heading: "Carina i PDV",
      customs: [
        "PDV od 25 % plaća se na svaku pošiljku izvan EU-a.",
        "Od 1. srpnja 2026. carina od 3 € broji se po stavci, a ne po pošiljci: pet " <>
          "jednakih boostera je jedna stavka, a booster i podloga za igru dvije. Koliko " <>
          "se stavki broji za više različitih karata, nismo mogli potvrditi. Iznad 150 € " <>
          "carina se računa po podrijetlu, vrsti robe i vrijednosti; fiksna carina " <>
          "vrijedi do 1. srpnja 2028.",
        "Od 1. studenoga 2026. Carinska uprava naplaćuje naknadu za rukovanje (F00) od 2 € " <>
          "po stavci, neovisno o vrijednosti pošiljke. Kad pošiljku carini Hrvatska pošta, za " <>
          "pošiljke do 150 € bez IOSS-a naplaćuje i troškove zastupanja od 2,46 €; uz IOSS " <>
          "ih nema."
      ],
      note:
        Format.sentence(
          "Podaci o carini, naknadi, porezu i troškovima Hrvatske pošte provjereni su " <>
            Format.date(@facts_checked_on) <> "."
        ),
      sources_heading: "Izvori",
      sources: sources(),
      basis_abroad: "s dostavom u Hrvatsku",
      shops_more: "Prikaži ostale trgovine (%{count})",
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "PDV i carina uključeni do 150 €"},
      none: "Danas nijedna trgovina iz inozemstva ne objavljuje cijenu dostave u Hrvatsku."
    }
  end

  defp sources do
    [
      {"Vijeće EU: Uredba (EU) 2026/382 o carini od 3 €",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
      {"Komisija: Delegirana uredba (EU) 2026/2152 o naknadi od 2 €",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
      {"Europska komisija: privremena carina na pošiljke niske vrijednosti",
       "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
      {"Carinska uprava: naknada za rukovanje (F00) od 1. studenoga 2026.",
       "https://carina.gov.hr/vijesti/novosti-u-e-trgovini-od-1-studenog-2026/20603"},
      {"Hrvatska pošta: carinski nadzor, troškovi zastupanja 2,46 €",
       "https://www.posta.hr/carinski-nadzor"},
      {"Zakon o porezu na dodanu vrijednost: stopa od 25 %",
       "https://www.zakon.hr/z/1455/zakon-o-porezu-na-dodanu-vrijednost"}
    ]
  end
end
