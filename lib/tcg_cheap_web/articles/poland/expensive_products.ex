defmodule TcgCheapWeb.Articles.Poland.ExpensiveProducts do
  @moduledoc """
  Poland's "Najdroższe produkty Pokémon z najtańszą ofertą w Polsce": the dearest
  English sealed products the tracked Polish shops have in stock today, each
  with its Cardmarket reference, and what the gap between the two prices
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
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # Ten rows are shown; the ranking is read deeper, because a shop abroad can
  # stand among them and the list is about Polish shops.
  @shown 10
  @scanned 100

  # The tiles show the dearest products whose packaging photo is stored: four
  # make a full row on a phone. The list above them keeps its own order; a
  # product whose shop publishes no photo is shown in it, not as a blank tile.
  @tiles 4

  # Rows the tiles look at for a photo, deepest first, so the row is found
  # without loading a photo for every product of the ranking.
  @picture_scan 40

  # From three times the Cardmarket reference up the gap is the reader's main
  # warning. Below it the two prices are close enough that the multiple would
  # overstate the difference.
  @gap_multiple 3

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :expensive_products

  @impl true
  def slug, do: "najdrozsze-produkty-pokemon"

  @impl true
  def title(_data), do: "Najdroższe produkty Pokémon z najtańszą ofertą w Polsce"

  @impl true
  def description(nil), do: fallback_description()

  def description(%{top: %{} = top}) do
    reference = description_reference(top.reference)

    clip(
      "Najdroższy angielski zapieczętowany produkt to dziś " <>
        description_name(top.name) <>
        " za " <> Format.price(top.price) <> " w sklepie " <> top.shop <> reference <> ".",
      "Najdroższy angielski zapieczętowany produkt to dziś " <>
        description_name(top.name) <> " za " <> Format.price(top.price) <> reference <> "."
    )
  end

  def description(_no_products), do: fallback_description()

  # The shop is a detail: the answer keeps the product and its price, and only
  # a price too long for the rule gives way to the page's answer.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> fallback_description()
    end
  end

  defp fallback_description do
    "Najdroższe zapieczętowane produkty Pokémon, których najtańsza oferta jest " <>
      "w polskim sklepie, każdy z referencją Cardmarket i wyjaśnieniem różnicy w cenie."
  end

  # A long name is clipped so the answer keeps the shop it names.
  defp description_name(name) do
    if String.length(name) <= 40, do: name, else: String.slice(name, 0, 39) <> "…"
  end

  defp description_reference(nil), do: ""

  defp description_reference(reference),
    do: "; referencja Cardmarket " <> Format.price(reference)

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
      tracked: directory.shops |> Rows.read_shops(:sealed) |> length(),
      live: Enum.count(directory.shops, &(&1.sealed.in_stock > 0)),
      busiest: busiest(directory.shops),
      elsewhere: elsewhere(ranking.products, domestic),
      tiles: picture_tiles(region, ranking.products, domestic),
      products_path: Paths.page_path(region, :products)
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
    do: Decimal.gte?(price, Decimal.mult(reference, 2))

  defp busiest(shops) do
    shops
    |> Enum.filter(&(&1.sealed.in_stock > 0))
    |> Enum.max_by(& &1.sealed.in_stock, fn -> nil end)
    |> case do
      nil -> nil
      shop -> %{name: shop.name, products: shop.sealed.in_stock}
    end
  end

  # The dearest item at another tracked Polish shop, so a list that one shop
  # fills still shows what the rest of the market has at the top.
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
  def cover(%{rows: rows}) do
    case Enum.find_value(rows, & &1.photo.image) do
      nil -> %{schematic: %{kind: :sealed, description: ""}}
      image -> %{picture: image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(%{top: nil}) do
    [
      {:lead,
       "Dziś żaden angielski zapieczętowany produkt nie ma najtańszej oferty " <>
         "w polskim sklepie, więc nie ma też ceny najdroższego."}
    ]
  end

  def blocks(data) do
    [{:lead, lead(data)}, {:chips, chips(data)}] ++
      shelf_note(data) ++
      [{:products, data.tiles}] ++
      ranking_section(data) ++ reference_section(data)
  end

  # The shelf holds only products whose shop publishes a packaging photo, so on
  # a day when the dearest rows have none it opens on cheaper products. The
  # sentence says what the row is before the reader compares it with the lead.
  defp shelf_note(%{tiles: []}), do: []

  defp shelf_note(_data) do
    [
      {:p,
       "Na zdjęciach są najdroższe produkty na stanie, które mają zdjęcie " <>
         "opakowania; pełna lista jest w tabeli poniżej."}
    ]
  end

  defp lead(%{top: top}) do
    "Najdroższy angielski zapieczętowany produkt, którego najtańsza oferta jest " <>
      "w polskim sklepie, to dziś " <>
      top.name <>
      " za " <>
      Format.price(top.price) <>
      ", w sklepie " <>
      top.shop <>
      top_reference(top) <> "."
  end

  defp top_reference(%{reference: nil}) do
    "; do tego produktu nie ma dziś referencji Cardmarket"
  end

  defp top_reference(%{price: price, reference: reference}) do
    "; referencja Cardmarket dla tego samego produktu to " <>
      Format.price(reference) <> gap_sentence(price, reference)
  end

  defp gap_sentence(price, reference) do
    case multiple(price, reference) do
      n when is_integer(n) and n >= @gap_multiple ->
        ", a cena sklepu to około " <> Format.number(n) <> " razy więcej"

      _close ->
        ""
    end
  end

  defp multiple(price, reference) do
    if Decimal.gt?(reference, 0) do
      price |> Decimal.div(reference) |> Decimal.round(0) |> Decimal.to_integer()
    end
  end

  defp chips(%{top: top, rows: rows, tracked: tracked, live: live}) do
    [
      %{
        label: "Najdroższy produkt",
        value: Format.price(top.price),
        caption: top.name,
        detail: top.shop
      },
      %{
        label: "Referencja Cardmarket",
        value: top.reference && Format.price(top.reference),
        caption: "dla tego samego produktu",
        detail: nil
      },
      %{
        label: "Na liście",
        value: Format.number(length(rows)),
        caption:
          plural(length(rows), [
            "produkt na stanie",
            "produkty na stanie",
            "produktów na stanie"
          ]),
        detail: nil
      },
      %{
        label: "Sklepy z towarem",
        value: Format.number(live) <> " / " <> Format.number(tracked),
        caption: "polskich sklepów z produktami sealed",
        detail: nil
      }
    ]
    |> Enum.reject(&is_nil(&1[:value]))
  end

  # The first rows' packaging photos, so the page opens on pictures as the
  # guide's other pages do.
  defp picture_tiles(region, products, domestic) do
    products
    |> Enum.filter(&MapSet.member?(domestic, &1.shop))
    |> Enum.take(@picture_scan)
    |> Enum.map(&{&1, photo(&1.product)})
    |> Enum.filter(fn {_product, photo} -> photo.image end)
    |> Enum.take(@tiles)
    |> Enum.map(fn {product, photo} ->
      Map.merge(photo, %{
        name: product.name,
        price: Format.price(product.price),
        note: product.shop_name <> " · " <> OfferComponents.bare_price_note(product),
        path: Paths.page_path(region, {:product, product.slug})
      })
    end)
  end

  defp ranking_section(data) do
    [
      {:h2, "Najdroższe produkty dziś"},
      {:p, scope_sentence()},
      {:table, ["Produkt", "W sklepie", "Cardmarket"], table_rows(data.rows), :figures},
      {:p, shops_sentence(data)}
    ]
  end

  # The scope the ranking leaves out, named so the list cannot be read as the
  # products list's own order: a multi-box case is one listing whose boxes are
  # the products a buyer compares.
  defp scope_sentence do
    "Ranking obejmuje angielskie zapieczętowane produkty, których najniższa oferta " <>
      "jest dziś w polskim sklepie, i porównuje je po cenie tej oferty bez " <>
      "dostawy; kartony zbiorcze (case) nie są na liście."
  end

  # The product on its own line, then its two figures: the shop's offer price
  # and the Cardmarket reference, each under its column's name on a phone.
  defp table_rows(rows) do
    Enum.map(rows, fn row ->
      [
        ArticleText.link(row.name, row.path),
        Format.price(row.price),
        reference_cell(row.reference)
      ]
    end)
  end

  # A product with no Cardmarket reference keeps the cell's shape with a dash,
  # so the column does not shift.
  defp reference_cell(nil), do: "–"
  defp reference_cell(reference), do: Format.price(reference)

  # One row is one product, so the sentence counts products; a single row reads
  # wrong behind "1 produkt", so it gets a sentence of its own.
  defp shops_sentence(data) do
    names = data.rows |> Enum.map(& &1.shop) |> Enum.uniq()
    count = length(data.rows)

    case names do
      [name] when count == 1 ->
        "Na liście jest jeden produkt i pochodzi ze sklepu " <>
          name <> elsewhere_sentence(data.elsewhere) <> "."

      [name] ->
        "Wszystkie " <>
          Format.number(count) <>
          " " <>
          plural(count, ["produkt", "produkty", "produktów"]) <>
          " na liście " <>
          comes(count) <>
          " z jednego sklepu: " <>
          name <> elsewhere_sentence(data.elsewhere) <> "."

      names ->
        Format.number(count) <>
          " " <>
          plural(count, ["produkt", "produkty", "produktów"]) <>
          " na liście " <>
          comes(count) <>
          " z " <>
          shops_count(length(names)) <> " sklepów: " <> Enum.join(names, ", ") <> "."
    end
  end

  defp comes(count), do: plural(count, ["pochodzi", "pochodzą", "pochodzi"])

  defp shops_count(2), do: "dwóch"
  defp shops_count(3), do: "trzech"
  defp shops_count(4), do: "czterech"
  defp shops_count(count), do: Format.number(count)

  defp elsewhere_sentence(nil), do: ""

  defp elsewhere_sentence(%{name: name, shop: shop, price: price}) do
    ". Najdroższy produkt w innym polskim sklepie to dziś " <>
      name <> " za " <> Format.price(price) <> " w sklepie " <> shop
  end

  defp reference_section(data) do
    [
      {:h2, "Cena w sklepie a referencja Cardmarket"},
      {:p, reference_sentence(data)}
    ]
  end

  defp reference_sentence(%{with_reference: 0}) do
    "Żaden produkt na liście nie ma dziś referencji Cardmarket, więc widać tylko " <>
      "cenę sklepu, bez dostawy."
  end

  defp reference_sentence(%{with_reference: 1, above: 1, doubled: 1}) do
    "Na liście tylko jeden produkt ma referencję Cardmarket i jest od niej co " <>
      "najmniej dwa razy droższy."
  end

  defp reference_sentence(%{with_reference: 1, above: 1}) do
    "Na liście tylko jeden produkt ma referencję Cardmarket i jest od niej droższy."
  end

  defp reference_sentence(%{with_reference: 1}) do
    "Na liście tylko jeden produkt ma referencję Cardmarket, ale nie jest od niej " <>
      "droższy."
  end

  defp reference_sentence(data) do
    "Referencja Cardmarket jest dla " <>
      of_products(data.with_reference) <>
      " z listy: " <>
      above_part(data.above) <>
      double_part(data.doubled) <>
      ". Referencja to cena Cardmarket w euro, przeliczona na złote po ostatnim " <>
      "kursie NBP; cena sklepu to jego własna cena bez dostawy."
  end

  # After "dla" and "z" the noun is in the genitive, which Polish writes in the
  # singular for one and the plural for every other count.
  defp of_products(1), do: "jednego produktu"
  defp of_products(count), do: Format.number(count) <> " produktów"

  defp above_part(0), do: "żaden nie jest od niej droższy"
  defp above_part(1), do: "jeden z nich jest od niej droższy"

  defp above_part(count) do
    Format.number(count) <>
      " z nich " <>
      plural(count, ["jest droższy", "są droższe", "jest droższych"]) <> " od niej"
  end

  defp double_part(0), do: ""

  defp double_part(1) do
    ", w tym jeden kosztuje co najmniej dwa razy więcej niż referencja"
  end

  defp double_part(count) do
    ", w tym " <>
      Format.number(count) <>
      " " <>
      plural(count, ["kosztuje", "kosztują", "kosztuje"]) <>
      " co najmniej dwa razy więcej niż referencja"
  end

  defp plural(count, forms), do: ArticleText.plural(count, forms)
end
