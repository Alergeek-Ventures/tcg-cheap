defmodule TcgCheapWeb.Articles.Hungary.ExpensiveProducts do
  @moduledoc """
  Hungary's "A legdrágább Pokémon termékek magyar boltokban": the dearest
  English sealed products the tracked Hungarian shops have in stock today,
  each with its Cardmarket reference, and what the gap between the two prices
  means.

  Every product, shop, price and count in the prose comes from the rows of
  `TcgCheap.Sealed.Priciest.list/2` and
  `TcgCheap.Sealed.ShopDirectory.directory/1` for the region's market, read
  again on each render. Nothing about a product, a year or a shop is typed, so
  a change in the ranking changes the sentences with it.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{Priciest, ShopDirectory}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Ten rows are shown; the ranking is read deeper, because a shop abroad can
  # stand among them and the list is about Hungarian shops.
  @shown 10
  @scanned 100

  # From three times the Cardmarket reference up the gap is the reader's main
  # warning. Below it the two prices are close enough that the multiple would
  # overstate the difference, so the lead says nothing about it.
  @gap_multiple 3

  @impl true
  def topic, do: :expensive_products

  @impl true
  def slug, do: "legdragabb-pokemon-termekek-magyar-boltokban"

  @impl true
  def title(_data), do: "A legdrágább Pokémon termékek magyar boltokban"

  @impl true
  def description(nil), do: fallback_description()

  def description(%{top: %{} = top}) do
    "A legdrágább tétel ma: " <>
      top.name <>
      ", " <>
      Format.price(top.price) <>
      ", " <>
      top.shop <>
      " kínálatában" <>
      description_reference(top.reference) <> "."
  end

  def description(_no_products), do: fallback_description()

  defp fallback_description do
    "A legdrágább lezárt Pokémon termékek a figyelt magyar boltokban, a Cardmarket " <>
      "referenciaértékével együtt."
  end

  defp description_reference(nil), do: ""

  defp description_reference(reference),
    do: "; a Cardmarket-referencia " <> Format.price(reference)

  @impl true
  def updated_on(%{today: nil}), do: nil

  # The sitemap reads no data; the page reads today's prices, so it changes daily.
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    ranking = Priciest.list(region.market, limit: @scanned)
    directory = ShopDirectory.directory(region.market)
    domestic = MapSet.new(directory.shops, & &1.key)

    rows =
      ranking.products
      |> Enum.filter(&MapSet.member?(domestic, &1.shop))
      |> Enum.take(@shown)
      |> Enum.map(&row(region, &1))

    %{
      today: ranking.on,
      rows: rows,
      top: List.first(rows),
      above: Enum.count(rows, &above_reference?/1),
      doubled: Enum.count(rows, &double_reference?/1),
      with_reference: Enum.count(rows, &(&1.reference != nil)),
      tracked: length(directory.shops),
      live: Enum.count(directory.shops, &(&1.sealed.in_stock > 0)),
      busiest: busiest(directory.shops),
      elsewhere: elsewhere(ranking.products, domestic),
      products_path: Paths.page_path(region, :products),
      boosters_path: Paths.page_path(region, {:article, :booster_prices})
    }
  end

  defp row(region, product) do
    %{
      name: product.name,
      path: Paths.page_path(region, {:product, product.slug}),
      shop: product.shop_name,
      shops: product.shops,
      price: product.price,
      reference: product.cardmarket_price
    }
  end

  defp above_reference?(%{reference: nil}), do: false
  defp above_reference?(%{price: price, reference: reference}), do: Decimal.gt?(price, reference)

  defp double_reference?(%{reference: nil}), do: false

  defp double_reference?(%{price: price, reference: reference}),
    do: Decimal.gt?(price, Decimal.mult(reference, 2))

  defp busiest(shops) do
    shops
    |> Enum.filter(&(&1.sealed.in_stock > 0))
    |> Enum.max_by(& &1.sealed.in_stock, fn -> nil end)
    |> case do
      nil -> nil
      shop -> %{name: shop.name, offers: shop.sealed.in_stock}
    end
  end

  # The dearest item at another tracked Hungarian shop, so a list that one
  # shop fills still shows what the rest of the market has at the top.
  defp elsewhere(products, domestic) do
    products
    |> Enum.filter(&MapSet.member?(domestic, &1.shop))
    |> Enum.sort_by(& &1.price, {:desc, Decimal})
    |> case do
      [top | rest] ->
        case Enum.find(rest, &(&1.shop != top.shop)) do
          nil -> nil
          product -> %{name: product.name, shop: product.shop_name, price: product.price}
        end

      [] ->
        nil
    end
  end

  @impl true
  def blocks(%{top: nil}) do
    [
      {:lead,
       "Ma a figyelt magyar boltokban nincs raktáron angol, lezárt termék, ezért a " <>
         "legdrágább tételről sincs mai ár. Az árak naponta frissülnek."}
    ]
  end

  def blocks(data) do
    [{:lead, lead(data)}, {:p, scope_sentence()}] ++
      ranking_section(data) ++
      reference_section(data) ++
      stock_section(data) ++
      limits_section(data)
  end

  defp lead(%{top: top}) do
    "A legdrágább raktáron lévő tétel a figyelt magyar boltokban ma: " <>
      top.name <>
      ", " <>
      Format.price(top.price) <>
      ", " <>
      top.shop <>
      " kínálatában" <>
      top_reference(top) <>
      single_sentence(top) <>
      " A lista a többi mai ajánlatot mutatja."
  end

  # A shop count of one means one listing in the whole market, so the row here
  # is a single listing too.
  defp single_sentence(%{shops: 1}), do: " A tétel egyetlen ajánlattal szerepel a listán."
  defp single_sentence(_top), do: ""

  defp top_reference(%{reference: nil}) do
    "; ehhez a tételhez ma nincs Cardmarket-referencia."
  end

  defp top_reference(%{price: price, reference: reference}) do
    "; a Cardmarket-referencia ugyanerre a termékre " <>
      Format.price(reference) <> gap_sentence(price, reference)
  end

  defp gap_sentence(price, reference) do
    case multiple(price, reference) do
      n when is_integer(n) and n >= @gap_multiple ->
        ", a bolt kínálati ára tehát a referencia mintegy " <>
          Format.number(n) <> "-szerese."

      _close ->
        "."
    end
  end

  defp multiple(price, reference) do
    if Decimal.gt?(reference, 0) do
      price |> Decimal.div(reference) |> Decimal.round(0) |> Decimal.to_integer()
    end
  end

  defp scope_sentence do
    "A rangsor a figyelt magyar boltok raktáron lévő, angol kiadású lezárt termékeit " <>
      "hasonlítja össze: mindegyiknél a legolcsóbb bolti ajánlat szerepel, szállítás " <>
      "nélkül. Egy termék akkor kerül a listára, ha a legolcsóbb összevetett ajánlata " <>
      "magyar boltnál van, ezért egy magyar ajánlat eltűnhet, ha külföldön olcsóbb. A " <>
      "Cardmarket-referencia a Cardmarket Price Trend euróban megadott értéke, a mai " <>
      "árfolyamon forintra váltva."
  end

  defp ranking_section(data) do
    [
      {:h2, ranking_heading(data.rows)},
      {:table, ["Termék", "Bolt", "Ár", "Cardmarket-referencia"], table_rows(data.rows)},
      {:p, shops_sentence(data)}
    ]
  end

  defp ranking_heading(rows) when length(rows) == @shown, do: "A tíz legdrágább tétel ma"
  defp ranking_heading(_rows), do: "A legdrágább tételek ma"

  defp table_rows(rows) do
    Enum.map(rows, fn row ->
      [
        ArticleText.link(row.name, row.path),
        row.shop,
        Format.price(row.price),
        reference_cell(row.reference)
      ]
    end)
  end

  defp reference_cell(nil), do: "–"
  defp reference_cell(reference), do: Format.price(reference)

  defp shops_sentence(data) do
    names = data.rows |> Enum.map(& &1.shop) |> Enum.uniq()

    case names do
      [name] ->
        "Mind a " <>
          Format.number(length(data.rows)) <>
          " tétel ugyanannál a boltnál van: " <>
          name <>
          "." <>
          elsewhere_sentence(data.elsewhere)

      names ->
        "A " <>
          Format.number(length(data.rows)) <>
          " tétel " <>
          Format.number(length(names)) <>
          " bolt kínálatából jön: " <> Enum.join(names, ", ") <> "."
    end
  end

  defp elsewhere_sentence(nil), do: ""

  defp elsewhere_sentence(%{name: name, shop: shop, price: price}) do
    " A legdrágább tétel más figyelt magyar boltnál ma: " <>
      name <> ", " <> Format.price(price) <> ", " <> shop <> " kínálatában."
  end

  defp reference_section(data) do
    [
      {:h2, "A bolti ár és a Cardmarket-referencia"},
      {:p, reference_sentence(data)},
      {:p,
       "A referencia nem bolti ár: a Cardmarket Price Trend euróban megadott értéke, a " <>
         "mai árfolyamon forintra váltva. A bolti ár a bolt saját ára, ezért a kettő " <>
         "különbözhet."}
    ]
  end

  defp reference_sentence(%{with_reference: 0}) do
    "A listán szereplő tételekhez ma nincs Cardmarket-referencia, ezért csak a bolti " <>
      "árat mutatjuk."
  end

  defp reference_sentence(
         %{above: above, doubled: doubled, with_reference: with_reference} = data
       ) do
    total = length(data.rows)

    comparison =
      if above == with_reference do
        ", és mindegyik drágább nála; " <>
          Format.number(doubled) <> " közülük legalább kétszer annyi."
      else
        "; közülük " <>
          Format.number(above) <>
          " drágább nála, " <>
          Format.number(doubled) <> " pedig legalább kétszer annyi."
      end

    referenced(with_reference, total) <> comparison <> missing_sentence(total - with_reference)
  end

  # The denominator is the rows that have a reference: a row without one is not
  # a row that is not dearer.
  defp referenced(with_reference, with_reference) do
    "Mind a " <> Format.number(with_reference) <> " tételnek van Cardmarket-referenciája"
  end

  defp referenced(with_reference, total) do
    "A " <>
      Format.number(total) <>
      " tételből " <> Format.number(with_reference) <> "-nek van Cardmarket-referenciája"
  end

  defp missing_sentence(0), do: ""

  defp missing_sentence(missing) do
    " A maradék " <>
      Format.number(missing) <> " tételhez ma nincs referencia, ezért azokat nem számoltuk."
  end

  defp stock_section(data) do
    [
      {:h2, "Raktáron, a bolt saját jelzése szerint"},
      {:p,
       "A lista csak olyan tételt mutat, amit a bolt a legutóbbi beolvasáskor raktáron " <>
         "lévőnek jelölt. A " <>
         Format.number(data.tracked) <>
         " figyelt magyar bolt közül ma " <>
         Format.number(data.live) <>
         " kínál raktáron terméket" <> busiest_sentence(data.busiest) <> "."}
    ]
  end

  defp busiest_sentence(nil), do: ""

  defp busiest_sentence(%{name: name, offers: offers}) do
    "; a legtöbb ilyen ajánlatot " <> name <> " kínálja: " <> Format.offers(offers)
  end

  defp limits_section(data) do
    [
      {:h2, "Amit a lista nem mond el"},
      {:list,
       [
         "A bolti ár egy ajánlat, nem piaci érték: a Cardmarket-referencia és a bolti ár " <>
           "különbsége ezt mutatja.",
         "A táblázat a termék árát mutatja, szállítás nélkül.",
         "A lista a mai bolti árak rangsora, nem ritkasági sorrend: a legdrágább tétel " <>
           "nem feltétlenül a legritkább.",
         "A magas ár nem ígéret arra, hogy a doboz később többet ér: a lista a mai " <>
           "kínálatot mutatja.",
         "A készletjelzés a legutóbbi beolvasás állapota, a következő beolvasásra " <>
           "megváltozhat."
       ]},
      {:p,
       "A teljes " <>
         ArticleText.link("termékkínálat", data.products_path) <>
         " szettenként és boltonként is mutatja az ajánlatokat, a mostani szettek árait " <>
         "pedig a " <> ArticleText.link("boosterárak cikk", data.boosters_path) <> " mutatja."}
    ]
  end
end
