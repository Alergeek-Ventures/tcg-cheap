defmodule TcgCheapWeb.Articles.Sweden.BoosterPrices do
  @moduledoc """
  Sweden's "Vad kostar en Pokémon-booster?": today's cheapest booster in a
  Swedish shop or, when no Swedish shop has one, the cheapest one delivered
  from abroad, the same cheapest booster's tile, one bar per set, and what the
  newest set's boxes hold and cost.

  Every figure is the guide's own read for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.booster_prices/1` builds; the layout writes them.
  A Swedish shop's price is its item price without delivery, a shop abroad's
  includes delivery to Sweden, and the page names the basis wherever a price
  appears.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheapWeb.Article.{Layouts, Rows}

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "vad-kostar-en-pokemon-booster"

  @impl true
  def title(_data), do: "Vad kostar en Pokémon-booster?"

  @impl true
  def description(_data) do
    "Vad en Pokémon-booster kostar i dag: lägsta priset per set, Booster Bundle, " <>
      "Elite Trainer Box och booster box, utan frakt och med frakt till Sverige."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes, or no price when the market has none.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cheapest: BoosterGuide.guide(region.market).cheapest
    }
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.booster_prices(rows, text(rows))

  # The page's words: the layout writes the numbers, the set names and the
  # shop names into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Billigast bland de nyaste seten, med frakt"

  defp cheapest_label(_offer), do: "Billigast bland de nyaste seten"

  defp text(rows) do
    %{
      lead:
        "Billigast bland de nyaste seten vi följer i en svensk butik i dag: en " <>
          "booster från %{set}, %{price} utan frakt hos %{shop}.",
      lead_both:
        "Billigast bland de nyaste seten vi följer i en svensk butik i dag: en " <>
          "booster från %{set}, %{price} utan frakt hos %{shop}. Från utlandet kostar " <>
          "den billigaste boostern från %{abroad_set} %{abroad_price} med frakt till " <>
          "Sverige hos %{abroad_shop}.",
      lead_abroad:
        "Billigast bland de nyaste seten är i dag en booster från %{set}: %{price} " <>
          "med frakt till Sverige hos %{shop}, en butik utomlands.",
      lead_none:
        "Ingen av butikerna vi följer har en booster i lager i dag. Priserna läses om varje dag.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Priset per set",
      sets_basis:
        "Lägsta priset i lager i dag, utan förbokningar: hos en svensk butik utan frakt, " <>
          "hos en butik utomlands med frakt till Sverige.",
      sets_abroad: "Bara från utlandet, med frakt till Sverige",
      kinds_heading: "Vad förpackningarna innehåller",
      kind_booster: "Ett paket med kort från ett set.",
      kind_bundle: "Boosters i en kartong, utan tillbehör.",
      kind_etb: "Boosters och speltillbehör; exakt vad står på produktsidan.",
      basis_domestic: "utan frakt",
      basis_abroad: "med frakt till Sverige",
      in_stock: "%{count} i Sverige har den i lager",
      in_stock_abroad: "%{count} har den i lager"
    }
  end
end
