defmodule TcgCheap.Sealed.ShopFeed.MagicMadhouse do
  @moduledoc """
  Reads the sealed Pokémon products of magicmadhouse.co.uk, a BigCommerce
  (Stencil) shop, from the data its category pages embed for the theme's
  product cards: `var BODL = JSON.parse("…")`, a JSON document held as a JSON
  string, whose `categoryProducts` are the page's products. The rendered
  page carries no product card of its own.

  Each of the shop's `listing_paths` is read with `?limit=100&page=N` from
  page 1, 100 products a page. A page past the last one is answered with the
  category shell and an empty `categoryProducts`, which is the end of a
  listing: every page before the last one must hold 100 products and the
  listing must not repeat a product, or the fetch fails. At most `max_pages`
  pages are read (`:too_many_pages`), plus the request that confirms the end.

  A category with no products at all is answered with that same shell on its
  first page; it is read as empty when the document's breadcrumbs end at the
  requested path, and fails the fetch (`:empty_listing`) otherwise or when the
  document itself is missing.

  A product is on sale when the theme prints no `out_of_stock_message`, its
  `stock_level` is above 0 (or null, which is the shop not tracking stock) and
  `show_cart_action` is true; the shop's product pages were checked to disable
  Add to Cart for the products it marks "Out of stock" and to sell every other
  reading. A product marked `pre_order` is an offer not in stock, and one with
  `has_options` is left out like the variable products of the WooCommerce
  readers. The title and price
  are the product's own; the price is `price.with_tax.value` in the shop's
  `currency` (GBP). The image is `image.data`, a CDN URL with a `{:size}`
  placeholder replaced by the 500-pixel size the listing uses. There is no
  EAN. A product whose `Language` custom field names another language is not
  read, and a title naming another edition is left out by the shop's
  `excluded_title_phrases`. Pre-orders apart, the products of the shop's
  English sealed categories are all sealed. See `TcgCheap.Sealed.ShopFeed`
  for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @page_size 100
  @pause_ms 3_000
  @image_host "cdn11.bigcommerce.com"
  @image_size "500x659"
  @bodl ~r/var BODL = JSON\.parse\("((?:[^"\\]|\\.)*)"\);/s

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, @image_host]

  @impl true
  def fetch(%Shop{listing_paths: [_ | _] = paths} = shop, req_options) do
    with {:ok, products} <- HtmlListing.read_paths(paths, &read_listing(shop, &1, req_options)) do
      {:ok, ShopFeed.offers(shop, products, &normalize(shop, &1))}
    end
  end

  defp read_listing(shop, path, req_options), do: read_pages(shop, path, req_options, 1, [])

  defp read_pages(shop, path, req_options, number, acc) do
    with {:ok, %{products: products} = page} <- page(shop, path, number, req_options) do
      cond do
        products == [] and number == 1 ->
          empty_category(page, path)

        products == [] ->
          acc |> Enum.reverse() |> complete()

        number > shop.max_pages ->
          {:error, :too_many_pages}

        true ->
          read_pages(shop, path, req_options, number + 1, [products | acc])
      end
    end
  end

  # The shop answers a category with no products with the category's own
  # shell, whose breadcrumbs name the path asked for. Anything else is not a
  # legitimate empty listing.
  defp empty_category(%{category_path: page_path}, path) when is_binary(page_path) do
    if comparable_path(page_path) == comparable_path(path),
      do: {:ok, []},
      else: {:error, :empty_listing}
  end

  defp empty_category(_page, _path), do: {:error, :empty_listing}

  # A breadcrumb may add a trailing slash or differ in case for the same
  # category; a byte comparison would fail the shop's whole fetch every night.
  defp comparable_path(path), do: path |> String.trim_trailing("/") |> String.downcase()

  defp page(shop, path, number, req_options) do
    with {:ok, response} <-
           ShopFeed.get(shop, path, [limit: @page_size, page: number], req_options,
             pause_ms: @pause_ms
           ),
         {:ok, document} <- ShopFeed.html(response) do
      category_page(document)
    end
  end

  defp category_page(document) do
    document
    |> Floki.find("script")
    |> Enum.map(&Floki.text(&1, js: true))
    |> Enum.find_value({:error, :malformed_response}, fn script ->
      case Regex.run(@bodl, script) do
        [_, encoded] -> decode(encoded)
        nil -> nil
      end
    end)
  end

  # The document is a JSON string in a JavaScript string literal, so it is
  # decoded twice.
  defp decode(encoded) do
    with {:ok, json} <- Jason.decode("\"" <> encoded <> "\""),
         {:ok, %{"categoryProducts" => products} = document}
         when is_list(products) <- Jason.decode(json) do
      {:ok, %{products: products, category_path: category_path(document)}}
    else
      _ -> {:error, :malformed_response}
    end
  end

  defp category_path(%{"breadcrumbs" => breadcrumbs}) when is_list(breadcrumbs) do
    case List.last(breadcrumbs) do
      %{"url" => url} when is_binary(url) -> url |> URI.parse() |> Map.get(:path)
      _last -> nil
    end
  end

  defp category_path(_document), do: nil

  # Every page but the last holds a full page, and the listing holds each
  # product once; a shorter page followed by another one is a shift in the
  # listing, not a last page.
  defp complete(pages) do
    {last, rest} = List.pop_at(pages, -1)

    with true <- Enum.all?(rest, &(length(&1) == @page_size)),
         true <- length(last) in 1..@page_size,
         products = List.flatten(pages),
         ids = Enum.map(products, & &1["id"]),
         true <- length(ids) == length(Enum.uniq(ids)) do
      {:ok, products}
    else
      _ -> {:error, :incomplete_listing}
    end
  end

  defp normalize(_shop, %{"has_options" => true}), do: :ignore

  defp normalize(shop, %{} = product) do
    with {:ok, title} <- ShopFeed.title(product["name"]),
         true <- english?(product) || :ignore,
         {:ok, id} <- product_id(product["id"]),
         {:ok, url} <- product_url(shop, product["url"]),
         {:ok, price} <- price(shop, product["price"]),
         {:ok, preorder} <- preorder(product, title),
         {:ok, in_stock} <- stock(product) do
      {:ok,
       [
         %{
           shop_product_id: id,
           title: title,
           url: url,
           image_url: image_url(shop, product["image"]),
           ean: nil,
           price: price,
           in_stock: in_stock and not preorder,
           preorder: preorder
         }
       ]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(_shop, _product), do: :invalid

  defp product_id(id) when is_integer(id) and id > 0,
    do: ShopFeed.product_id(Integer.to_string(id))

  defp product_id(id), do: ShopFeed.product_id(id)

  defp product_url(shop, url) do
    with {:ok, _uri} <- ShopFeed.https_url(url, [shop.host]), do: {:ok, url}
  end

  defp price(shop, %{"with_tax" => %{"value" => value, "currency" => currency}})
       when currency == shop.currency,
       do: decimal_price(value)

  defp price(_shop, _price), do: :error

  # The theme prints the value as a number, which reads as the decimal it shows.
  defp decimal_price(value) when is_binary(value), do: ShopFeed.decimal_price(value)
  defp decimal_price(value) when is_float(value), do: ShopFeed.decimal_price(to_string(value))

  defp decimal_price(value) when is_integer(value),
    do: ShopFeed.decimal_price(Integer.to_string(value))

  defp decimal_price(_value), do: :error

  defp preorder(%{"pre_order" => true}, _title), do: {:ok, true}
  defp preorder(%{"pre_order" => false}, title), do: {:ok, Matcher.preorder_title?(title)}
  defp preorder(_product, _title), do: :error

  # The theme prints no message for a product it sells, and its own message
  # for a product it cannot; the inventory level is an integer where the shop
  # tracks it (0 being none) and null where it does not, and the cart action is
  # off for a product it does not sell. Any other shape is an invalid product
  # rather than a sale.
  defp stock(product) do
    with {:ok, sells?} <- cart_action(product),
         {:ok, level?} <- stock_level(product),
         {:ok, message?} <- out_of_stock_message(product) do
      {:ok, sells? and level? and message?}
    end
  end

  defp cart_action(%{"show_cart_action" => action}) when is_boolean(action),
    do: {:ok, action}

  defp cart_action(_product), do: :error

  defp stock_level(%{"stock_level" => level}) when is_integer(level), do: {:ok, level > 0}
  defp stock_level(%{"stock_level" => nil}), do: {:ok, true}
  defp stock_level(_product), do: :error

  defp out_of_stock_message(product) do
    case Map.get(product, "out_of_stock_message") do
      message when message in [nil, ""] -> {:ok, true}
      message when is_binary(message) -> {:ok, false}
      _other -> :error
    end
  end

  defp image_url(shop, %{"data" => data}) when is_binary(data) do
    data
    |> String.replace("{:size}", @image_size)
    |> ShopFeed.image_url(ShopFeed.image_hosts(shop))
  end

  defp image_url(_shop, _image), do: nil

  # A product filed under a language other than English is not this market's,
  # even when its title does not say so.
  defp english?(%{"custom_fields" => fields}) when is_list(fields) do
    case Enum.find(fields, &(is_map(&1) and &1["name"] == "Language")) do
      nil -> true
      %{"value" => "English"} -> true
      %{"value" => value} when is_binary(value) -> false
      _other -> false
    end
  end

  defp english?(_product), do: true
end
