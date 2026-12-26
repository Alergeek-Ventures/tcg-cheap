defmodule TcgCheapWeb.Articles.Croatia.BoosterPrices do
  @moduledoc """
  Croatia's "Koliko košta Pokémon booster u Hrvatskoj?": today's cheapest
  booster, the newest set's products in stock, one price bar a set, and what
  each kind of box holds.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. A domestic shop's price is its item price
  without delivery, a shop abroad's is its price with delivery to Croatia, and
  the layout labels which one each row is. Every figure on the page is today's
  stock, so the page carries no third-party fact.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "koliko-kosta-pokemon-booster"

  @impl true
  def title(_data), do: "Koliko košta Pokémon booster u Hrvatskoj?"

  @impl true
  def description(nil) do
    "Cijene Pokémon boostera u trgovinama koje dostavljaju u Hrvatsku: paketić po setu, " <>
      "Elite Trainer Box, bundle i kutija, i što cijena uključuje."
  end

  def description(%{rows: %{cheapest: %{basis: :domestic, set: set, price: price}}}) do
    clip(
      "Booster iz seta #{set} stoji danas u hrvatskoj trgovini od #{Format.price(price)}, " <>
        "bez dostave. Cijene boostera, ETB-ova i kutija.",
      "Booster iz seta #{set} stoji danas u hrvatskoj trgovini od " <>
        "#{Format.price(price)}, bez dostave."
    )
  end

  def description(%{rows: %{cheapest: %{set: set, price: price}}}) do
    clip(
      "Najniža cijena boostera najnovijih setova iz inozemstva je #{Format.price(price)} s " <>
        "dostavom u " <>
        "Hrvatsku, za set #{set}. Cijene boostera, ETB-ova i kutija.",
      "Najniža cijena boostera najnovijih setova iz inozemstva je #{Format.price(price)} s " <>
        "dostavom u " <>
        "Hrvatsku, za set #{set}."
    )
  end

  def description(_no_offers), do: description(nil)

  # The set and the price stay; a longer answer drops the general clause.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  # The page prints today's prices; the day they were read is the page's date.
  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's stock, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: a domestic shop's price, which needs no delivery
  # label. A price from abroad would read as a shelf price there, so the
  # leaflet is left plain instead.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cover_cheapest)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cover_cheapest: page.cheapest
    }
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.booster_prices(rows, text(rows))

  # The page's words: the layout writes the numbers and shop names into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Najniža cijena za najnovije setove, s dostavom"

  defp cheapest_label(_offer), do: "Najniža cijena za najnovije setove"

  defp text(rows) do
    %{
      lead:
        "Najniža cijena boostera najnovijih setova koje pratimo danas je u hrvatskim " <>
          "trgovinama za set %{set}: %{price} bez dostave, u trgovini %{shop}.",
      lead_both:
        "Najniža cijena boostera najnovijih setova koje pratimo danas je u hrvatskim " <>
          "trgovinama za set %{set}: %{price} bez dostave, u trgovini %{shop}. Booster iz " <>
          "seta %{abroad_set} iz inozemstva stoji od %{abroad_price} s dostavom u Hrvatsku, " <>
          "u trgovini %{abroad_shop}.",
      lead_abroad:
        "Najniža cijena s dostavom u Hrvatsku za boostere najnovijih setova koje " <>
          "pratimo danas je za set %{set}: hrvatske ga trgovine nemaju na stanju, pa iz " <>
          "inozemstva stoji od %{price}, u trgovini %{shop}.",
      lead_none: "Danas nijedna trgovina iz popisa nema engleski booster na stanju.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Cijene boostera najnovijih setova",
      sets_basis:
        "Cijene na stanju: hrvatske trgovine bez dostave, inozemne s dostavom u Hrvatsku. " <>
          "Prednarudžba nije na stanju, pa nije ni na popisu.",
      sets_abroad: "Samo iz inozemstva, s dostavom u Hrvatsku",
      kinds_heading: "Što je u kutiji",
      kind_booster: "Paketić s kartama jednog seta.",
      kind_bundle: "Boosteri u kartonskoj kutiji, bez dodataka.",
      kind_etb: "Boosteri i pribor za igru; što točno, piše na stranici proizvoda.",
      basis_domestic: "bez dostave",
      basis_abroad: "s dostavom u Hrvatsku",
      in_stock: "hrvatske trgovine s ponudom: %{n}",
      in_stock_abroad: "trgovine s ponudom: %{n}"
    }
  end
end
