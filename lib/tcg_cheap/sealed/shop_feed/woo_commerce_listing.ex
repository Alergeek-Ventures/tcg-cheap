defmodule TcgCheap.Sealed.ShopFeed.WooCommerceListing do
  @moduledoc """
  Reads WooCommerce category HTML of the Woodmart and Blocksy themes without
  Store API requests or query parameters. Each `listing_paths` category uses
  `/page/N` pagination (with a closing slash when the category's path has
  one), at most `max_pages` pages, with a three-second minimum request gap.

  The Polish result counter and selected page must agree with the requested
  page, and `HtmlListing` checks the distinct card count against the stated
  total before deduplicating offers across categories. Cards with unreadable
  prices or stock still count towards completeness, but yield no offer.

  Only simple products with an explicit stock class and a second sign that
  agrees with it are accepted: the analytics stock status on a Woodmart card,
  the add-to-cart button on a Blocksy one. The rendered current gross PLN price
  (the `ins` amount on sale) must be a single amount; variable products, price
  ranges and backorders are skipped. A product in stock in a category named for
  pre-orders (`TcgCheap.Sealed.Matcher.preorder_title?/1`) is a pre-order. A
  Woodmart card's analytics attribute supplies the full title and SKU; only
  checksum-valid EANs survive normalization. A Blocksy card has no EAN, and its
  photo is the upload its thumbnail was made from. Singles are not read. A
  title must say Pokémon, unless the shop declares its categories to hold
  nothing else (`mixed_listing: false`).
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  # Blocksy adds the order for screen readers ("Posortowane według …").
  @counter ~r/\AWyświetlanie (\d+)[–-](\d+) z (\d+) wyników(?: Posortowane .+)?\z/u
  @single_counter ~r/\AWyświetlanie wszystkich (\d+) wyników(?: Posortowane .+)?\z/u
  @post_id ~r/\Apost-(\d+)\z/
  @thumbnail_size ~r/-\d+x\d+(?=\.[a-z]+\z)/

  @impl true
  def image_hosts(%Shop{host: host}), do: [host]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read_listings(shop, fn path ->
             HtmlListing.read(
               &request(shop, path, &1, req_options),
               shop.max_pages
             )
           end) do
      {:ok, HtmlListing.offers(shop, products, &sealed?(shop, &1))}
    end
  end

  defp sealed?(%Shop{mixed_listing: false}, title), do: Matcher.sealed_title?(title)
  defp sealed?(_shop, title), do: ShopFeed.sealed_pokemon?(title, nil)

  defp request(shop, path, number, req_options) do
    with {:ok, document} <-
           HtmlListing.page(shop, page_path(path, number), req_options, pause_ms: 3_000),
         {:ok, from, to, total} <- counter(document),
         {:ok, products} <- products(shop, document),
         {:ok, page_size} <- page_size(number, from, to, total),
         true <- length(products) == to - from + 1,
         true <-
           HtmlListing.text(HtmlListing.first(document, ".page-numbers.current")) ==
             Integer.to_string(number) or total <= page_size do
      {:ok,
       %{
         number: number,
         last: div(total + page_size - 1, page_size),
         total: total,
         recognised: Enum.all?(products, & &1.recognised),
         products: products
       }}
    else
      false -> {:error, :malformed_pagination}
      {:error, reason} -> {:error, reason}
    end
  end

  defp page_path(path, 1), do: path

  defp page_path(path, number) do
    if String.ends_with?(path, "/"),
      do: "#{path}page/#{number}/",
      else: "#{path}/page/#{number}"
  end

  # How many products the shop lists on a page, by the counter of this one: the
  # last page may be short, so there the pages before it tell. `HtmlListing`
  # fails when the page count that follows from it changes between pages.
  defp page_size(number, from, to, total) do
    size =
      cond do
        to < total or number == 1 -> to - from + 1
        rem(from - 1, number - 1) == 0 -> div(from - 1, number - 1)
        true -> 0
      end

    if size > 0 and from == (number - 1) * size + 1 and to == min(number * size, total),
      do: {:ok, size},
      else: {:error, :malformed_pagination}
  end

  defp counter(document) do
    text = HtmlListing.text(HtmlListing.first(document, ".woocommerce-result-count")) || ""

    case Regex.run(@counter, text) do
      [_, from, to, total] ->
        {:ok, String.to_integer(from), String.to_integer(to), String.to_integer(total)}

      nil ->
        case Regex.run(@single_counter, text) do
          [_, total] -> {:ok, 1, String.to_integer(total), String.to_integer(total)}
          nil -> {:error, :malformed_pagination}
        end
    end
  end

  defp products(shop, document) do
    case Floki.find(document, ".wd-product.product") do
      [] -> blocksy_products(shop, Floki.find(document, "li.product.type-product"))
      cards -> {:ok, Enum.map(cards, &woodmart(shop, &1))}
    end
  end

  # Products in stock and not one button to buy them, or products to buy and not
  # one price: the theme changed, and every such product would be skipped.
  defp blocksy_products(shop, cards) do
    products = Enum.map(cards, &blocksy(shop, &1))
    buyable = Enum.filter(products, &(&1.in_stock || &1.preorder))

    if (Enum.any?(cards, &("instock" in classes(&1))) and
          Floki.find(cards, ".add_to_cart_button") == []) or
         (buyable != [] and Enum.all?(buyable, &is_nil(&1.price))),
       do: {:error, :unrecognised_listing},
       else: {:ok, products}
  end

  defp blocksy(shop, node) do
    classes = classes(node)
    id = Enum.find_value(classes, &post_id/1)
    title = HtmlListing.text(HtmlListing.first(node, ".woocommerce-loop-product__title"))
    path = product_path(shop, HtmlListing.attr(node, "a.woocommerce-LoopProduct-link", "href"))

    %{
      id: id,
      title: title,
      path: path,
      image: original(HtmlListing.attr(node, "img.wp-post-image", "src")),
      price: price(node),
      recognised:
        is_binary(id) and is_binary(title) and is_binary(path) and
          Enum.any?(["product-type-simple", "product-type-variable"], &(&1 in classes)) and
          Enum.any?(["instock", "outofstock", "onbackorder"], &(&1 in classes))
    }
    |> Map.merge(availability(blocksy_stock(node, classes), classes))
  end

  defp blocksy_stock(node, classes) do
    if "product-type-simple" in classes and "onbackorder" not in classes do
      buyable = HtmlListing.first(node, ".add_to_cart_button") != nil

      case {"instock" in classes, "outofstock" in classes, buyable} do
        {true, false, true} -> true
        {false, true, false} -> false
        _ -> nil
      end
    end
  end

  defp post_id(class) do
    case Regex.run(@post_id, class) do
      [_, id] -> id
      nil -> nil
    end
  end

  # WordPress names a thumbnail after its upload and the thumbnail's size.
  defp original(nil), do: nil
  defp original(url), do: String.replace(url, @thumbnail_size, "")

  defp classes(node),
    do: node |> Floki.attribute("class") |> Enum.join(" ") |> String.split()

  # A card names its categories in its classes ("product_cat-preorder").
  defp availability(true, classes) do
    preorder =
      Enum.any?(classes, fn
        "product_cat-" <> slug -> Matcher.preorder_title?(slug)
        _class -> false
      end)

    %{in_stock: not preorder, preorder: preorder}
  end

  defp availability(in_stock, _classes), do: %{in_stock: in_stock, preorder: false}

  defp woodmart(shop, node) do
    data = analytics(node)
    title = title(data["item_name"])
    path = product_path(shop, HtmlListing.attr(node, ".product-image-link a", "href"))

    %{
      id: node |> Floki.attribute("data-id") |> List.first(),
      title: title,
      path: path,
      image: image(HtmlListing.attr(node, ".product-image-link img", "src")),
      price: price(node),
      ean: data["sku"],
      recognised: is_binary(title) and is_binary(path) and recognised?(node, data)
    }
    |> Map.merge(availability(stock(node, data), classes(node)))
  end

  # A card whose title and link were read may still have no offer (no price,
  # a variable product), while it counts as one product of the category's
  # stated total.
  defp recognised?(node, data) do
    id = node |> Floki.attribute("data-id") |> List.first()

    is_binary(id) and is_integer(data["internal_id"]) and
      Integer.to_string(data["internal_id"]) == id and
      data["product_type"] in ["simple", "variable"] and
      data["stockstatus"] in ["instock", "outofstock", "onbackorder"]
  end

  defp title(text) when is_binary(text) do
    case Floki.parse_fragment(text) do
      {:ok, fragment} -> HtmlListing.text(fragment)
      {:error, _reason} -> nil
    end
  end

  defp title(_text), do: nil

  defp image("//" <> rest), do: "https://" <> rest
  defp image(url), do: url

  defp analytics(node) do
    case HtmlListing.attr(node, "[data-gtm4wp_product_data]", "data-gtm4wp_product_data") do
      nil ->
        %{}

      text ->
        case Jason.decode(text) do
          {:ok, %{} = data} -> data
          _ -> %{}
        end
    end
  end

  defp product_path(shop, url) do
    with {:ok, uri} <- ShopFeed.https_url(url, [shop.host]),
         true <- is_nil(uri.query) and is_nil(uri.fragment),
         true <- Regex.match?(shop.product_path, uri.path) do
      uri.path
    else
      _ -> nil
    end
  end

  defp price(node) do
    price = HtmlListing.first(node, ".price")

    current =
      if HtmlListing.first(price || [], "del"),
        do: HtmlListing.first(price || [], "ins"),
        else: price

    # Do not collapse a range (two amounts) into its cheapest variant.
    case Floki.find(current || [], ".amount") do
      [amount] ->
        case HtmlListing.price_text(HtmlListing.text(amount)) do
          {:ok, price} -> price
          :error -> nil
        end

      _ ->
        nil
    end
  end

  defp stock(node, data) do
    classes = classes(node)

    if "product-type-simple" in classes and data["product_type"] == "simple" and
         "onbackorder" not in classes do
      case {"instock" in classes, "outofstock" in classes, data["stockstatus"]} do
        {true, false, "instock"} -> true
        {false, true, "outofstock"} -> false
        _ -> nil
      end
    end
  end
end
