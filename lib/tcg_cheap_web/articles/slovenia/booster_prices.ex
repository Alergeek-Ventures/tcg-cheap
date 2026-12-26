defmodule TcgCheapWeb.Articles.Slovenia.BoosterPrices do
  @moduledoc """
  Slovenia's "Koliko stane Pokémon booster?": today's cheapest booster packs,
  the newest set's Bundle, Elite Trainer Box and Booster Box, what each kind of
  box holds, and the customs rule for parcels from outside the EU.

  Every figure is today's, from TcgCheap.Sealed.BoosterGuide.guide/1 for the
  region's market, in the rows TcgCheapWeb.Article.Rows.booster_prices/1
  builds; the layout writes them. A domestic shop's price is its item price,
  without delivery; a shop abroad's price includes delivery to Slovenia, and
  the layout names the basis in every cell.

  The customs section states only what the acts in its sources say. Whether the
  shops whose prices the page prints can be charged it is computed from their
  countries.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @eu_countries ~w(AT BE BG CY CZ DE DK EE ES FI FR GR HR HU IE IT LT LU LV MT NL PL PT RO SE SI SK)

  @facts_checked_on ~D[2026-12-11]
  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "koliko-stane-pokemon-booster"

  @impl true
  def title(_data), do: "Koliko stane Pokémon booster?"

  @impl true
  def description(nil) do
    "Koliko stane Pokémon booster v Sloveniji: današnje cene po setih, cene " <>
      "Booster Bundle, Elite Trainer Box in Booster Box."
  end

  def description(%{rows: %{cheapest: %{set: set, price: price, basis: :domestic}}}) do
    clip(
      "Booster iz seta #{set} stane danes od #{Format.price(price)} v slovenski " <>
        "trgovini. Cene boosterjev po setih in boxov za Slovenijo.",
      "Booster iz seta #{set} stane danes od #{Format.price(price)} v slovenski trgovini."
    )
  end

  def description(%{rows: %{cheapest: %{set: set, price: price}}}) do
    clip(
      "Najnižja cena boosterja najnovejših setov z dostavo v Slovenijo je za set #{set} od " <>
        "#{Format.price(price)}. Cene boosterjev po setih in boxov za Slovenijo.",
      "Najnižja cena boosterja najnovejših setov z dostavo v Slovenijo je za set #{set} od " <>
        "#{Format.price(price)}."
    )
  end

  def description(_no_offers) do
    "Koliko stane Pokémon booster v Sloveniji: današnje cene po setih, cene " <>
      "Booster Bundle, Elite Trainer Box in Booster Box."
  end

  # The set and the price stay; a longer answer drops the general clause.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cheapest: page.cheapest,
      eu_only: eu_only?(page, rows),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data), do: Layouts.booster_prices(data.rows, text(data.rows), customs_blocks(data))

  defp eu_only?(page, rows) do
    shop_keys =
      (Enum.flat_map(page.boosters, &Enum.map(&1.verdict.shop_prices, fn offer -> offer.shop end)) ++
         Enum.map(rows.products, & &1.shop))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    shop_keys != [] and Enum.all?(shop_keys, &eu_shop?/1)
  end

  defp eu_shop?(key) do
    case Shops.fetch(key) do
      {:ok, shop} -> shop.country in @eu_countries
      :error -> false
    end
  end

  defp customs_blocks(data) do
    [
      {:h2, "Uvoz izven EU"},
      {:p, customs(data)},
      {:note,
       "Carina in pristojbina sta preverjeni " <> Format.date(data.facts_checked_on) <> "."}
    ]
  end

  # No price on the page: the rule stands, but nothing here says which shops'
  # prices it would touch.
  defp customs(%{rows: %{cheapest: nil}}), do: duty()

  defp customs(%{eu_only: true}) do
    duty() <>
      " Vse trgovine s cenami na tej strani pošiljajo iz EU, zato carine in " <>
      "pristojbine ni."
  end

  defp customs(_data) do
    duty() <>
      " Nekatere trgovine s cenami na tej strani pošiljajo izven EU, zato se " <>
      "carina ali pristojbina lahko pojavi."
  end

  defp duty do
    "Od 1. julija 2026 do 1. julija 2028 za pošiljko izven EU z vrednostjo do " <>
      "150 € velja carina 3 € na postavko; od 1. novembra 2026 se ne glede na vrednost " <>
      "plača še pristojbina Unije za obdelavo 2 € na postavko. Uvozni DDV 22 % se obračuna, " <>
      "če trgovina DDV ob nakupu ne obračuna."
  end

  # The page's words: the layout writes the numbers and shop names into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Najcenejši booster najnovejših setov z dostavo"

  defp cheapest_label(_offer), do: "Najcenejši booster najnovejših setov"

  defp text(rows) do
    %{
      lead:
        "Najcenejši booster najnovejših setov, ki jih spremljamo, je danes v slovenskih " <>
          "trgovinah: %{set}, %{price} brez dostave v trgovini %{shop}.",
      lead_abroad:
        "Najcenejši booster najnovejših setov z dostavo v Slovenijo je danes: %{set}, " <>
          "%{price} v trgovini %{shop}; v slovenskih trgovinah ga ni.",
      lead_both:
        "Najcenejši booster najnovejših setov, ki jih spremljamo, je danes v slovenskih " <>
          "trgovinah: %{set}, %{price} brez dostave v trgovini %{shop}. V tujini je " <>
          "najcenejši %{abroad_set} z dostavo v Slovenijo za %{abroad_price} v trgovini " <>
          "%{abroad_shop}.",
      lead_none: "V naših podatkih danes nobena trgovina nima angleškega boosterja v ponudbi.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Cene boosterjev najnovejših setov",
      sets_basis:
        "Cene slovenskih trgovin so brez dostave. Ceno tuje trgovine, z dostavo v Slovenijo, " <>
          "navedemo le, kadar boosterja nima nobena slovenska.",
      sets_abroad: "Samo iz tujine, z dostavo v Slovenijo",
      kinds_heading: "Kaj je v embalaži",
      kind_booster: "Paketek s kartami enega seta.",
      kind_bundle: "Boosterji v kartonski škatli, brez dodatkov.",
      kind_etb: "Boosterji in pripomočki za igro; kaj točno, pove stran proizvoda.",
      basis_domestic: "brez dostave",
      basis_abroad: "z dostavo v Slovenijo",
      in_stock: "v slovenskih trgovinah s ponudbo: %{n}",
      in_stock_abroad: "s ponudbo: %{n}",
      sources_heading: "Viri",
      sources: [
        {"Evropska komisija: pavšalna carina za blago nizke vrednosti do 1. julija 2028",
         "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
        {"Pošta Slovenije: ukinitev oprostitve plačila DDV pri uvozu blaga nizke vrednosti",
         "https://www.posta.si/landing/ukinitev-oprostitve-placila-ddv"},
        {"FURS: nakup prek spleta iz tretjih držav",
         "https://www.fu.gov.si/zivljenjski_dogodki_prebivalci/nakup_prek_spleta_iz_tretjih_drzav"}
      ]
    }
  end
end
