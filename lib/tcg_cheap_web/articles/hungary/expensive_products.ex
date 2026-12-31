defmodule TcgCheapWeb.Articles.Hungary.ExpensiveProducts do
  @moduledoc """
  Hungary's "A legdrágább Pokémon termékek magyar boltokban": the dearest
  English sealed products the tracked Hungarian shops have in stock today,
  each with its Cardmarket reference, and what the gap between the two prices
  means.

  Every product, shop, price and count in the page comes from the rows of
  `TcgCheap.Sealed.Priciest.list/2` and
  `TcgCheap.Sealed.ShopDirectory.directory/1` for the region's market, read
  again on each render. The ranking leaves out the multi-box cases the
  products list also shows, so the page names that scope instead of calling
  its rows the dearest of everything. Nothing about a product, a year or a
  shop is typed.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{Priciest, ShopDirectory}
  alias TcgCheapWeb.Article.Hungarian
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # Ten rows are shown; the ranking is read deeper, because a shop abroad can
  # stand among them and the list is about Hungarian shops.
  @shown 10
  @scanned 100

  # The tiles show the dearest products of the table below: four make a full
  # row on a phone. Only a product the shop photographed gets a tile; a
  # photo-less one stays in the table below.
  @tiles 4

  # From three times the Cardmarket reference up the gap is the reader's main
  # warning. Below it the two prices are close enough that the multiple would
  # overstate the difference.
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
    "A legdrágább termék ma: " <>
      top.name <>
      ", " <>
      Format.price(top.price) <>
      ", " <>
      Hungarian.with_article(top.shop) <>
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
      elsewhere: elsewhere(ranking.products, domestic),
      tiles: photo_tiles(rows)
    }
  end

  defp row(region, product) do
    %{
      name: product.name,
      path: Paths.page_path(region, {:product, product.slug}),
      shop: product.shop_name,
      shop_key: product.shop,
      shops: product.shops,
      price: product.price,
      reference: product.cardmarket_price,
      photo: photo(product.product)
    }
  end

  # The photo fields the product tiles read, loaded for the rows the ranking
  # keeps; the read itself selects no photos.
  defp photo(product) do
    product = Ash.load!(product, [:stored_photo_small_url, :photo_placeholder])

    %{
      image: product.stored_photo_small_url,
      placeholder: product.photo_placeholder,
      kind: product.kind
    }
  end

  defp above_reference?(%{reference: nil}), do: false
  defp above_reference?(%{price: price, reference: reference}), do: Decimal.gt?(price, reference)

  defp double_reference?(%{reference: nil}), do: false

  defp double_reference?(%{price: price, reference: reference}),
    do: Decimal.gt?(price, Decimal.mult(reference, 2))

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

  # No product photo means a drawing of sealed products, never a shop's logo.
  @impl true
  def cover(%{rows: rows}) do
    case Enum.find_value(rows, & &1.photo.image) do
      nil -> %{schematic: %{kind: :sealed, description: ""}}
      image -> %{picture: image}
    end
  end

  @impl true
  def blocks(%{top: nil}) do
    [
      {:lead,
       "Ma nincs olyan angol, lezárt termék, amelyet a legolcsóbban magyar bolt " <>
         "kínálna, ezért a legdrágább termékről sincs mai ár."}
    ]
  end

  def blocks(data) do
    [{:lead, lead(data)}, {:chips, chips(data)}] ++
      shelf_note(data) ++
      products_section(data) ++
      ranking_section(data) ++ reference_section(data)
  end

  # Only a product the shop photographed gets a tile: a photo-less one would be
  # the same drawing four times. The note points the reader to the compact list
  # below, which holds every row with its price.
  defp products_section(%{tiles: []}), do: []
  defp products_section(%{tiles: tiles}), do: [{:products, tiles}]

  defp shelf_note(%{rows: rows, tiles: tiles}) do
    cond do
      tiles == [] ->
        [
          {:p,
           "Egyik termékhez sem közöl a bolt fotót, ezért képsor helyett a lenti " <>
             "táblázat sorolja fel mindet."}
        ]

      Enum.any?(rows, &is_nil(&1.photo.image)) ->
        [
          {:p,
           "A képsor a lenti táblázat azon termékeit mutatja, amelyekhez a bolt " <>
             "fotót közöl; a többi a táblázatban szerepel."}
        ]

      true ->
        []
    end
  end

  # The first sentence frames the top row as one shop's asking price, not a
  # market value: both figures and their multiple stand in it, and the shop
  # concentration is read from the rows themselves.
  defp lead(%{top: top} = data) do
    "A magyar boltok legdrágább mai kínálati ára: " <>
      ArticleText.link(top.name, top.path) <>
      ", " <>
      Format.price(top.price) <>
      ", " <>
      Hungarian.with_article(top.shop) <>
      " kínálatában" <>
      top_reference(top) <>
      ". Ez egyetlen bolt kért ára, nem a termék piaci értéke." <>
      single_shop_sentence(data.rows)
  end

  defp single_shop_sentence([_, _ | _] = rows) do
    case rows |> Enum.map(& &1.shop) |> Enum.uniq() do
      [name] ->
        " A lista összes terméke (" <>
          Format.number(length(rows)) <>
          ") ugyanannál a boltnál van: " <> name <> "."

      _shops ->
        ""
    end
  end

  # One row is not a concentration: "all one product" says nothing.
  defp single_shop_sentence(_rows), do: ""

  defp top_reference(%{reference: nil}) do
    "; ehhez a termékhez ma nincs Cardmarket-referencia"
  end

  defp top_reference(%{price: price, reference: reference}) do
    "; a Cardmarket-referencia ugyanerre a termékre " <>
      Format.price(reference) <> gap_sentence(price, reference)
  end

  defp gap_sentence(price, reference) do
    case multiple(price, reference) do
      n when is_integer(n) and n >= @gap_multiple ->
        ", a bolt kínálati ára tehát a referencia mintegy " <>
          Format.number(n) <> "-szerese"

      _close ->
        ""
    end
  end

  defp multiple(price, reference) do
    if Decimal.gt?(reference, 0) do
      price |> Decimal.div(reference) |> Decimal.round(0) |> Decimal.to_integer()
    end
  end

  defp chips(%{top: top, rows: rows}) do
    [
      %{
        label: "Legdrágább kínálat",
        value: Format.price(top.price),
        caption: top.name,
        detail: top.shop
      },
      %{
        label: "Cardmarket-referencia",
        value: top.reference && Format.price(top.reference),
        caption: "ugyanerre a termékre",
        detail: nil
      },
      %{
        label: "A listán",
        value: Format.number(length(rows)),
        caption: "raktáron lévő termék",
        detail: nil
      }
    ]
    |> Enum.reject(&is_nil(&1[:value]))
  end

  # The table's photographed products as tiles, so the page opens on pictures of
  # the same products it lists: a product without a photo stays in the compact
  # list below, never in a row of identical drawings.
  defp photo_tiles(rows) do
    rows
    |> Enum.filter(& &1.photo.image)
    |> Enum.take(@tiles)
    |> Enum.map(fn row ->
      row.photo
      |> Map.merge(%{
        name: row.name,
        price: Format.price(row.price),
        note:
          row.shop <>
            " · " <> OfferComponents.bare_price_note(%{shop: row.shop_key, price: row.price}),
        path: row.path
      })
    end)
  end

  defp ranking_section(data) do
    [
      {:h2, "A legdrágább termékek ma"},
      {:p, scope_sentence()},
      {:table, ["Termék és ár", "Cardmarket-referencia"], table_rows(data.rows)},
      {:p, shops_sentence(data)}
    ]
  end

  # The scope the ranking leaves out, named so the list cannot be read as the
  # products list's own order: a multi-box case is one listing whose boxes are
  # the products a buyer compares.
  defp scope_sentence do
    "A rangsor csak azokat a figyelt magyar boltoknál raktáron lévő, angol " <>
      "termékeket hasonlítja össze, amelyeknek a legolcsóbb ajánlata magyar bolti, a " <>
      "szállítás nélküli áron; a többdozós karton (case) nem szerepel a listán."
  end

  defp table_rows(rows) do
    Enum.map(rows, fn row ->
      [
        ArticleText.link(row.name, row.path) <> " · " <> Format.price(row.price),
        reference_cell(row.reference)
      ]
    end)
  end

  # A product with no Cardmarket reference keeps the cell's shape with a dash,
  # so the column does not shift.
  defp reference_cell(nil), do: "–"
  defp reference_cell(reference), do: Format.price(reference)

  # One row is one product, so the sentence counts products; a single row
  # reads wrong behind "a 1 ...", so it gets a sentence of its own.
  defp shops_sentence(data) do
    names = data.rows |> Enum.map(& &1.shop) |> Enum.uniq()
    count = length(data.rows)

    case names do
      [name] when count == 1 ->
        "A listán egyetlen termék van, és az is " <>
          Hungarian.with_article(name) <>
          " kínálatából jön" <> elsewhere_sentence(data.elsewhere) <> "."

      [name] ->
        "A lista összes terméke (" <>
          Format.number(count) <>
          ") ugyanannál a boltnál van: " <>
          name <> elsewhere_sentence(data.elsewhere) <> "."

      names ->
        "A listán " <>
          Format.number(count) <>
          " termék van, " <>
          Format.number(length(names)) <>
          " bolt kínálatából: " <> Enum.join(names, ", ") <> "."
    end
  end

  defp elsewhere_sentence(nil), do: ""

  defp elsewhere_sentence(%{name: name, shop: shop, price: price}) do
    ". A legdrágább termék más figyelt magyar boltnál ma: " <>
      name <>
      ", " <> Format.price(price) <> ", " <> Hungarian.with_article(shop) <> " kínálatában"
  end

  defp reference_section(data) do
    [
      {:h2, "A bolti ár és a Cardmarket-referencia"},
      {:p, reference_sentence(data)}
    ]
  end

  defp reference_sentence(%{with_reference: 0}) do
    "A listán szereplő termékekhez ma nincs Cardmarket-referencia, ezért csak a bolti " <>
      "árat mutatjuk."
  end

  # One product gets its own sentence: Hungarian keeps the noun singular after
  # any numeral, but "a 1 terméknek" reads wrong, so the count of one is said
  # in words instead.
  defp reference_sentence(%{above: 1, with_reference: 1, doubled: doubled}) do
    "A listán egyetlen terméknek van Cardmarket-referenciája, és a bolti ára drágább " <>
      "nála" <> double_clause(1, doubled)
  end

  defp reference_sentence(%{above: 0, with_reference: 1}) do
    "A listán egyetlen terméknek van Cardmarket-referenciája, a bolti ára azonban nem " <>
      "drágább nála."
  end

  defp reference_sentence(
         %{above: above, doubled: doubled, with_reference: with_reference} = data
       ) do
    total = length(data.rows)

    comparison =
      if above == with_reference do
        "A listán " <>
          Format.number(with_reference) <>
          " terméknek van Cardmarket-referenciája, és mindegyik drágább nála; " <>
          Format.number(doubled) <> " közülük legalább kétszer annyi."
      else
        "A listán szereplő " <>
          Format.number(total) <>
          " termék közül " <>
          Format.number(with_reference) <>
          " terméknek van Cardmarket-referenciája; " <>
          "közülük " <>
          Format.number(above) <>
          " drágább nála, " <>
          Format.number(doubled) <> " pedig legalább kétszer annyi."
      end

    comparison <>
      " A referencia a Cardmarket Price Trend euróban megadott értéke, a mai " <>
      "árfolyamon forintra váltva; a bolti ár a bolt saját ára, szállítás nélkül."
  end

  defp double_clause(count, doubled) when count == doubled, do: "; legalább kétszer annyi."
  defp double_clause(_count, _doubled), do: "."
end
