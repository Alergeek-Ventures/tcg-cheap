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
  accessories the shop also files there are not read. A product whose permalink
  slug holds one of the shop's `excluded_title_phrases` is left out as well,
  as the Store API reader leaves it out.

  A `variation` row belongs to its `variable` parent and is never an offer of
  its own. A variable product is read only when all its variations cost the same
  as each other and as the product itself
  (`TcgCheap.Sealed.ShopFeed.WooCommerce` states why a price range cannot be
  the titled item's price).

  A product's price is its `price`, the amount the shop charges today, as the
  Store API reader takes its `price`; a row without one is malformed. Its stock
  is `stock_status`: `instock` is in stock, `outofstock` and `onbackorder` are
  not, and any other value makes the row malformed. A row the shop marks not
  `purchasable` stays an offer, out of stock, as the Store API reader keeps it.
  A title or category naming a pre-order is a pre-order, not in stock. EANs come
  from `sku`, images from `image`.

  A row that is malformed makes the fetch fail when more than a tenth of the
  rows read are (`@max_invalid_share`); fewer are skipped and counted in a
  warning, as every reader does.

  The export is a static file the shop rewrites when a product changes, so a
  file older than `@max_age_days` is a generator that stopped: the fetch fails
  and the shop's offers age out instead of being re-stamped from it for ever. A
  missing or unreadable `Last-Modified` fails the fetch too. See
  `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Ean, Matcher, Shop, ShopFeed}

  # The shop rewrites the export when a product changes; quiet weeks are normal,
  # a fortnight without a rewrite is not. Past it the file is a generator that
  # died, and letting the fetch succeed would keep its prices current for ever.
  @max_age_days 14

  # No reader has a limit on invalid rows: each skips them and warns. Here a
  # changed export (a renamed field, a new stock vocabulary) makes every row
  # invalid at once, and a fetch that stored them all as out of stock would hide
  # the shop; a handful of bad rows stays a warning, a tenth of the rows read
  # fails the fetch.
  @max_invalid_share 0.1

  @months ~w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, response} <- ShopFeed.get(shop, shop.feed_path, [], req_options),
         :ok <- fresh(response),
         {:ok, products} <- products(response) do
      variants = uniform_variants(products)
      results = Enum.map(products, &normalize(shop, variants, &1))
      invalid = Enum.count(results, &(&1 == :invalid))
      read = Enum.count(results, &(&1 != :ignore))

      if invalid > read * @max_invalid_share,
        do: {:error, {:malformed_rows, invalid, read}},
        else: {:ok, ShopFeed.offers(shop, results, & &1)}
    end
  end

  # The file only moves its Last-Modified when the shop rewrites it, so an old
  # one is not a quiet shop but a generator that stopped.
  defp fresh(response) do
    case Req.Response.get_header(response, "last-modified") do
      [value | _] -> fresh_date(value)
      [] -> {:error, :missing_last_modified}
    end
  end

  defp fresh_date(value) do
    case last_modified(value) do
      {:ok, date} ->
        if Date.diff(Date.utc_today(), date) > @max_age_days,
          do: {:error, {:stale_feed, date}},
          else: :ok

      :error ->
        {:error, {:unreadable_last_modified, value}}
    end
  end

  # The IMF-fixdate form of HTTP dates ("Thu, 26 Nov 2026 07:31:13 GMT"), which
  # servers send; another form is unreadable rather than guessed.
  defp last_modified(value) do
    case Regex.run(~r/\A\w{3}, (\d{2}) ([A-Z][a-z]{2}) (\d{4}) \d{2}:\d{2}:\d{2} GMT\z/, value) do
      [_, day, month, year] ->
        with month when is_integer(month) <- month_number(month),
             {:ok, date} <- Date.new(String.to_integer(year), month, String.to_integer(day)) do
          {:ok, date}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp month_number(name) do
    case Enum.find_index(@months, &(&1 == name)) do
      nil -> nil
      index -> index + 1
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

  # Per parent, the price all its variations share, compared as a number ("20"
  # and "20.00" are the same price). A variation with an unreadable price leaves
  # its parent unreadable, and so does a variable product whose variations the
  # export leaves out.
  defp uniform_variants(products) do
    products
    |> Enum.filter(&(&1["type"] == "variation"))
    |> Enum.group_by(& &1["parent_id"])
    |> Map.new(fn {parent_id, variations} -> {parent_id, common_price(variations)} end)
  end

  defp common_price([first | rest]) do
    with {:ok, price} <- ShopFeed.decimal_price(first["price"]),
         true <- Enum.all?(rest, &same_price?(&1, price)) do
      {:ok, price}
    else
      _ -> :error
    end
  end

  defp common_price(_none), do: :error

  defp same_price?(variation, price) do
    case ShopFeed.decimal_price(variation["price"]) do
      {:ok, other} -> Decimal.equal?(price, other)
      :error -> false
    end
  end

  defp normalize(shop, variants, %{"type" => type} = product)
       when type in ["simple", "variable"] do
    with {:ok, title} <- ShopFeed.title(product["name"]),
         {:ok, uri} <- product_url(shop, product["permalink"]),
         true <- sealed_path?(shop, uri.path) || :ignore,
         true <- Matcher.sealed_title?(title) || :ignore,
         true <- not ShopFeed.excluded_slug?(shop, uri.path) || :ignore,
         {:ok, price} <- price(shop, product),
         true <- uniform_variants?(variants, type, product, price) || :ignore,
         {:ok, offer} <- offer(shop, product, uri, title, price) do
      {:ok, [offer]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(_shop, _variants, _product), do: :ignore

  defp uniform_variants?(_variants, "simple", _product, _price), do: true

  defp uniform_variants?(variants, "variable", product, price) do
    case Map.get(variants, product["id"], :error) do
      {:ok, common} -> Decimal.equal?(price, common)
      :error -> false
    end
  end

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

  defp offer(shop, product, uri, title, price) do
    with {:ok, id} <- product_id(product["id"]),
         {:ok, in_stock} <- stock(product) do
      preorder = preorder?(product, title)

      {:ok,
       %{
         shop_product_id: id,
         title: title,
         url: URI.to_string(uri),
         image_url: ShopFeed.image_url(product["image"], ShopFeed.image_hosts(shop)),
         ean: Ean.normalize(product["sku"]),
         price: price,
         in_stock: in_stock and product["purchasable"] == true and not preorder,
         preorder: preorder
       }}
    end
  end

  # `price` is the active price, what the shop charges today (the Store API
  # reader takes its `price` for the same reason): `sale_price` may hold a sale
  # scheduled for later, and `regular_price` may sit below the active price, so
  # neither is read.
  defp price(shop, product) do
    with true <- product["currency"] == shop.currency,
         {:ok, price} <- ShopFeed.decimal_price(product["price"]) do
      ShopFeed.price(price)
    else
      _ -> :error
    end
  end

  # The vocabulary WooCommerce writes, and only it: an unknown value is a
  # changed export, not an out-of-stock product, so the row is malformed.
  defp stock(%{"stock_status" => "instock"}), do: {:ok, true}

  defp stock(%{"stock_status" => status}) when status in ["outofstock", "onbackorder"],
    do: {:ok, false}

  defp stock(_product), do: :error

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
