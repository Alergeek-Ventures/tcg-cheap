defmodule TcgCheapWeb.Articles.Portugal.BoosterPrices do
  @moduledoc """
  Portugal's "Quanto custa um booster Pokémon?": the cheapest booster a
  Portuguese shop has today (its item price, with no delivery), else the
  cheapest one abroad with the delivery its total already includes, and the
  newest set's formats beside each other.

  Every figure comes from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, the same cached read the booster page uses, so the article
  and the product page price the same offer: each row prints the price that
  page headlines — the delivered total for a shop abroad, the item price for a
  Portuguese shop — with the item price beside the shop for a shop abroad, and
  never a delivery figure it worked out itself. Which side a shop is on comes from
  `TcgCheap.Sealed.Shops.domestic?/2`, and its country from the country module
  the product page names it with.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @format_kinds [:booster, :blister, :booster_bundle, :elite_trainer_box, :booster_box]

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "quanto-custa-um-booster-pokemon"

  @impl true
  def title(_data), do: "Quanto custa um booster Pokémon?"

  @impl true
  def description(nil) do
    "Quanto custa um booster Pokémon em Portugal: a oferta mais baixa por " <>
      "expansão e o preço de cada formato da expansão mais recente."
  end

  def description(%{domestic: %{name: name, shop: shop, price: price}}) do
    "O booster mais barato numa loja portuguesa é o #{name}: #{Format.price(price)} " <>
      "em #{shop}, sem portes. Preços por expansão e por formato."
  end

  def description(%{cheapest: %{product: product, verdict: verdict}}) do
    "O booster mais barato para Portugal é o #{product.name}: " <>
      "#{Format.price(verdict.cheapest.price)} com o envio incluído. Preços por expansão e " <>
      "por formato."
  end

  def description(_no_offers) do
    "Quanto custa um booster Pokémon em Portugal: a oferta mais baixa por " <>
      "expansão e o preço de cada formato da expansão mais recente."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's stock, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    sets = Enum.map(page.boosters, &set_row(region, &1))
    formats = formats(page, region)

    %{
      today: page.today,
      cheapest: page.cheapest,
      domestic: domestic_cheapest(page.boosters, region),
      abroad: abroad_cheapest(page.boosters, region),
      sets: sets,
      newest: page.latest && page.latest.set,
      formats: formats,
      domestic_rows?: Enum.any?(sets ++ formats, & &1.domestic?),
      products_path: Paths.page_path(region, :products)
    }
  end

  # One expansion's lowest in-stock offer, whichever side of the border its
  # shop is on: the item price, and the delivered total where there is one.
  defp set_row(region, summary) do
    row(region, summary.verdict.cheapest, %{
      name: summary.product.set_name,
      path: Paths.page_path(region, {:product, summary.product.slug})
    })
  end

  # The newest set's products in stock, one row per format, boxes last. A row
  # with no recorded booster count has no price per pack, so it prints none.
  defp formats(%{latest: %{products: products}}, region) do
    products
    |> Enum.filter(&(&1.product.kind in @format_kinds))
    |> Enum.sort_by(
      &{Enum.find_index(@format_kinds, fn kind -> kind == &1.product.kind end),
       Decimal.to_float(&1.cheapest)}
    )
    |> Enum.map(fn summary ->
      row(region, summary.verdict.cheapest, %{
        name: format_name(summary.product),
        kind: summary.product.kind,
        path: Paths.page_path(region, {:product, summary.product.slug}),
        per_pack: summary.cheapest_per_pack
      })
    end)
  end

  defp formats(_no_latest_set, _region), do: []

  defp row(region, offer, row) do
    domestic? = Shops.domestic?(offer.shop, region.market)

    Map.merge(row, %{
      shop: Shops.name(offer.shop),
      origin: not domestic? && origin(offer.shop),
      item_price: offer.item_price,
      delivered_price: offer.price,
      domestic?: domestic?
    })
  end

  # The cheapest offer a Portuguese shop has, across every expansion.
  defp domestic_cheapest(boosters, region) do
    boosters
    |> Enum.flat_map(fn summary ->
      for offer <- summary.verdict.shop_prices,
          Shops.domestic?(offer.shop, region.market) do
        %{name: summary.product.name, shop: Shops.name(offer.shop), price: offer.price}
      end
    end)
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  # The cheapest offer from a shop abroad, across every expansion.
  defp abroad_cheapest(boosters, region) do
    boosters
    |> Enum.flat_map(fn summary ->
      for offer <- summary.verdict.shop_prices,
          not Shops.domestic?(offer.shop, region.market) do
        %{
          name: summary.product.name,
          shop: Shops.name(offer.shop),
          origin: origin(offer.shop),
          price: offer.price
        }
      end
    end)
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  # The phrase the product page prints for where a shop ships from, with the
  # price it stands beside: "com envio da Polónia"; nil when the shop or its
  # country is unknown.
  defp origin(shop_key) do
    with {:ok, shop} <- Shops.fetch(shop_key),
         country when is_binary(country) <- shop.country,
         {:ok, module} <- Countries.fetch(country) do
      module.delivered_from()
    else
      _unknown -> nil
    end
  end

  defp format_name(product) do
    product.name
    |> String.replace_prefix(product.set_name <> ": ", "")
    |> String.replace_prefix(product.set_name <> " ", "")
  end

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead,
       "Hoje não há boosters em stock para Portugal. Os preços voltam quando as " <>
         "lojas tiverem stock."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p,
       "O «Preço» é o que a página do produto mostra. Numa loja estrangeira já inclui o " <>
         "envio para Portugal, sem nada a somar, e o valor depois do nome da loja é o do " <>
         "produto sem envio; numa loja portuguesa é o preço do produto, sem portes. Só " <>
         "entram boosters em inglês."},
      {:h2, "A oferta mais baixa por expansão"},
      {:p,
       "As expansões mais recentes com booster em stock, cada uma pela oferta mais baixa. " <>
         "A primeira coluna diz a expansão, a loja, o país de onde envia e, numa loja " <>
         "estrangeira, o preço sem envio; a segunda é o preço que a página do produto " <>
         "mostra."},
      {:table, ["Expansão e loja", "Preço"], set_rows(data)},
      domestic_note(data),
      formats_section(data),
      {:p, "Só contam ofertas em stock. Uma pré-venda não conta como stock."},
      {:p,
       "Todas as expansões e as ofertas de cada loja estão no " <>
         ArticleText.link("catálogo de produtos", data.products_path) <> "."}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer names a Portuguese shop when one has stock, then the cheapest
  # shop abroad as the second, labelled figure.
  defp lead(%{domestic: %{name: name, shop: shop, price: price}} = data) do
    "Hoje o booster mais barato numa loja portuguesa é o #{name}: " <>
      "#{Format.price(price)} em #{shop}, sem portes." <> abroad_sentence(data)
  end

  defp lead(%{cheapest: %{product: product, verdict: verdict}} = data) do
    offer = verdict.cheapest

    "Hoje, nas expansões mais recentes que lemos, nenhuma loja portuguesa tem um booster " <>
      "em inglês em stock. " <>
      "O mais barato é o #{product.name} #{shop_where(data.abroad)}: " <>
      "#{Format.price(offer.price)} com o envio incluído, dos quais " <>
      "#{Format.price(offer.item_price)} são o booster."
  end

  defp abroad_sentence(%{abroad: nil}), do: ""

  defp abroad_sentence(%{abroad: %{name: name, price: price} = abroad}) do
    " No estrangeiro, a oferta mais barata é o #{name} #{shop_where(abroad)}: " <>
      "#{Format.price(price)} com o envio incluído."
  end

  # "em RGFK, uma loja com envio da Polónia", or a plain "em RGFK" when the
  # country is not known.
  defp shop_where(%{shop: shop, origin: nil}), do: "em #{shop}"

  defp shop_where(%{shop: shop, origin: origin}),
    do: "em #{shop}, uma loja #{origin}"

  defp set_rows(data), do: Enum.map(data.sets, &table_row/1)

  defp format_rows(formats), do: Enum.map(formats, &table_row/1)

  defp table_row(row) do
    [
      ArticleText.link(row.name, row.path) <> " — " <> shop_cell(row),
      price_cell(row)
    ]
  end

  # "RGFK, com envio da Polónia — 5,62 € sem envio": the item price stands
  # beside the shop, the page's delivered price in its own column.
  defp shop_cell(%{domestic?: true} = row), do: row.shop

  defp shop_cell(%{origin: nil} = row) do
    row.shop <> " (estrangeira) — " <> Format.price(row.item_price) <> " sem envio"
  end

  defp shop_cell(row) do
    row.shop <> ", " <> row.origin <> " — " <> Format.price(row.item_price) <> " sem envio"
  end

  # The product page's price: with the delivery for a shop abroad, the item
  # price for a Portuguese shop.
  defp price_cell(%{domestic?: true} = row), do: Format.price(row.item_price)
  defp price_cell(row), do: Format.price(row.delivered_price) <> " com envio"

  # Only when formats exist: without one the heading would open an empty section.
  defp formats_section(%{formats: []}), do: []

  defp formats_section(data) do
    [
      {:h2, "Os outros formatos"},
      formats_intro(data),
      formats_block(data)
    ]
  end

  # A Portuguese shop in the first column has no delivered total: its postage
  # stands apart.
  defp domestic_note(%{domestic_rows?: true}) do
    {:note,
     "Uma loja portuguesa não tem total com envio: o preço não inclui portes, que a loja " <>
       "cobra à parte."}
  end

  defp domestic_note(_no_domestic_rows), do: nil

  defp formats_intro(%{newest: newest}) when is_binary(newest) do
    {:p,
     "A mesma expansão, #{newest}: a oferta mais baixa de cada formato em stock, nas " <>
       "mesmas colunas."}
  end

  defp formats_intro(_no_newest_set), do: nil

  defp formats_block(%{formats: formats}) do
    {:table, ["Formato e loja", "Preço"], format_rows(formats)}
  end
end
