defmodule TcgCheapWeb.Articles.Czechia.BoosterPrices do
  @moduledoc """
  Czechia's "Kolik stojí Pokémon booster?": today's cheapest boosters in the
  shops of the Czech market, the newest set's Booster Bundle, Elite Trainer Box
  and Booster Box, and what a buyer should not pay.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market: the boosters, their shops and the box prices are the same
  cached read the guide's Polish booster page uses. Nothing is quoted from a
  price list or a publisher's recommendation.

  The import section states only what the acts and the Commission guidance
  listed in its sources say, with the scope they give: distance sales from
  outside the EU, who is charged, and what counts as an item. Whether the tables
  can contain an import at all is computed from the rows they print.

  Two dates are named separately: the page's date is the day the shops were
  read, and the hand-checked facts (customs, counterfeit packs) carry the day
  they were last checked, in a note of their own.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The products a buyer compares with a single booster.
  @box_kinds [:booster_bundle, :elite_trainer_box, :booster_box]
  @box_order %{booster_bundle: 0, elite_trainer_box: 1, booster_box: 2}

  # The shops behind the tables send from these countries. A parcel from outside
  # the EU pays the customs duty and the Union handling fee; one from inside it
  # does not, so the section on imports must not look like a surcharge on the
  # prices the page lists.
  @eu_countries ~w(AT BE BG CY CZ DE DK EE ES FI FR GR HR HU IE IT LT LU LV MT NL PL PT RO SE SI SK)

  # Customs, the handling fee and the counterfeit warning were checked here and
  # are not read from the database; the page dates them separately.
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

  def description(%{cheapest_domestic: %{product: product, price: price}}) do
    "Booster z edice #{product.set_name} stojí dnes od #{Format.price(price)} " <>
      "v českém obchodě. Ceny boosterů podle setů a boxů pro Česko."
  end

  def description(%{cheapest_abroad: %{product: product, price: price}}) do
    "Booster z edice #{product.set_name} mají dnes jen zahraniční obchody: " <>
      "s dopravou do Česka od #{Format.price(price)}. Ceny boosterů podle setů " <>
      "a boxů pro Česko."
  end

  def description(_no_offers) do
    "Kolik stojí Pokémon booster v Česku: dnešní ceny podle setů, ceny Booster Bundle, " <>
      "Elite Trainer Box a Booster Box a kdy nekupovat."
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
    newest = List.first(page.boosters)
    boxes = boxes(page, region)

    %{
      today: page.today,
      sets: Enum.map(page.boosters, &set_row(region, &1)),
      cheapest: page.cheapest,
      cheapest_domestic: page.cheapest_domestic,
      cheapest_abroad: page.cheapest_abroad,
      newest: newest && newest.product.set_name,
      boxes: boxes,
      # The newest set's loose booster, the figure a box's price is compared
      # with; nil when no shop prices it.
      loose_price: newest && newest.verdict.cheapest.price,
      packs_known?: Enum.any?(boxes, & &1.per_pack),
      eu_only: eu_only?(page, boxes),
      products_path: Paths.page_path(region, :products),
      facts_checked_on: @facts_checked_on
    }
  end

  # Whether every shop whose price the page prints sends from the EU, the set
  # table's rows and the box table's together: the import section then says so
  # instead of leaving the reader to assume that the prices come before customs.
  defp eu_only?(page, boxes) do
    shop_keys =
      (Enum.flat_map(page.boosters, &shop_keys(&1.verdict.shop_prices)) ++
         Enum.flat_map(boxes, & &1.shop_keys))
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

  defp set_row(region, summary) do
    %{
      name: summary.product.name,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      price: summary.verdict.cheapest.price,
      shops: length(summary.verdict.shop_prices)
    }
  end

  # The newest set's bundle, Elite Trainer Box and Booster Box where the
  # market's shops have them: the guide's own read of that set's products, so
  # the page and the home cover price the same rows.
  defp boxes(%{latest: %{products: products}}, region) do
    products
    |> Enum.filter(&(&1.product.kind in @box_kinds))
    |> Enum.sort_by(&{Map.fetch!(@box_order, &1.product.kind), Decimal.to_float(&1.cheapest)})
    |> Enum.map(fn product ->
      %{
        name: product.product.name,
        path: Paths.page_path(region, {:product, product.product.slug}),
        price: product.cheapest,
        shops: length(product.verdict.shop_prices),
        shop_keys: shop_keys(product.verdict.shop_prices),
        per_pack: product.per_pack,
        loose_price: product.single
      }
    end)
  end

  defp boxes(_no_latest_set, _region), do: []

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead, "Dnes nemá anglický booster skladem žádný obchod. Ceny se obnovují každý den."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Kolik stojí booster podle setu"},
      {:p,
       "Tabulka ukazuje nejnižší cenu, kterou dnes najdeš skladem v obchodech " <>
         "dodávajících do Česka. U českého obchodu je to cena bez dopravy, u " <>
         "zahraničního včetně dopravy do Česka. Předobjednávky se nepočítají." <>
         customs_scope(data)},
      {:table, ["Set", "Nejnižší cena", "Obchodů"], set_rows(data)},
      {:h2, "Co stojí Booster Bundle, Elite Trainer Box a Booster Box"},
      {:p, "Ceny nejnovějšího setu, #{data.newest}: vždy nejnižší nabídka skladem."}
    ] ++
      box_section(data) ++ box_note(data) ++ rest_blocks(data)
  end

  # A table and its note go together: with no box in stock the section is one
  # sentence and nothing explains a table that is not there.
  defp box_section(%{boxes: boxes} = data) when is_list(boxes) and boxes != [] do
    [{:table, ["Produkt", "Nejnižší cena", "Obchodů"], box_rows(data)}]
  end

  defp box_section(_no_boxes) do
    [
      {:p,
       "Pro tuto edici dnes žádný obchod neprodává Booster Bundle, Elite Trainer Box " <>
         "ani Booster Box na skladě."}
    ]
  end

  defp box_rows(%{boxes: boxes}) do
    Enum.map(boxes, fn row ->
      [
        ArticleText.link(row.name, row.path),
        Format.price(row.price),
        Format.shops(row.shops)
      ]
    end)
  end

  defp box_note(%{boxes: []}), do: []

  defp box_note(data) do
    [
      {:note,
       "Počet obchodů za cenou říká, z kolika nabídek vybíráš. Názvy produktů jsou " <>
         "z katalogu Cardmarketu: „Booster Box (18 Boosters)“ je poloviční box." <>
         pack_sentence(data)}
    ]
  end

  defp rest_blocks(data) do
    [
      {:p,
       "Celý " <>
         ArticleText.link("přehled produktů", data.products_path) <>
         " ukazuje i ostatní edice a nabídky jednotlivých obchodů."},
      {:h2, "Kdy booster nekupovat"},
      {:list,
       [
         "Padělky: podle obchodu Bubuobchod se originální booster nesežene pod 50 Kč. " <>
           "Pravý booster nemá na okrajích zoubky a má grafiku přesně uprostřed.",
         "Předobjednávka není skladem. Obchod ji odešle až po vydání setu."
       ]},
      {:h2, "Dovoz ze zahraničí"},
      {:p,
       "Od 1. července 2026 platí u zásilek ze zemí mimo EU do 150 eur clo 3 eura " <>
         "za položku. Clo 3 eura skončí 1. července 2028."},
      {:p,
       "Clo se nepočítá za každý kus: položkou je zboží stejného druhu v jedné " <>
         "zásilce. Pět stejných boosterů je jedna položka, booster a podložka dvě."},
      {:p,
       "Od 1. listopadu 2026 se k tomu přidává manipulační poplatek EU 2 eura za " <>
         "položku u zboží koupeného na dálku ze zemí mimo EU. U zásilky nad 150 eur " <>
         "se clo 3 eura neplatí a platí běžné clo podle celního sazebníku; poplatek " <>
         "2 eura zůstává."},
      {:p,
       "Clo i poplatek platí prodejce nebo dovozce a k tobě se dostanou přes " <>
         "platformu, poštu nebo kurýra, spolu s poplatkem za proclení, který si " <>
         "účtuje dopravce. Účtují se i tehdy, když byla DPH zaplacena už při nákupu."},
      {:note,
       "Údaje o cle, poplatcích a padělcích jsou ověřené " <>
         Format.date(data.facts_checked_on) <> "."},
      {:h2, "Zdroje"},
      {:sources,
       [
         {"Nařízení Rady (EU) 2026/382 z 11. února 2026: clo 3 eura",
          "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
         {"Nařízení Komise v přenesené pravomoci (EU) 2026/2152 z 21. září 2026: " <>
            "manipulační poplatek 2 eura",
          "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
         {"Evropská komise: dočasné clo 3 eura (vodítko, 8. 6. 2026)",
          "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
         {"Celní správa: manipulační poplatek 2 eura (tisková zpráva z 24. 9. 2026)",
          "https://celnisprava.gov.cz/cz/tiskove-zpravy/2026/Stranky/Evropsk%C3%A1-unie-zav%C3%A1d%C3%AD-nov%C4%9B-manipula%C4%8Dn%C3%AD-poplatek-2-EUR-na-dovoz-z%C3%A1silek-ze-t%C5%99et%C3%ADch-zem%C3%AD.aspx"},
         {"Bubuobchod: jak poznat falešné Pokémon produkty",
          "https://www.bubuobchod.cz/jak-poznat-falesne-pokemon-produkty"}
       ]}
    ]
  end

  defp customs_scope(%{eu_only: true}) do
    " Obchody, jejichž ceny tu uvádíme, posílají ze zemí EU, takže se clo ani " <>
      "manipulační poplatek neplatí: podle pravidel EU se platí jen u zásilek ze " <>
      "zemí mimo EU."
  end

  defp customs_scope(_data) do
    " Některé obchody, jejichž ceny tu uvádíme, posílají ze zemí mimo EU; u nich " <>
      "se clo nebo manipulační poplatek může objevit."
  end

  # The answer names the set its price is from: the cheapest booster is often
  # not the newest set's, and the two must not be mixed. It answers with the
  # cheapest booster in a Czech shop (its item price, "bez dopravy", as the
  # product page words it); a delivered price from abroad is a second, labelled
  # sentence. "Only shops abroad have it" reads the page-level offers over every
  # set, not one summary's.
  defp lead(
         %{cheapest_domestic: %{summary: summary, product: product, price: price, shop: shop}} =
           data
       ) do
    "Nejlevnější booster je dnes z edice #{product.set_name}: #{Format.price(price)} " <>
      "bez dopravy v českém obchodě #{Shops.name(shop)}." <>
      abroad_sentence(data.cheapest_abroad) <>
      typical_sentence(summary.verdict)
  end

  defp lead(%{cheapest_abroad: %{summary: summary, product: product, price: price, shop: shop}}) do
    "Nejlevnější booster je dnes z edice #{product.set_name}: v Česku ho nemá " <>
      "žádný obchod, ze zahraničí ho s dopravou do Česka koupíš od " <>
      "#{Format.price(price)} v obchodě #{Shops.name(shop)}." <>
      typical_sentence(summary.verdict)
  end

  defp abroad_sentence(%{price: price, shop: shop}) do
    " Ze zahraničí ho s dopravou do Česka koupíš od #{Format.price(price)} " <>
      "v obchodě #{Shops.name(shop)}."
  end

  defp abroad_sentence(nil), do: ""

  # "Obvykle" is a shop price: a Cardmarket trend is a reference, not what shops ask.
  defp typical_sentence(%{
         typical_source: :shops,
         typical: %Decimal{} = typical,
         typical_with_delivery: true
       }),
       do: " Běžná cena u obchodů je #{Format.price(typical)} i s dopravou."

  defp typical_sentence(%{typical_source: :shops, typical: %Decimal{} = typical}),
    do: " Běžná cena u obchodů je #{Format.price(typical)}."

  defp typical_sentence(_verdict), do: ""

  defp set_rows(data) do
    Enum.map(data.sets, fn row ->
      [
        ArticleText.link(row.name, row.path),
        Format.price(row.price),
        Format.shops(row.shops)
      ]
    end)
  end

  # A box's price per booster is what a buyer compares with loose packs. It is
  # printed only where the shops record the pack count; otherwise the page says
  # why it is missing and gives the loose booster's price instead of inventing
  # a count.
  defp pack_sentence(%{packs_known?: true, boxes: boxes}) do
    boxes
    |> Enum.filter(& &1.per_pack)
    |> Enum.map(fn row -> "#{row.name}: #{Format.price(row.per_pack)} za booster" end)
    |> case do
      [] -> ""
      list -> " Cena za jeden booster v boxu: " <> Enum.join(list, ", ") <> "."
    end
  end

  defp pack_sentence(%{loose_price: %Decimal{} = loose, newest: newest}) do
    " Cenu za jeden booster v boxu nespočítáme, protože počet boosterů v boxu " <>
      "naše data neuvádějí. Samostatný booster setu #{newest} stojí " <>
      Format.price(loose) <> "."
  end

  defp pack_sentence(_data), do: ""
end
