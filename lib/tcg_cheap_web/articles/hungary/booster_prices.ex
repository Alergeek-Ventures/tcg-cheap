defmodule TcgCheapWeb.Articles.Hungary.BoosterPrices do
  @moduledoc """
  Hungary's "Mennyibe kerül egy Pokémon booster?": today's cheapest boosters
  in the shops of the Hungarian market, the newest set's Booster Bundle,
  Elite Trainer Box and Booster Box, and what moves a booster's price.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market: the boosters, their shops and the box prices are the same
  cached read the guide's product pages use. Nothing is quoted from a price
  list or a publisher's recommendation.

  Two dates are named separately: the page's date is the day the shops were
  read, and the hand-checked customs facts carry the day they were last
  checked, in a note of their own.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{BoosterGuide, Market, PriceGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Customs and the EU handling fee were checked here and are not read from
  # the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "mennyibe-kerul-egy-pokemon-booster"

  @impl true
  def title(_data), do: "Mennyibe kerül egy Pokémon booster?"

  @impl true
  def description(nil) do
    "A mai magyar bolti árak: mennyibe kerül egy booster szettenként, és mennyi " <>
      "a Booster Bundle, az Elite Trainer Box és a Booster Box."
  end

  def description(%{cheapest: %{product: product, verdict: verdict} = cheapest}) do
    shop = Shops.name(verdict.cheapest.shop)

    "A legolcsóbb booster ma " <>
      Format.price(verdict.cheapest.price) <>
      " (" <>
      cheapest.price_label <>
      "): " <> product.set_name <> " szettből, " <> shop <> " kínálatában."
  end

  def description(_no_offers) do
    "A mai magyar bolti árak: mennyibe kerül egy booster szettenként, és mennyi " <>
      "a Booster Bundle, az Elite Trainer Box és a Booster Box."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page reads today's prices, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)

    %{
      today: page.today,
      sets: Enum.map(page.boosters, &set_row(region, &1)),
      cheapest: labelled(page.cheapest, region.market),
      newest: page.latest && page.latest.set,
      dearest: dearest_row(page, region),
      boxes: boxes(page, region),
      products_path: Paths.page_path(region, :products),
      buying_path: Paths.page_path(region, {:article, :buying_abroad}),
      facts_checked_on: @facts_checked_on
    }
  end

  defp set_row(region, summary) do
    cheapest = summary.verdict.cheapest

    %{
      name: summary.product.name,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      price: cheapest.price,
      label: price_label(cheapest.shop, region.market),
      shops: length(summary.verdict.shop_prices)
    }
  end

  # The product page labels a price by its basis: a Hungarian shop's price is
  # the item's own, a shop abroad's carries the delivery to Hungary.
  defp price_label(shop, market) do
    if Market.domestic?(shop, market), do: "szállítási díj nélkül", else: delivered_label(shop)
  end

  # A shop abroad's price carries the delivery to Hungary, and the label names
  # the country it ships from, in the guide's own wording.
  defp delivered_label(shop) do
    case Shops.fetch(shop) do
      {:ok, %{country: country}} -> Countries.fetch!(country).delivered_from()
      :error -> "szállítással együtt"
    end
  end

  defp labelled(nil, _market), do: nil

  defp labelled(%{verdict: %{cheapest: %{shop: shop}}} = cheapest, market) do
    Map.put(cheapest, :price_label, price_label(shop, market))
  end

  defp labelled(cheapest, _market), do: cheapest

  # The dearest booster in another set than the cheapest: one sentence shows
  # what the set and its print run add to a single pack's price.
  defp dearest_row(%{boosters: boosters, cheapest: cheapest}, region) do
    cheapest_set = cheapest && cheapest.product.set_name

    boosters
    |> Enum.reject(&(&1.product.set_name == cheapest_set))
    |> Enum.sort_by(& &1.verdict.cheapest.price, {:desc, Decimal})
    |> List.first()
    |> case do
      nil ->
        nil

      summary ->
        %{
          set: summary.product.set_name,
          price: summary.verdict.cheapest.price,
          label: price_label(summary.verdict.cheapest.shop, region.market)
        }
    end
  end

  # The newest set's bundle, Elite Trainer Box and whole Booster Box where the
  # market's shops have them: the guide's own read of that set's products. One
  # row per kind, the one most shops sell, so a thin listing never stands in
  # for the box itself.
  defp boxes(%{latest: %{products: products}}, region) do
    [:booster_bundle, :elite_trainer_box, :booster_box]
    |> Enum.map(&best_of_kind(products, &1))
    |> Enum.reject(&is_nil/1)
    |> Enum.map(fn row ->
      %{
        name: row.product.name,
        path: Paths.page_path(region, {:product, row.product.slug}),
        price: row.cheapest,
        label: price_label(row.verdict.cheapest.shop, region.market),
        shops: length(row.verdict.shop_prices)
      }
    end)
  end

  defp boxes(_no_latest_set, _region), do: []

  defp best_of_kind(products, kind) do
    products
    |> Enum.filter(&(&1.type == kind))
    |> Enum.max_by(&length(&1.verdict.shop_prices), fn -> nil end)
  end

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead,
       "Ma egyik figyelt boltban sincs raktáron angol booster. Az árak naponta frissülnek."},
      {:h2, "Források"},
      {:sources, customs_sources()}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p,
       "A booster (kártyacsomag) magyar bolti ára a szállítási díj nélkül értendő, a külföldi " <>
         "ajánlat tartalmazza a Magyarországra szállítást. Az előrendelés nem " <>
         "raktárkészlet, ezért nem szerepel a táblázatokban."},
      {:h2, "Booster ára szettenként"},
      {:table, ["Termék", "Legolcsóbb ár", "Boltok"], set_rows(data)}
    ] ++
      box_blocks(data) ++
      [
        {:p,
         "A teljes " <>
           ArticleText.link("termékkínálat", data.products_path) <>
           " szettenként és boltonként is mutatja az ajánlatokat."},
        {:h2, "Mit érdemes tudni az árakról"},
        {:list,
         price_notes(data) ++
           [
             "Ahol " <>
               Format.number(PriceGuide.min_shops()) <>
               "-nál kevesebb bolt árul egy terméket, ott nincs jellemző bolti ár: " <>
               "ilyenkor a Cardmarket-trend csak viszonyítási pont, nem magyar bolti ár.",
             "A Booster Bundle, az ETB és a Booster Box több csomag egy dobozban. " <>
               "Csomagra bontva akkor jön ki jobban, ha a doboz árát elosztod a benne lévő " <>
               "boosterek számával, és összeveted a booster árával."
           ]},
        {:h2, "Külföldi rendelés"},
        {:p,
         "Az EU-n kívülről rendelt csomagra 2026. július 1. óta tételenként 3 euró " <>
           "átalányvám, november 1. óta pedig tételenként 2 euró uniós kezelési díj is " <>
           "jön. A részleteket, a tétel értelmezését és a 2028-as határidőt a " <>
           link_if(data.buying_path, "külföldi rendelésről szóló cikkünk") <>
           " mutatja."},
        {:note,
         Format.sentence(
           "A vámra és a kezelési díjra vonatkozó adatok ellenőrzése: " <>
             Format.date(data.facts_checked_on)
         )},
        {:h2, "Források"},
        {:sources, customs_sources()}
      ]
  end

  defp lead(%{cheapest: cheapest}) do
    %{product: product, verdict: verdict} = cheapest
    shop = Shops.name(verdict.cheapest.shop)

    "A legolcsóbb booster ma " <>
      Format.price(verdict.cheapest.price) <>
      " (" <>
      cheapest.price_label <>
      "): " <>
      product.set_name <>
      " szettből, " <>
      shop <>
      " kínálatában." <>
      typical_sentence(verdict)
  end

  # "Jellemzően" is a shop price: a Cardmarket trend is a reference, not what shops ask.
  defp typical_sentence(%{typical_source: :shops, typical: %Decimal{} = typical} = verdict) do
    " A boltokban jellemzően " <>
      Format.price(typical) <> " (" <> typical_label(verdict) <> ")."
  end

  defp typical_sentence(_verdict), do: ""

  # The typical price is the shops' item price, unless only shops abroad have
  # the product, when it carries the delivery like their compared price.
  defp typical_label(%{typical_with_delivery: true}), do: "szállítással együtt"
  defp typical_label(_verdict), do: "szállítási díj nélkül"

  defp price_notes(%{dearest: %{price: _, label: _, set: _} = dearest}) do
    [
      "A legdrágább booster a listán " <>
        Format.price(dearest.price) <>
        " (" <>
        dearest.label <>
        "), " <>
        dearest.set <> " szettből."
    ]
  end

  defp price_notes(_data), do: []

  defp set_rows(data) do
    Enum.map(data.sets, fn row ->
      [
        ArticleText.link(row.name, row.path),
        priced(row),
        Format.shops(row.shops)
      ]
    end)
  end

  # A price is worth what its label says: rows may mix a Hungarian shop's item
  # price with a shop abroad's delivered one.
  defp priced(row), do: Format.price(row.price) <> " (" <> row.label <> ")"

  # The newest set's three boxes, or a plain sentence when the shops have none:
  # a table with an empty body would read as a rendering fault.
  defp box_blocks(%{boxes: []}) do
    [
      {:h2, "Bundle, Elite Trainer Box és Booster Box"},
      {:p,
       "A legújabb szett Bundle-je, Elite Trainer Boxa és Booster Boxa ma egyik " <>
         "figyelt boltban sincs raktáron."}
    ]
  end

  defp box_blocks(data) do
    [
      {:h2, "Bundle, Elite Trainer Box és Booster Box"},
      {:p,
       "Ugyanaz a nap, ugyanaz a szett: #{data.newest}. A legolcsóbb raktáron lévő " <>
         "ajánlatok; amelyik dobozból ma nincs, az nem szerepel."},
      {:table, ["Termék", "Legolcsóbb ár", "Boltok"], box_rows(data)}
    ]
  end

  defp box_rows(%{boxes: boxes}) do
    Enum.map(boxes, fn row ->
      [
        ArticleText.link(row.name, row.path),
        priced(row),
        Format.shops(row.shops)
      ]
    end)
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp customs_sources do
    [
      {"A Tanács (EU) 2026/382 rendelete: 3 eurós átalányvám",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
      {"A Bizottság (EU) 2026/2152 felhatalmazáson alapuló rendelete: 2 eurós kezelési díj",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
      {"Európai Bizottság: útmutató a 3 eurós átalányvámhoz",
       "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
      {"NAV: az új, három eurós vámszabály leggyakoribb kérdései",
       "https://nav.gov.hu/sajtoszoba/hirek/Az_uj_harom_euros_vamszabaly_leggyakoribb_kerdesei"}
    ]
  end
end
