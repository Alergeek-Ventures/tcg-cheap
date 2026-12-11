defmodule TcgCheapWeb.Articles.Czechia.BoosterPrices do
  @moduledoc """
  Czechia's "Kolik stojí Pokémon booster?": today's cheapest boosters in the
  shops of the Czech market, the same set's Booster Bundle, Elite Trainer Box
  and Booster Box, and what a buyer should not pay.

  Every price is today's: the boosters come from
  `TcgCheap.Sealed.BoosterGuide.prices/2` for the region's market, and the
  boxes from the same shops' in-stock offers (`TcgCheap.Sealed.Summary`).
  Nothing is quoted from a price list or a publisher's recommendation.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{BoosterGuide, Stock, Summary}
  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{Format, Paths}

  # The products a buyer compares with a single booster.
  @box_kinds [:booster_bundle, :elite_trainer_box, :booster_box]
  @box_order %{booster_bundle: 0, elite_trainer_box: 1, booster_box: 2}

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

  def description(%{cheapest: %{product: product, verdict: verdict}}) do
    "Booster z edice #{product.set_name} stojí dnes od " <>
      "#{Format.price(verdict.cheapest.price)}. Ceny boosterů podle setů a boxů " <>
      "pro Česko."
  end

  def description(_no_offers) do
    "Kolik stojí Pokémon booster v Česku: dnešní ceny podle setů, ceny Booster Bundle, " <>
      "Elite Trainer Box a Booster Box a kdy nekupovat."
  end

  # Prices change every day the shops are read, so the article is as fresh as
  # today's data; a day without a fetch keeps the last prices it has.
  @impl true
  def updated_on(_data), do: Date.utc_today()

  @impl true
  def data(region, now) do
    %{boosters: boosters, cheapest: cheapest, today: today} =
      BoosterGuide.prices(now, region.market)

    newest = List.first(boosters)

    %{
      today: today,
      sets: Enum.map(boosters, &set_row(region, &1)),
      cheapest: cheapest,
      newest: newest && newest.product.set_name,
      boxes: newest && boxes(region, now, newest.product.set_name),
      products_path: Paths.page_path(region, :products)
    }
  end

  defp set_row(region, summary) do
    %{
      name: summary.product.name,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      price: summary.verdict.cheapest.price,
      shops: length(summary.verdict.shop_prices)
    }
  end

  # The newest set's bundle, Elite Trainer Box and Booster Box where its
  # shops have them in stock, cheapest first within their order. A box's
  # price is the lowest one a buyer can pay today, not a typical one.
  defp boxes(region, now, set) do
    now
    |> in_stock_boxes(region, set)
    |> Summary.list(now, region.market)
    |> Enum.filter(&(&1.verdict.cheapest && not &1.preorder?))
    |> Enum.sort_by(
      &{Map.fetch!(@box_order, &1.product.kind), Decimal.to_float(&1.verdict.cheapest.price)}
    )
    |> Enum.map(fn summary ->
      %{
        name: summary.product.name,
        path: Paths.page_path(region, {:product, summary.product.slug}),
        price: summary.verdict.cheapest.price,
        shops: length(summary.verdict.shop_prices)
      }
    end)
  end

  defp in_stock_boxes(now, region, set) do
    Sealed.list_products!(
      query: [
        filter:
          Stock.in_stock_filter(region.market, now) ++
            [edition: :en, set_name: set, kind: [in: @box_kinds]],
        select: Summary.fields()
      ]
    )
  end

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead,
       "Dnes žádný obchod neprodává anglický booster na skladě. Ceny se obnovují každý den."},
      {:p,
       "Česky tištěné boostery neexistují: hra vychází ve dvanácti jazykových verzích a čeština mezi nimi není."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Kolik stojí booster podle setu"},
      {:p,
       "Tabulka ukazuje nejnižší cenu, kterou dnes obchody pro Česko mají na skladě. " <>
         "U českého obchodu je to cena bez dopravy, u zahraničního včetně dopravy do Česka. " <>
         "Předobjednávky se nepočítají."},
      {:table, ["Set", "Nejnižší cena", "Obchodů"], set_rows(data)},
      {:h2, "Co stojí bundle, Elite Trainer Box a Booster Box"},
      {:p, "Stejný den, stejný set: #{data.newest}. Ceny jsou nejnižší nabídky na skladě."},
      {:table, ["Produkt", "Nejnižší cena", "Obchodů"], box_rows(data)},
      {:p,
       "Celý [přehled produktů](#{data.products_path}) ukazuje i ostatní edice a nabídky jednotlivých obchodů."},
      {:h2, "Kdy booster nekupovat"},
      {:list,
       [
         "Originální booster nekoupíš pod zhruba 50 Kč. Balíčky za 10 až 30 Kč z večerek a " <>
           "vietnamských prodejen jsou téměř vždy falzifikáty; ceny 10 až 30 Kč uvádí diskuse " <>
           "z roku 2023.",
         "Starší sety a limitované boxy mají přirážku. Než zaplatíš, porovnej cenu s " <>
           "Cardmarketem a s dnešními nabídkami v přehledu.",
         "Česky tištěné boostery neexistují. Hra vychází ve dvanácti jazykových verzích a čeština " <>
           "mezi nimi není. V češtině vyšla pravidla sady Battle Academy 2024 CZ/SK; jazyk jejích " <>
           "karet výrobce neuvádí.",
         "Předobjednávka není skladem. Obchod ji odešle až po vydání setu."
       ]},
      {:h2, "Dovoz ze zahraničí"},
      {:p,
       "Od 1. července 2026 platí u zásilek do 150 eur clo 3 eura za položku. Od 1. listopadu " <>
         "2026 k tomu Evropská unie přidala manipulační poplatek 2 eura za položku; jeho výši " <>
         "stanovil unijní akt z 26. října 2026. K obojímu se připočítává 21 % DPH; u dražší " <>
         "zásilky clo 3 eura neplatí, poplatek a DPH ano."},
      {:h2, "Zdroje"},
      {:sources,
       [
         {"Celní správa: manipulační poplatek 2 eura",
          "https://celnisprava.gov.cz/cz/tiskove-zpravy/2026/Stranky/Evropsk%C3%A1-unie-zav%C3%A1d%C3%AD-nov%C4%9B-manipula%C4%8Dn%C3%AD-poplatek-2-EUR-na-dovoz-z%C3%A1silek-ze-t%C5%99et%C3%ADch-zem%C3%AD.aspx"},
         {"Celní správa: zásilky e-commerce",
          "https://celnisprava.gov.cz/cz/clo/e-commerce/Stranky/Z%C3%A1silky-e-commerce.aspx"},
         {"Bubuobchod: jak poznat falešné Pokémon produkty",
          "https://www.bubuobchod.cz/jak-poznat-falesne-pokemon-produkty"},
         {"eMimino: falešné kartičky (diskuse z roku 2023)",
          "https://www.emimino.cz/diskuse/pokemon-ne-originalni-karticky-488230/"},
         {"CDMC: 30th Celebration a jazykové verze", "https://cdmc.cz/30th-celebration"},
         {"Mysi doupě: Battle Academy 2024 CZ/SK",
          "https://www.mysidoupe.eu/pokemon-tcg--battle-academy-2024-cz-sk/"}
       ]}
    ]
  end

  defp lead(%{cheapest: cheapest, newest: newest}) do
    %{verdict: verdict} = cheapest
    shop = Shops.name(verdict.cheapest.shop)

    "Booster z nejnovější edice #{newest} stojí dnes od #{Format.price(verdict.cheapest.price)} " <>
      "v obchodě #{shop}.#{typical_sentence(verdict.typical)}"
  end

  defp typical_sentence(%Decimal{} = typical), do: " Obvykle stojí #{Format.price(typical)}."
  defp typical_sentence(_unknown), do: ""

  defp set_rows(data) do
    Enum.map(data.sets, fn row ->
      [
        "[#{row.name}](#{row.path})",
        Format.price(row.price),
        Format.shops(row.shops)
      ]
    end)
  end

  defp box_rows(%{boxes: boxes}) when is_list(boxes) and boxes != [] do
    Enum.map(boxes, fn row ->
      [
        "[#{row.name}](#{row.path})",
        Format.price(row.price),
        Format.shops(row.shops)
      ]
    end)
  end

  defp box_rows(_no_boxes) do
    [["Bundle, Elite Trainer Box a Booster Box", "Dnes nejsou na skladě", "0 obchodů"]]
  end
end
