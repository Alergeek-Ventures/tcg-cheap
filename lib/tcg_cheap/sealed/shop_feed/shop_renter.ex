defmodule TcgCheap.Sealed.ShopFeed.ShopRenter do
  @moduledoc """
  Reads sealed products and single cards from a ShopRenter shop: sealed ones
  from its `listing_paths`, the shop's
  Pokémon category listings, each read to its last page (at most `max_pages`
  pages, `?page=N`). A category that only holds subcategories lists no
  products, so the paths name the categories that do.

  ShopRenter themes differ in markup but share the product card
  (`.product-snapshot`) and its cart link, which carries the product's
  data: `data-product-id`, `data-name`, `data-price-without-currency` (the
  price a buyer pays, in whole forints for a shop in HUF) and `data-currency`,
  which must be the shop's `currency`. A product is in stock when that link
  adds it to the cart; for a product that cannot be bought the shop turns the
  link into a waiting-list request (`notify-request`: "Értesítés"). A pre-order (its
  badge or title, `TcgCheap.Sealed.Matcher.preorder_title?/1`) is never in
  stock, and one that cannot be ordered is no pre-order. A shop that states a
  pre-order in a product's description alone (its
  `preorder_description_phrases`, or a damaged copy in its
  `excluded_description_phrases`) has the page of each of its in-stock sealed
  products read, one request each, and the description read by
  `TcgCheap.Sealed.ShopFeed.description_mark/2`. A page that answers without a
  description node, or that is no longer there (404, 410, a redirect, which is
  not followed), leaves its offer as the listing states it; any other failure
  to read one ends the fetch, so that a partial read never replaces the shop's
  stored offers. The product's link and image must be on the shop's host or its
  ShopRenter CDN (`<shop>.cdn.shoprenter.hu`); listings carry no EAN.

  The shop's `singles_categories` are the paths of its listings of single
  cards, read the same way with the shop's own filter for products in stock
  (`stockfilter=1`), at most 80 pages each: a page holds
  twelve cards, so one set's listing is longer than the limit other listing
  readers share. Every product there is a single, whose category is the
  listing's heading ("Destined Rivals Bulk"): it names the set where the title
  gives the number and the name alone. A category that only holds
  subcategories lists no cards, so the paths name the categories that do.

  Every page states "from - to / total termék": the first page's `to` is the
  page size, so the number of pages is known up front, every page must start
  at the item it should, and the pages together must hold exactly the stated
  total of distinct products
  (`TcgCheap.Sealed.ShopFeed.HtmlListing.read/2`). A listing of one page may
  state no total. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @path ~r/\A\/[a-z0-9-]+(?:\/[a-z0-9-]+)*\z/
  @range ~r/\A(\d+) - (\d+) \/ (\d+) term[ée]k\z/u
  # One request per 3 seconds: ShopRenter shops answer faster requests slowly.
  @pause_ms 3_000
  # The node a ShopRenter product page states the product's description in: the
  # whole attribute, as a bare class or `itemprop` would also take a related
  # product's microdata or a page's `<meta>`.
  @description ~s(.product-desc[itemprop="description"])
  # The answers that say the product's page is not there: 404, 410, and a
  # redirect, which is not followed.
  @gone [404, 410, 301, 302, 307, 308]
  # A shop that states a condition in descriptions is read one page per in-stock
  # offer; a listing with far more is not one this reader knows.
  @max_description_pages 400
  # Links to other pages, as the shops' themes write them.
  @further_pages ~s(a.page-link, a[rel="next"], link[rel="next"], a.pagination__link[data-test-id="nextPageIcon"])
  # The shop's own "only products in stock" filter; it holds on every page.
  @in_stock [stockfilter: 1]
  # Twelve cards a page: a set with its reverse and pattern prints takes 42.
  @max_singles_pages 80

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, cdn_host(host)]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <- sealed_products(shop, req_options),
         {:ok, products} <- described(shop, products, req_options) do
      singles =
        HtmlListing.read_singles(shop, fn path, _shared_limit ->
          shop
          |> read_category(path, @in_stock, @max_singles_pages, req_options)
          |> check_heading()
        end)

      ShopFeed.with_singles(
        products,
        singles,
        &HtmlListing.offers(shop, &1, fn title -> Matcher.sealed_title?(title) end)
      )
    end
  end

  # Nothing but the heading proves the set of a listing's cards.
  defp check_heading({:ok, products}) do
    if Enum.all?(products, & &1.category),
      do: {:ok, products},
      else: {:error, :unrecognised_listing}
  end

  defp check_heading({:error, reason}), do: {:error, reason}

  # A shop read only for its singles has no sealed listing.
  defp sealed_products(%Shop{singles_only: true}, _req_options), do: {:ok, []}

  defp sealed_products(shop, req_options),
    do: HtmlListing.read_listings(shop, &read_category(shop, &1, [], shop.max_pages, req_options))

  # `www.example.hu` → `example.cdn.shoprenter.hu`
  defp cdn_host(host) do
    name = host |> String.replace_prefix("www.", "") |> String.split(".") |> hd()
    "#{name}.cdn.shoprenter.hu"
  end

  defp read_category(shop, path, filter, max_pages, req_options) do
    with true <- Regex.match?(@path, path),
         {:ok, first} <- request(shop, path, filter, 1, nil, req_options) do
      HtmlListing.read(
        fn
          1 -> {:ok, first}
          number -> request(shop, path, filter, number, length(first.products), req_options)
        end,
        max_pages
      )
    else
      false -> {:error, :invalid_category}
      {:error, reason} -> {:error, reason}
    end
  end

  defp request(shop, path, filter, number, size, req_options) do
    params = if number == 1, do: filter, else: filter ++ [page: number]

    with {:ok, response} <-
           ShopFeed.get(shop, path, params, req_options, pause_ms: @pause_ms),
         {:ok, document} <- ShopFeed.html(response) do
      page(shop, document, number, size)
    end
  end

  defp page(shop, document, number, size) do
    category = document |> HtmlListing.first("h1") |> HtmlListing.text()

    products =
      document
      |> Floki.find(".product-snapshot")
      |> Enum.map(&(shop |> product(&1) |> Map.put(:category, category)))

    case range(document) do
      {:ok, counter} ->
        counted_page(counter, products, number, size)

      :none when number == 1 ->
        if further_pages?(document),
          do: {:error, :malformed_pagination},
          else:
            {:ok,
             %{number: 1, last: 1, total: empty_total(document, products), products: products}}

      _malformed ->
        {:error, :malformed_pagination}
    end
  end

  # A category with nothing to list may still state its counter.
  defp counted_page({_from, _to, 0}, [], 1, _size),
    do: {:ok, %{number: 1, last: 1, total: 0, products: []}}

  defp counted_page({from, to, total}, products, number, size) do
    size = size || to

    if from == (number - 1) * size + 1 and to - from + 1 == length(products),
      do:
        {:ok,
         %{
           number: number,
           last: max(div(total + size - 1, size), 1),
           total: total,
           products: products
         }},
      else: {:error, :pagination_changed}
  end

  # A listing without the counter is taken as one whole page only when nothing
  # on it leads to another page.
  defp further_pages?(document), do: Floki.find(document, @further_pages) != []

  # An empty category says so ("Nincs megjeleníthető termék."); any other
  # listing without products states no total and fails as an empty page.
  defp empty_total(document, []) do
    if document
       |> Floki.find(".alert-info")
       |> Enum.any?(&((HtmlListing.text(&1) || "") =~ "Nincs megjeleníthető termék")),
       do: 0
  end

  defp empty_total(_document, _products), do: nil

  # "13 - 24 / 148 termék"; a listing of a single page may state none.
  defp range(document) do
    case document |> Floki.find(".results, .pagination__results") |> List.first() do
      nil ->
        :none

      node ->
        case Regex.run(@range, HtmlListing.text(node) || "") do
          [_, from, to, total] ->
            {:ok, {String.to_integer(from), String.to_integer(to), String.to_integer(total)}}

          nil ->
            :error
        end
    end
  end

  defp product(shop, card) do
    cart = HtmlListing.first(card, "a[data-product-id]")
    title = cart && Floki.attribute(cart, "data-name") |> List.first()
    badges = card |> Floki.find(".product_badges") |> HtmlListing.text() || ""
    orderable = cart != nil and not notify_request?(cart)
    preorder = Matcher.preorder_title?("#{title} #{badges}")

    %{
      id: cart && Floki.attribute(cart, "data-product-id") |> List.first(),
      title: title,
      path: card |> HtmlListing.attr("h2 a[href], h3 a[href]", "href") |> shop_path(shop),
      image: image(card),
      price: cart && price(shop, cart),
      in_stock: orderable and not preorder,
      # The badge stays on a pre-order that closed.
      preorder: orderable and preorder
    }
  end

  defp notify_request?(cart),
    do: cart |> Floki.attribute("class") |> Enum.any?(&(&1 =~ ~r/\bnotify-request\b/))

  # Forints have no fractions, and some carts write the net price times the VAT
  # as a float ("11989.99" for the 11 990 Ft the card shows).
  defp price(%Shop{currency: currency}, cart) do
    with [^currency] <- Floki.attribute(cart, "data-currency"),
         [text] <- Floki.attribute(cart, "data-price-without-currency"),
         {price, ""} <- Decimal.parse(text) do
      price = if currency == "HUF", do: Decimal.round(price, 0), else: price
      Decimal.to_string(price, :normal)
    else
      _ -> nil
    end
  end

  # Thumbnails load lazily (`data-src`) in some themes.
  defp image(card) do
    HtmlListing.attr(card, "img[data-src]", "data-src") ||
      HtmlListing.attr(card, "img[src]", "src")
  end

  defp shop_path(href, %Shop{host: host}) when is_binary(href) do
    case URI.parse(href) do
      %URI{scheme: "https", host: ^host, path: "/" <> _ = path, query: nil} -> path
      _ -> nil
    end
  end

  defp shop_path(_href, _shop), do: nil

  # A shop that says in a product's description that the product is a pre-order,
  # or that its copy is damaged, says so on the product's own page alone: its
  # listing carries neither (DrawSpot titles its Storm Emerald box a pre-order
  # there, its pack only in the pack's description). Only the pages of products
  # that become sealed offers in stock are read, since such a mark changes
  # nothing for one already out of stock, and a product listed under two paths
  # is read once.
  defp described(
         %Shop{
           preorder_description_phrases: nil,
           excluded_description_phrases: nil,
           store_only_description_phrases: nil
         },
         products,
         _req_options
       ),
       do: {:ok, products}

  defp described(shop, products, req_options) do
    to_read =
      products
      |> Enum.filter(&marked?(shop, &1))
      |> Enum.uniq_by(& &1.path)

    with :ok <- few_to_read(length(to_read)),
         {:ok, marks} <- marks(shop, to_read, req_options) do
      {:ok, Enum.flat_map(products, &with_description(&1, marks))}
    end
  end

  # Whether a product will become an offer: the test `HtmlListing.offers/3`
  # makes on the title, so that no request is spent on a product it drops
  # (DrawSpot's Mystery Bag is no sealed product) and that product takes no
  # place under the cap either.
  defp marked?(shop, %{in_stock: true, path: path, title: title}) when is_binary(path) do
    with {:ok, title} <- ShopFeed.title(title),
         true <- Matcher.sealed_title?(title) and not ShopFeed.excluded_text?(shop, title) do
      true
    else
      _dropped -> false
    end
  end

  defp marked?(_shop, _product), do: false

  defp few_to_read(total) when total > @max_description_pages,
    do: {:error, :too_many_product_pages}

  defp few_to_read(_total), do: :ok

  defp with_description(%{in_stock: true} = product, marks) do
    case Map.get(marks, product.path) do
      :preorder -> [%{product | preorder: true, in_stock: false}]
      :store_only -> [%{product | preorder: false, in_stock: false}]
      :excluded -> []
      _plain_or_unread -> [product]
    end
  end

  defp with_description(product, _marks), do: [product]

  defp marks(shop, products, req_options) do
    result =
      Enum.reduce_while(products, {:ok, %{}, 0}, fn product, {:ok, marks, unread} ->
        case description(shop, product, req_options) do
          {:ok, mark} -> {:cont, {:ok, Map.put(marks, product.path, mark), unread}}
          :unread -> {:cont, {:ok, marks, unread + 1}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case result do
      {:ok, marks, unread} ->
        warn_unread(shop, unread, length(products))
        {:ok, marks}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp warn_unread(_shop, 0, _total), do: :ok

  defp warn_unread(shop, unread, total) do
    Logger.warning(
      "sealed fetch #{shop.key}: #{unread} of #{total} product pages carry no description, " <>
        "their offers as the listing states them"
    )
  end

  # The pages the fetch keeps unread, their offer as the listing states it: a
  # 200 page without a description node, and a page the shop no longer has (404,
  # 410, or a redirect, which is not followed) - the shop saying the page is not
  # here, not a refusal or a failure. Anything else - a refusal, a rate limit, a
  # 5xx, a transport error, a page that cannot be decoded - ends the fetch with
  # that error, so that a partial read never replaces the shop's stored offers
  # and the worker's own wait and retry apply. The request is required, not
  # `optional`: an optional page a host rate-limits with a long `Retry-After`
  # is only remembered, and every page after it would be skipped while the
  # fetch still succeeded. The journal keeps the answers of a page that is not
  # here, so a later step of the fetch does not ask for it again.
  defp description(shop, product, req_options) do
    case ShopFeed.get(shop, product.path, [], req_options,
           pause_ms: @pause_ms,
           kept_failures: @gone
         ) do
      {:error, {:http_status, status}} when status in @gone ->
        :unread

      {:error, reason} ->
        {:error, reason}

      {:ok, response} ->
        marked(shop, response)
    end
  end

  defp marked(shop, response) do
    with {:ok, document} <- ShopFeed.html(response) do
      case description_node(document) do
        nil -> :unread
        node -> {:ok, ShopFeed.description_mark(shop, Floki.text(node, sep: " "))}
      end
    end
  end

  # Exactly one node, so that a `<meta itemprop="description">` or a related
  # product's microdata is never taken for the product's description; a page
  # with none or several has no description node.
  defp description_node(document) do
    case Floki.find(document, @description) do
      [node] -> node
      _none_or_several -> nil
    end
  end
end
