defmodule TcgCheapWeb.Articles.Czechia.BoosterPrices do
  @moduledoc """
  Czechia's "Kolik stojí Pokémon booster?": today's cheapest boosters, the
  newest set's booster, Booster Bundle, Elite Trainer Box and Booster Box, what
  each kind of box holds, and what a buyer should not pay.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. Nothing is quoted from a price list or a
  publisher's recommendation.

  The import section states only what the acts listed in its sources say, with
  the scope they give: distance sales from outside the EU, who is charged, and
  what counts as an item. Whether the page's own shops can be charged it is
  computed from their rows.

  Two dates are named separately: the page's date is the day the shops were
  read, and the hand-checked facts (customs, counterfeit packs) carry the day
  they were last checked, in a note of their own.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  # The shops behind the page send from these countries. A parcel from outside
  # the EU pays the customs duty and the Union handling fee; one from inside it
  # does not, so the section on imports must not look like a surcharge on the
  # prices the page lists.
  @eu_countries ~w(AT BE BG CY CZ DE DK EE ES FI FR GR HR HU IE IT LT LU LV MT NL PL PT RO SE SI SK)

  # Customs and the counterfeit warning were checked here and are not read from
  # the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "kolik-stoji-pokemon-booster"

  @impl true
  def title(_data), do: "Kolik stojí Pokémon booster?"

  @impl true
  def description(nil) do
    "Kolik stojí Pokémon booster v Česku: dnešní ceny podle setů, ceny Booster Bundle, " <>
      "Elite Trainer Box a Booster Box a kdy nekupovat."
  end

  def description(%{cheapest: %{basis: :domestic, set: set, price: price}}) do
    clip(
      "Booster z edice #{set} stojí dnes od #{Format.price(price)} " <>
        "v českém obchodě. Ceny boosterů podle setů a boxů pro Česko.",
      "Booster z edice #{set} stojí dnes od #{Format.price(price)} " <>
        "v českém obchodě."
    )
  end

  def description(%{cheapest: %{basis: :abroad, set: set, price: price}}) do
    clip(
      "Booster z edice #{set} mají dnes jen zahraniční obchody: " <>
        "s dopravou do Česka od #{Format.price(price)}. Ceny boosterů podle setů " <>
        "a boxů pro Česko.",
      "Booster z edice #{set} mají dnes jen zahraniční obchody: " <>
        "s dopravou do Česka od #{Format.price(price)}."
    )
  end

  def description(_no_offers) do
    "Kolik stojí Pokémon booster v Česku: dnešní ceny podle setů, ceny Booster Bundle, " <>
      "Elite Trainer Box a Booster Box a kdy nekupovat."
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

  # The sitemap reads no data; the page reads today's prices, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes, or no price when the market has none.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cheapest: rows.cheapest,
      eu_only: eu_only?(page, rows),
      facts_checked_on: @facts_checked_on
    }
  end

  # Whether every shop whose price the page prints sends from the EU: the set
  # bars and the newest set's products together. The import section then says
  # so instead of leaving the reader to assume that the prices come before
  # customs.
  defp eu_only?(page, rows) do
    shop_keys =
      (Enum.flat_map(page.boosters, &shop_keys(&1.verdict.shop_prices)) ++
         Enum.map(rows.products, & &1.shop))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    shop_keys != [] and Enum.all?(shop_keys, &eu_shop?/1)
  end

  defp shop_keys(shop_prices), do: Enum.map(shop_prices, & &1.shop)

  defp eu_shop?(key) do
    case Shops.fetch(key) do
      {:ok, shop} -> shop.country in @eu_countries
      :error -> false
    end
  end

  @impl true
  def blocks(%{rows: rows = %{cheapest: nil}}), do: Layouts.booster_prices(rows, text(rows))

  def blocks(data) do
    Layouts.booster_prices(data.rows, text(data.rows)) ++
      [
        {:h2, "Kdy booster nekupovat"},
        {:list,
         [
           "Padělky: podle návodu Bubuobchod nemá pravý booster na okrajích zoubky " <>
             "a grafiku má přesně uprostřed (ověřeno " <>
             Format.date(data.facts_checked_on) <> ")."
         ]},
        {:h2, "Dovoz ze zahraničí"},
        {:p, customs(data)},
        {:note, "Clo a poplatky jsou ověřené " <> Format.date(data.facts_checked_on) <> "."},
        {:h2, "Zdroje"},
        {:sources,
         [
           {"Nařízení Rady (EU) 2026/382: clo 3 eura",
            "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
           {"Nařízení Komise (EU) 2026/2152: poplatek 2 eura",
            "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
           {"Celní správa: zásilky ze zemí mimo EU, DPH a clo",
            "https://celnisprava.gov.cz/cz/celni-urad-praha-ruzyne/fyzicke-osoby/postovni-zasilky/prijeti/Stranky/mimo-eu.aspx"},
           {"Bubuobchod: jak poznat falešné Pokémon produkty",
            "https://www.bubuobchod.cz/jak-poznat-falesne-pokemon-produkty"}
         ]}
      ]
  end

  # The page's words: the layout writes the numbers and shop names into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Nejnižší cena za nejnovější sety s dopravou"

  defp cheapest_label(_offer), do: "Nejnižší cena za nejnovější sety"

  defp text(rows) do
    %{
      lead:
        "Nejnižší cena boosteru nejnovějších setů, které sledujeme, je dnes v českých " <>
          "obchodech za set %{set}: %{price} bez dopravy v obchodě %{shop}.",
      lead_abroad:
        "Nejnižší cena s dopravou do Česka za nejnovější sety, které sledujeme, je " <>
          "dnes za set %{set}: v Česku ho nikdo nemá, ze zahraničí ho koupíš od " <>
          "%{price} v obchodě %{shop}.",
      lead_both:
        "Nejlevnější booster nejnovějších setů, které sledujeme, je dnes %{set}: " <>
          "%{price} bez dopravy v obchodě %{shop}. Ze zahraničí je nejlevnější " <>
          "%{abroad_set} s dopravou do Česka za %{abroad_price} v obchodě %{abroad_shop}.",
      lead_none: "Dnes nemá anglický booster skladem žádný obchod.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Ceny boosterů nejnovějších setů",
      sets_basis: "Ceny skladem: český obchod bez dopravy, zahraniční s dopravou do Česka.",
      sets_abroad: "Jen ze zahraničí, s dopravou do Česka",
      kinds_heading: "Co je v krabici",
      kind_booster: "Balíček s kartami jednoho setu.",
      kind_bundle: "Boostery v kartonové krabici, bez doplňků.",
      kind_etb: "Boostery a potřeby ke hře; co přesně, říká stránka produktu.",
      basis_domestic: "bez dopravy",
      basis_abroad: "s dopravou do Česka",
      in_stock: "%{count} skladem v Česku",
      in_stock_abroad: "%{count} skladem"
    }
  end

  # Two sentences: the duty and the handling fee with their dates, and whether
  # the shops whose prices are on the page can be charged them.
  defp customs(%{eu_only: true}) do
    duty() <>
      " Obchody, jejichž ceny tu uvádíme, posílají ze zemí EU, takže " <>
      "se clo ani poplatek neplatí."
  end

  defp customs(_data) do
    duty() <>
      " Některé obchody, jejichž ceny tu uvádíme, posílají ze zemí " <>
      "mimo EU, u nich se clo nebo poplatek může objevit."
  end

  defp duty do
    "U zásilek ze zemí mimo EU se platí DPH 21 % a od 1. listopadu 2026 i manipulační " <>
      "poplatek EU 2 eura za položku. Od 1. července 2026 do 1. července 2028 platí u " <>
      "zásilek do 150 eur také clo 3 eura za položku."
  end
end
