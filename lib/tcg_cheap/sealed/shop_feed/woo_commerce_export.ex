defmodule TcgCheap.Sealed.ShopFeed.WooCommerceExport do
  @moduledoc """
  Reads a shop's published WooCommerce product export: one JSON array of its
  product objects (`products.json` at the shop's `feed_path`), which the shop
  serves for machines.

  The export holds every product of the shop, of every game, with only the
  categories a product is filed in directly (a set name, not the category tree
  the Store API searches): the shop's `sealed_paths` say which of its listing
  paths hold sealed Pokémon products, and a product elsewhere is left out.
  Within them a product counts when its title names a sealed product
  (`TcgCheap.Sealed.Matcher.sealed_title?/1`), so the single cards and
  accessories the shop also files there are not read.

  A `variation` row belongs to its `variable` parent and is never an offer of
  its own. A variable product's price is its cheapest variant's and its stock
  "any variant in stock", so it is read only when all its variations cost the
  same (`TcgCheap.Sealed.ShopFeed.WooCommerce` states why); otherwise the price
  cannot be guaranteed to be the titled item's. A product's price is the lowest
  of its regular, sale and current price — the amount a buyer pays today — in
  the shop's `currency`. Stock is `stock_status` "instock"; a title or
  category naming a pre-order is a pre-order, not in stock. EANs come from
  `sku`, images from `image`. See `TcgCheap.Sealed.ShopFeed` for the shared
  limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Ean, Matcher, Shop, ShopFeed}

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, response} <- ShopFeed.get(shop, shop.feed_path, [], req_options),
         {:ok, products} <- products(response) do
      variants = uniform_variants(products)
      {:ok, ShopFeed.offers(shop, products, &normalize(shop, variants, &1))}
    end
  end

  # The whole document is read at once: a truncated or otherwise malformed
  # export fails the fetch instead of yielding the products before the break.
  defp products(response) do
    with {:ok, products} when is_list(products) <- ShopFeed.decode(response),
         true <- Enum.all?(products, &is_map/1) do
      {:ok, products}
    else
      _ -> {:error, :malformed_response}
    end
  end

  # Per parent, whether all its variations cost the same. A variation with an
  # unreadable price leaves its parent unreadable, and so does a variable
  # product whose variations the export leaves out.
  defp uniform_variants(products) do
    products
    |> Enum.filter(&(&1["type"] == "variation"))
    |> Enum.group_by(& &1["parent_id"])
    |> Map.new(fn {parent_id, variations} ->
      prices = Enum.map(variations, &amount/1)
      {parent_id, Enum.all?(prices) and length(Enum.uniq(prices)) == 1}
    end)
  end

  defp normalize(shop, variants, %{"type" => type} = product)
       when type in ["simple", "variable"] do
    with {:ok, title} <- ShopFeed.title(product["name"]),
         {:ok, uri} <- product_url(shop, product["permalink"]),
         true <- sealed_path?(shop, uri.path) || :ignore,
         true <- Matcher.sealed_title?(title) || :ignore,
         true <- uniform_variants?(variants, type, product) || :ignore,
         {:ok, offer} <- offer(shop, product, uri, title) do
      {:ok, [offer]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(_shop, _variants, _product), do: :ignore

  defp uniform_variants?(_variants, "simple", _product), do: true

  defp uniform_variants?(variants, "variable", product),
    do: Map.get(variants, product["id"]) == true

  # The export gives a product's direct categories only, and a set category
  # says nothing of the game: the listing path in its permalink does.
  defp sealed_path?(%Shop{sealed_paths: paths}, path) when is_list(paths) and is_binary(path),
    do: Enum.any?(paths, &String.starts_with?(path, &1))

  defp sealed_path?(_shop, _path), do: false

  defp product_url(shop, url) do
    with {:ok, uri} <- ShopFeed.https_url(url, [shop.host]),
         true <- is_nil(uri.query) and Regex.match?(shop.product_path, uri.path) do
      {:ok, uri}
    else
      _ -> :error
    end
  end

  defp offer(shop, product, uri, title) do
    with {:ok, id} <- product_id(product["id"]),
         {:ok, price} <- price(shop, product) do
      preorder = preorder?(product, title)

      {:ok,
       %{
         shop_product_id: id,
         title: title,
         url: URI.to_string(uri),
         image_url: ShopFeed.image_url(product["image"], ShopFeed.image_hosts(shop)),
         ean: Ean.normalize(product["sku"]),
         price: price,
         in_stock: product["stock_status"] == "instock" and not preorder,
         preorder: preorder
       }}
    end
  end

  defp price(shop, product) do
    if product["currency"] == shop.currency do
      case amount(product) do
        nil -> :error
        price -> ShopFeed.price(price)
      end
    else
      :error
    end
  end

  # A product's current price is the lowest of its regular, sale and current
  # price: what its page shows a buyer today. A variable product that is read
  # has no regular or sale price of its own, only the current one.
  defp amount(product) do
    product
    |> Map.take(["regular_price", "sale_price", "price"])
    |> Map.values()
    |> Enum.flat_map(fn value ->
      case ShopFeed.decimal_price(value) do
        {:ok, price} -> [price]
        :error -> []
      end
    end)
    |> Enum.min(Decimal, fn -> nil end)
  end

  defp preorder?(product, title) do
    Matcher.preorder_title?(title) or preorder_category?(product["categories"])
  end

  # Shops file a pre-order under a category named for it while the product is
  # still "in stock"; the export gives those names only.
  defp preorder_category?(categories) when is_list(categories),
    do: Enum.any?(categories, &(is_binary(&1) and Matcher.preorder_title?(&1)))

  defp preorder_category?(_categories), do: false

  defp product_id(id) when is_integer(id) and id > 0, do: {:ok, Integer.to_string(id)}
  defp product_id(_id), do: :error
end
