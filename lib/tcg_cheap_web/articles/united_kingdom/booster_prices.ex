defmodule TcgCheapWeb.Articles.UnitedKingdom.BoosterPrices do
  @moduledoc """
  The United Kingdom: "How much does a Pokémon booster cost?" - the cheapest
  loose booster of each set in a shop of the market, at its item price without
  delivery, and the newest set's packaging with the boosters it holds and what
  it works out at per booster.

  Every price, shop and count comes at render time from
  `TcgCheap.Sealed.BoosterGuide.guide/1`, the read the guide's booster price
  page uses, so the article and the product page print one figure. A UK shop's
  price is its item price: delivery and the free-delivery threshold stand on
  the shops page and are never added here. The article keeps one basis
  throughout and prints no range across two.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "how-much-does-a-pokemon-booster-cost"

  @impl true
  def title(_data), do: "How much does a Pokémon booster cost?"

  @impl true
  def description(%{cheapest_domestic: %{price: price, shop: shop}} = data) do
    "The cheapest loose booster of #{set_scope(data.rows)} is " <>
      "#{Format.price(price)} at #{Shops.name(shop)}, without delivery. Every set's " <>
      "price is in the table."
  end

  def description(%{cheapest_abroad: %{price: price, shop: shop}}) do
    "The loose boosters of the newest sets we price are at shops abroad today: " <>
      "from #{Format.price(price)} at #{Shops.name(shop)}, with delivery to the UK. " <>
      "Every set's price is in the table."
  end

  def description(_no_offers) do
    "No shop we check has a loose booster in stock today. The other price pages " <>
      "are linked below."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    latest = latest_packaging(region, page.latest)

    %{
      today: page.today,
      cheapest_domestic: page.cheapest_domestic,
      cheapest_abroad: page.cheapest_abroad,
      rows: rows(region, page.boosters),
      packaging: latest,
      any_per_pack: Enum.any?(latest.rows, & &1.per_pack),
      products_path: Paths.products(sort: :asc),
      shops_path: Paths.page_path(region, :shops),
      sets_path: sets_path(region),
      gift_path: Paths.page_path(region, {:article, :gift_guide}),
      expensive_path: Paths.page_path(region, {:article, :expensive_cards})
    }
  end

  defp sets_path(region) do
    case Paths.page_path(region, :shops) do
      nil -> nil
      path -> path <> "#sety"
    end
  end

  # One loose booster per set, both bases kept apart.
  defp rows(region, summaries) do
    summaries
    |> Enum.map(fn summary ->
      %{
        name: summary.product.name,
        path: Paths.page_path(region, {:product, summary.product.slug}),
        domestic: summary.domestic,
        abroad: summary.abroad
      }
    end)
    |> Enum.filter(&(&1.domestic || &1.abroad))
  end

  # The newest set's packaging, with the boosters each product holds.
  defp latest_packaging(region, %{set: set, products: products}) do
    rows = Enum.map(products, &pack_row(region, &1))

    %{
      set: set,
      rows: rows,
      with_abroad: Enum.any?(rows, & &1.abroad)
    }
  end

  defp latest_packaging(_region, _no_latest), do: %{set: nil, rows: [], with_abroad: false}

  defp pack_row(region, product) do
    %{
      name: product.product.name,
      path: Paths.page_path(region, {:product, product.product.slug}),
      domestic: product.domestic,
      abroad: product.abroad,
      packs: product.boosters,
      per_pack: per_pack(product)
    }
  end

  # A per-booster figure is printed only when the domestic offer is the
  # product's cheapest, so every figure in the domestic table divides the price
  # the row prints. Decimals are compared by value: 5.0 and 5.00 differ as
  # structs, and the offers come from two different reads.
  defp per_pack(%{domestic: %{price: price}, cheapest: cheapest} = product) do
    if Decimal.eq?(price, cheapest), do: product.cheapest_per_pack
  end

  defp per_pack(_product), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      rows_section(data),
      packaging_section(data),
      reading_section(data)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{
         cheapest_domestic: %{price: price, shop: shop, product: product},
         cheapest_abroad: abroad,
         rows: rows
       }) do
    "The cheapest loose booster of #{set_scope(rows)} is the " <>
      "#{product.name}: " <>
      "#{Format.price(price)} at #{Shops.name(shop)}, without delivery." <>
      abroad_sentence(abroad)
  end

  defp lead(%{
         cheapest_domestic: nil,
         cheapest_abroad: %{price: price, shop: shop, product: product},
         rows: rows
       }) do
    "Today the loose boosters of #{set_scope(rows)} are all at shops abroad: the " <>
      "cheapest is the #{product.name}, #{Format.price(price)} at " <>
      "#{Shops.name(shop)}" <>
      origin(shop) <> ", with delivery to the UK."
  end

  defp lead(_no_offers) do
    "Today no shop we check has a loose booster in stock. When stock returns, the " <>
      "price is here."
  end

  # The sets the page reads: the newest with a loose booster in stock, as many
  # as that read returns (BoosterGuide.prices/2 caps it, it is not typed here).
  defp set_scope([_one]), do: "the newest set with one in stock"
  defp set_scope(rows), do: "the #{Format.number(length(rows))} newest sets with one in stock"

  defp abroad_sentence(nil), do: ""

  defp abroad_sentence(%{price: price, shop: shop}) do
    " From abroad, with delivery to the UK: #{Format.price(price)} at " <>
      "#{Shops.name(shop)}#{origin(shop)}."
  end

  defp origin(shop) do
    case Format.ships_from(shop) do
      nil -> ""
      phrase -> ", " <> phrase
    end
  end

  defp rows_section(%{rows: []}), do: []

  defp rows_section(%{rows: rows}) do
    abroad = Enum.filter(rows, & &1.abroad)

    [
      {:h2, "What a loose booster costs per set"},
      {:p,
       "Per set, the lowest price in a UK shop without delivery. One row is one " <>
         "booster, not a box." <> abroad_intro(abroad)},
      {:table, ["Set and shop", "Price"],
       Enum.map(rows, fn row ->
         [set_and_shop(row), price_cell(row.domestic)]
       end)},
      abroad_rows(abroad),
      {:note,
       "A UK price is the item price without delivery; the shop's delivery and its " <>
         "free-delivery threshold are on the shops page."}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp abroad_intro([]), do: ""

  defp abroad_intro(_rows) do
    " The second table prices a shop abroad with its delivery to the UK."
  end

  defp set_and_shop(%{domestic: nil, name: name, path: path}), do: label(name, path)

  defp set_and_shop(%{domestic: %{shop: shop}, name: name, path: path}),
    do: label(name, path) <> ", " <> Shops.name(shop)

  defp price_cell(nil), do: "no offer"
  defp price_cell(%{price: price}), do: Format.price(price)

  defp abroad_rows([]), do: []

  defp abroad_rows(rows) do
    [
      {:p, "**From a shop abroad, with delivery to the UK**"},
      {:table, ["Set and shop abroad", "Price with delivery"],
       Enum.map(rows, fn row ->
         [
           label(row.name, row.path) <>
             ", " <> Shops.name(row.abroad.shop) <> country_suffix(row.abroad.shop),
           Format.price(row.abroad.price)
         ]
       end)}
    ]
  end

  defp country_suffix(shop) do
    case Format.ships_from(shop) do
      nil -> ""
      phrase -> ", " <> phrase
    end
  end

  defp packaging_section(%{packaging: %{rows: []}}), do: []

  defp packaging_section(%{packaging: packaging}) do
    [
      {:h2, "What the packaging of the newest set costs"},
      latest_sentence(packaging.set),
      domestic_packaging(packaging.rows),
      abroad_packaging(packaging.rows),
      per_pack_note(packaging.rows),
      lowest_per_pack(packaging.rows)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp latest_sentence(nil), do: nil

  defp latest_sentence(set) do
    {:p, "From the newest set, #{set}, these products are in stock today."}
  end

  defp domestic_packaging(rows) do
    rows = Enum.filter(rows, & &1.domestic)
    if rows == [], do: [], else: domestic_table(rows)
  end

  defp domestic_table(rows) do
    [
      {:p, "**In UK shops, without delivery**"},
      {:table, ["Product and shop", "Price"],
       Enum.map(rows, fn row ->
         [
           label(product_label(row), row.path) <> ", " <> Shops.name(row.domestic.shop),
           Format.price(row.domestic.price)
         ]
       end)}
    ]
  end

  # The boosters the catalogue records and, where the row prints the cheapest
  # offer, the price per booster, both beside the product's name. One booster
  # needs no note.
  defp product_label(%{packs: packs, per_pack: per_pack, name: name})
       when is_integer(packs) and packs > 1,
       do: "#{name} (#{Format.boosters(packs)}#{per_pack_suffix(per_pack)})"

  defp product_label(%{name: name}), do: name

  defp per_pack_suffix(%Decimal{} = value),
    do: ", " <> Format.price(value) <> " per booster"

  defp per_pack_suffix(nil), do: ""

  defp abroad_packaging(rows) do
    rows = Enum.filter(rows, & &1.abroad)
    if rows == [], do: [], else: abroad_table(rows)
  end

  defp abroad_table(rows) do
    [
      {:p, "**From abroad, with delivery to the UK**"},
      {:table, ["Product and shop abroad", "Price with delivery"],
       Enum.map(rows, fn row ->
         [
           label(product_label(row), row.path) <>
             ", " <> Shops.name(row.abroad.shop) <> country_suffix(row.abroad.shop),
           Format.price(row.abroad.price)
         ]
       end)}
    ]
  end

  # The per-booster figure divides the product's own price by the boosters its
  # contents record; with an unknown count the cell stays empty.
  defp per_pack_note(rows) do
    if Enum.any?(rows, &(&1.per_pack != nil)) do
      {:p,
       "A price per booster is the price in the table divided by the boosters the " <>
         "catalogue records inside the product. A product whose count it does not " <>
         "record has no figure rather than an estimated one."}
    end
  end

  # The page's lowest per-booster figure, named with its product, when the
  # data has one.
  defp lowest_per_pack(rows) do
    case rows
         |> Enum.filter(&(&1.per_pack && &1.packs != 1))
         |> Enum.min_by(& &1.per_pack, Decimal, fn -> nil end) do
      nil ->
        nil

      row ->
        {:p,
         "The lowest figure per booster for a product holding more than one is " <>
           "#{Format.price(row.per_pack)} for the #{row.name}."}
    end
  end

  defp reading_section(data) do
    [
      {:h2, "How to read these prices"},
      {:p,
       "A UK shop's price is the item price: delivery is not inside it. Each shop's " <>
         "delivery charge and the threshold above which delivery is free are on the " <>
         link_or_text("shops page", data.shops_path) <> "."},
      {:p,
       "The guide's own shops page says: **We check prices and stock once a day on " <>
         "the shops' pages. We record delivery terms by hand, so they may be out of " <>
         "date.** The prices are in pounds, as the shop shows them."},
      sets_block(data),
      products_block(data),
      more_block(data)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp sets_block(%{sets_path: path}) when is_binary(path) do
    {:p,
     "The " <>
       ArticleText.link("Sets in the shops", path) <>
       " table on the shops page covers the newest sets whose booster our shops had " <>
       "or have, and prices each at the cheapest booster offer: at home without " <>
       "delivery, from abroad with delivery."}
  end

  defp sets_block(_no_path), do: nil

  defp products_block(%{products_path: path}) when is_binary(path) do
    {:p,
     "Every sealed product in stock is in the " <>
       ArticleText.link("products list", path) <>
       ", cheapest first; each product's own page lists the shops' offers with the " <>
       "delivery beside them."}
  end

  defp products_block(_no_path), do: nil

  defp more_block(data) do
    parts = [gift_part(data), expensive_part(data)] |> Enum.reject(&is_nil/1)

    case parts do
      [] -> nil
      parts -> {:p, Enum.join(parts, " ")}
    end
  end

  defp gift_part(%{gift_path: path}) when is_binary(path) do
    "A budget for a present and what it buys today is in " <>
      ArticleText.link("what to buy for a child", path) <> "."
  end

  defp gift_part(_no_path), do: nil

  defp expensive_part(%{expensive_path: path}) when is_binary(path) do
    "The dearest products and cards in stock are in " <>
      ArticleText.link("the most expensive list", path) <> "."
  end

  defp expensive_part(_no_path), do: nil

  defp label(text, path) when is_binary(path), do: ArticleText.link(text, path)
  defp label(text, _no_path), do: text

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
