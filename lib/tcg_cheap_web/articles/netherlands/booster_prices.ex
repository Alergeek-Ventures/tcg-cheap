defmodule TcgCheapWeb.Articles.Netherlands.BoosterPrices do
  @moduledoc """
  The Netherlands' "Wat is een eerlijke prijs voor een Pokémon-booster?": the
  cheapest loose booster today, the newest set's boxes, one bar per set and
  what each kind of box holds.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. A Dutch shop's price is the item price
  without delivery, a price from abroad includes delivery to the Netherlands,
  and the lead names both on their own bases. Nothing is quoted from a price
  list or a publisher's recommendation.

  The one hand-checked third-party fact, Intertoys' shelf price for the newest
  Elite Trainer Box, is a dated section after the layout, not a tile.
  """

  use TcgCheapWeb.Article
  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format
  alias TcgCheapWeb.VerdictComponents

  # Read on this day; the shelf price does not follow today's online offers.
  @facts_checked_on ~D[2026-12-12]
  @intertoys_etb Decimal.new("79.99")
  # The rule every description must keep.
  @description_limit 160

  @description "Wat een Pokémon-booster vandaag kost: de laagste prijs per set bij " <>
                 "Nederlandse winkels en uit het buitenland, en de verpakkingen van de " <>
                 "nieuwste set."

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "eerlijke-prijs-pokemon-booster"

  @impl true
  def title(_data), do: "Wat is een eerlijke prijs voor een Pokémon-booster?"

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{basis: :domestic, product: product, price: price, shop: shop}}
      }) do
    clip(
      "De goedkoopste losse booster van de nieuwste sets is vandaag bij een " <>
        "Nederlandse winkel de #{product}: #{Format.price(price)} bij " <>
        "#{Shops.name(shop)}, zonder verzending.",
      "De goedkoopste losse booster van de nieuwste sets is vandaag de " <>
        "#{product}: #{Format.price(price)}."
    )
  end

  def description(%{rows: %{cheapest: %{basis: :abroad, price: price, shop: shop}}}) do
    clip(
      "Alleen buitenlandse winkels hebben vandaag losse boosters van de nieuwste " <>
        "sets: met verzending naar Nederland vanaf #{Format.price(price)} bij " <>
        "#{Shops.name(shop)}.",
      "Alleen buitenlandse winkels hebben vandaag losse boosters van de nieuwste " <>
        "sets: met verzending naar Nederland vanaf #{Format.price(price)}."
    )
  end

  def description(_no_offers), do: @description

  # The product and the price stay; a longer answer drops the shop.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Rows.booster_prices(region)
    shown = page.cheapest_domestic || page.cheapest_abroad

    %{today: rows.today, rows: rows, cheapest: page.cheapest, verdict: shown_verdict(shown)}
  end

  defp shown_verdict(nil), do: nil
  defp shown_verdict(%{summary: %{verdict: verdict}}), do: verdict

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def blocks(data) do
    [lead | rest] = Layouts.booster_prices(data.rows, text(data.rows), intertoys_section())

    [lead | verdict_blocks(data.rows, data.verdict)] ++ rest
  end

  # The answer to the title: the verdict the product page gives the booster the
  # lead names, in the same words, so the two pages cannot disagree. A product
  # with too few shops, or no price at all, has no verdict to print.
  defp verdict_blocks(%{cheapest: %{product: product}}, %{status: status} = verdict)
       when status in [:good, :normal, :expensive] do
    [{:p, "Beoordeling van de #{product}: " <> verdict_sentence(verdict)}]
  end

  defp verdict_blocks(_rows, _verdict), do: []

  defp verdict_sentence(verdict) do
    sentence = VerdictComponents.verdict_label(verdict) <> ". " <> typical_sentence(verdict)
    sentence = if String.ends_with?(sentence, "."), do: sentence, else: sentence <> "."
    sentence <> delivery_note(verdict)
  end

  # The median on the basis its shops' prices have, exactly as the product page
  # prints it.
  defp typical_sentence(verdict) do
    count = verdict.typical_shops
    typical = Format.limit_price(verdict.typical)

    cond do
      verdict.typical_source == :cardmarket ->
        VerdictComponents.cardmarket_basis_note(verdict)

      verdict.typical_with_delivery ->
        gettext("Typowa cena w sklepach: %{typical} (mediana z %{count} sklepów, z dostawą)",
          typical: typical,
          count: count
        )

      true ->
        gettext(
          "Typowa cena w sklepach: %{typical} (mediana cen produktu bez dostawy z %{count} sklepów)",
          typical: typical,
          count: count
        )
    end
  end

  # A delivered price below the good limit is still not rated good when the
  # delivery costs more than the product; the product page says so in the same
  # sentence.
  defp delivery_note(%{cardmarket_delivery_over_item: true}),
    do: " " <> VerdictComponents.cardmarket_delivery_over_item_note()

  defp delivery_note(%{delivery_over_item: true}),
    do: " " <> VerdictComponents.delivery_over_item_note()

  defp delivery_note(_verdict), do: ""

  # Intertoys' shelf price, dated: the box was in the shop but not for sale
  # online, so the figure sits beside the online offers, never among them.
  defp intertoys_section do
    [
      {:h2, "Elite Trainer Box bij Intertoys"},
      {:p,
       "Bij Intertoys stond de Delta Reign Elite Trainer Box voor " <>
         "#{Format.price(@intertoys_etb)} in de winkel, met de melding dat het " <>
         "product online niet beschikbaar is om te bestellen. Die winkelprijs telt " <>
         "niet mee in de prijzen hierboven: het aanbod was niet online te koop."},
      {:note, "Gelezen op #{Format.date(@facts_checked_on)}."}
    ]
  end

  # The page's words: the layout writes the prices, the sets, the shop names
  # and the counts into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Laagste prijs van de nieuwste sets, met verzending"

  defp cheapest_label(_offer), do: "Laagste prijs van de nieuwste sets"

  defp text(rows) do
    %{
      lead:
        "De goedkoopste losse booster van de nieuwste sets die we volgen, vandaag in " <>
          "een Nederlandse winkel: %{set}, %{price} zonder verzending bij %{shop}.",
      lead_both:
        "De goedkoopste losse booster van de nieuwste sets die we volgen, vandaag in " <>
          "een Nederlandse winkel: %{set}, %{price} zonder verzending bij %{shop}. Uit " <>
          "het buitenland kost de %{abroad_set} Booster %{abroad_price} met verzending naar " <>
          "Nederland bij %{abroad_shop}.",
      lead_abroad:
        "De goedkoopste losse booster van de nieuwste sets, vandaag met verzending " <>
          "naar Nederland: %{set}, %{price} bij %{shop}; Nederlandse winkels hebben " <>
          "hem niet.",
      lead_none: "Vandaag heeft geen winkel die we volgen een Engelse booster op voorraad.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Prijzen van de nieuwste sets",
      sets_basis:
        "Prijzen van vandaag: bij een Nederlandse winkel zonder verzending; uit het " <>
          "buitenland met verzending naar Nederland. Elke balk noemt de winkel en de " <>
          "basis van de prijs.",
      sets_abroad: "Alleen uit het buitenland, met verzending naar Nederland",
      kinds_heading: "Wat zit er in de doos",
      kind_booster: "Een pakje met kaarten uit één set.",
      kind_bundle: "Boosters in een kartonnen doos, zonder extra's.",
      kind_etb: "Boosters en spullen om mee te spelen; wat precies, staat op de productpagina.",
      basis_domestic: "zonder verzending",
      basis_abroad: "met verzending naar Nederland",
      in_stock: "%{count} met voorraad in Nederland",
      in_stock_abroad: "%{count} met voorraad",
      sources_heading: "Bronnen",
      sources: [
        {"Intertoys: Delta Reign Elite Trainer Box",
         "https://www.intertoys.nl/pokemon-tcg-mega-evolution-delta-reign-elite-trainer-box"}
      ]
    }
  end
end
