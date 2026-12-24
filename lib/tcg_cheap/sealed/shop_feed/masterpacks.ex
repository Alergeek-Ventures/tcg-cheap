defmodule TcgCheap.Sealed.ShopFeed.Masterpacks do
  @moduledoc """
  Reads the category listing of a Masterpacks storefront (a server-rendered
  shop with `product-card` tiles). The shop's `feed_path` is its Pokémon
  category sorted by name: an order that changed between requests could show a
  product on two pages and another on none. Page `n` is the same listing with
  `pagina=n`, except the first: the shop redirects `pagina=1` to the listing
  itself.

  The pages are read until the distinct product ids read reach the total the
  listing states ("177 produtos", the whole category on every page): a page
  must agree with the first on the total and name itself on the pager
  (`nav.mp-pages243`, whose Seguinte link is present until the last page), and
  a short listing (or one whose stated total changes) fails the fetch
  instead of being stored truncated. The page limit is checked before each
  request.

  A tile's product id is the digits ending its link, its title the tile's
  `h3` link, its price the b in the tile's `mp-facts243` facts, its stock
  that facts block's Em stock span, and its photo the `img`, whose relative
  src is resolved against the page's `base` href on the shop's host. A tile
  without the Em stock span carries only its price in the facts block, no
  sold-out or pre-order wording, and is not in stock. A tile whose id, title,
  link, price or stock cannot be read fails the page, so no product leaves
  the offers while still counted in the listing's total. Tiles carry no
  barcode, so no EAN is stored.

  The category holds only Pokémon products, of several language editions
  named in their titles (the URL's edition segment is not read): the title
  decides what is sealed (`TcgCheap.Sealed.Matcher.sealed_title?/1`), and the
  matcher's own exclusion rules keep accessories, singles and repacks apart
  from the catalogue products. See `TcgCheap.Sealed.ShopFeed` for the shared
  limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @spaces ~r/[\s\x{a0}]+/u
  @price ~r/\A([0-9]{1,7}(?:\.[0-9]{3})*),([0-9]{2}) €\z/u
  @total ~r/\A([0-9]{1,6}) produtos\z/u
  @page ~r/[?&]pagina=([0-9]{1,4})\z/

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <- read_pages(shop, req_options, 1, nil, [], []),
         do: {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
  end

  # -- Pages -----------------------------------------------------------------

  defp read_pages(shop, req_options, number, total, ids, acc) do
    with :ok <- within_limit(number, shop.max_pages),
         {:ok, page} <- request(shop, req_options, number),
         :ok <- check_page(page, number, total) do
      before = ids |> MapSet.new() |> MapSet.size()
      ids = ids ++ Enum.map(page.products, & &1.id)
      read = ids |> MapSet.new() |> MapSet.size()
      acc = Enum.reverse(page.products, acc)

      cond do
        read > page.total -> {:error, {:incomplete_listing, read, page.total}}
        read == page.total -> {:ok, Enum.reverse(acc)}
        read == before -> {:error, :empty_page}
        page.last -> {:error, {:incomplete_listing, read, page.total}}
        true -> read_pages(shop, req_options, number + 1, page.total, ids, acc)
      end
    end
  end

  defp within_limit(number, max_pages) when number > max_pages, do: {:error, :too_many_pages}
  defp within_limit(_number, _max_pages), do: :ok

  defp check_page(page, number, total) do
    with :ok <- same_total(page, total),
         :ok <- same_page(page, number) do
      filled?(page)
    end
  end

  defp same_total(%{total: _stated}, nil), do: :ok
  defp same_total(%{total: stated}, stated), do: :ok
  defp same_total(_page, _total), do: {:error, :pagination_changed}

  # A listing of one page has no pager; one of several must name itself on it.
  defp same_page(%{number: number}, number), do: :ok

  defp same_page(%{number: nil, total: total, products: products}, _number)
       when total <= length(products),
       do: :ok

  defp same_page(%{number: nil}, _number), do: {:error, :unrecognised_listing}
  defp same_page(_page, _number), do: {:error, :pagination_changed}

  defp filled?(%{total: 0}), do: :ok
  defp filled?(%{products: []}), do: {:error, :empty_page}
  defp filled?(_page), do: :ok

  defp request(shop, req_options, number) do
    with {:ok, response} <- ShopFeed.get(shop, page_path(shop, number), [], req_options),
         {:ok, document} <- ShopFeed.html(response) do
      parse_page(shop, document)
    end
  end

  defp page_path(shop, 1), do: shop.feed_path
  defp page_path(shop, number), do: "#{shop.feed_path}&pagina=#{number}"

  defp parse_page(shop, document) do
    base = image_base(shop, document)

    products =
      document |> Floki.find("article.product-card") |> Enum.map(&product(shop, &1, base))

    # Every tile of a settled listing is readable; one that is not would be
    # left out of the offers while its id still counted towards the total, so
    # the page fails the fetch instead.
    with {:ok, total} <- total(document),
         true <- Enum.all?(products, &readable?/1) do
      {:ok,
       %{
         number: page_number(document),
         last: not next?(document),
         total: total,
         products: products
       }}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  defp readable?(product) do
    is_binary(product.id) and is_binary(product.title) and is_binary(product.path) and
      is_binary(product.price) and is_boolean(product.in_stock)
  end

  # The listing's stated total, in the bold text that names it (177
  # produtos); other bold texts on the page are not read.
  defp total(document) do
    total =
      document
      |> Floki.find("b")
      |> Enum.find_value(fn node ->
        text = HtmlListing.text(node)

        with text when is_binary(text) <- text,
             [_, total] <- Regex.run(@total, text),
             {total, ""} <- Integer.parse(total),
             do: total
      end)

    if is_integer(total), do: {:ok, total}, else: {:error, :unrecognised_listing}
  end

  # The pager names the page after this one (Seguinte with 2/6 on the first
  # page) or the one before it (Anterior with 5/6 on the last); the page being
  # read is one before the next link's target, one after the previous one's.
  # A listing of one page has no pager.
  defp page_number(document) do
    links = pager_links(document)
    next_number = links |> find_link("Seguinte") |> page_link()
    previous_number = links |> find_link("Anterior") |> page_link()

    cond do
      is_integer(next_number) -> next_number - 1
      is_integer(previous_number) -> previous_number + 1
      true -> nil
    end
  end

  # Whether the pager offers a page after this one: the Seguinte link is
  # gone on the last page, which keeps only Anterior.
  defp next?(document),
    do: not is_nil(document |> pager_links() |> find_link("Seguinte"))

  defp pager_links(document), do: Floki.find(document, "nav.mp-pages243 a")

  defp find_link(links, prefix),
    do: Enum.find(links, &(text(&1) |> String.starts_with?(prefix)))

  defp text(node), do: node |> Floki.text() |> String.replace(@spaces, "") |> String.trim()

  defp page_link(nil), do: nil
  defp page_link(link), do: page(attribute(link, "href"))

  defp page(href) when is_binary(href) do
    with [_, number] <- Regex.run(@page, href),
         {number, ""} <- Integer.parse(number) do
      number
    else
      _ -> nil
    end
  end

  defp page(_href), do: nil

  # -- Products --------------------------------------------------------------

  defp product(shop, tile, base) do
    link = HtmlListing.first(tile, "a.product-photo")

    %{
      id: product_id(link),
      title: HtmlListing.text(HtmlListing.first(tile, "h3 a")),
      path: product_path(shop, link),
      image: image(tile, base),
      price: price(tile),
      in_stock: in_stock(tile)
    }
  end

  # The link is relative to the shop's host (its last path segment ends with
  # the product's id), or absolute on that host.
  defp product_id(link) do
    with href when is_binary(href) <- attribute(link, "href"),
         %URI{path: path} <- URI.parse(href),
         [_, id] <- path && Regex.run(~r/-([0-9]{1,7})\z/, path) do
      id
    else
      _ -> nil
    end
  end

  defp product_path(shop, link) do
    with href when is_binary(href) <- attribute(link, "href"),
         %URI{host: host, path: "/" <> _rest = path} <- URI.parse(href),
         true <- is_nil(host) or host == shop.host do
      path
    else
      _ -> nil
    end
  end

  # Tile photos are written relative to the page's `base` href (/montra/), so
  # they are made absolute against it on the shop's host.
  defp image_base(shop, document) do
    href = document |> HtmlListing.first("base") |> attribute("href")
    URI.merge("https://#{shop.host}/", href || "/")
  end

  defp image(tile, base) do
    case HtmlListing.attr(tile, "img", "src") do
      src when is_binary(src) and src != "" -> base |> URI.merge(src) |> URI.to_string()
      _ -> nil
    end
  end

  # 4,90 €, 110,90 €: the selling price in euro, in the facts block's bold
  # text. An amount below the shared token-price minimum (0,00 €) is no
  # price: ShopFeed.price/1 rejects it, so the page fails instead of the
  # offer being dropped later.
  defp price(tile) do
    text = tile |> HtmlListing.first(".mp-facts243 b") |> HtmlListing.text()

    with text when is_binary(text) <- text,
         [_, whole, cents] <- Regex.run(@price, text),
         value = String.replace(whole, ".", "") <> "." <> cents,
         {:ok, _price} <- ShopFeed.price(Decimal.new(value)) do
      value
    else
      _ -> nil
    end
  end

  # In stock is the facts block's "Em stock" span. Without a span the block
  # holds only the price, and the tile is not in stock; another wording is not
  # understood (nil), so the page fails.
  defp in_stock(tile) do
    case HtmlListing.first(tile, ".mp-facts243 span") do
      nil -> false
      span -> if HtmlListing.text(span) == "Em stock", do: true
    end
  end

  # A tile without its link (or with none of the attributes read) is
  # unreadable, not a crash: Floki.attribute/2 has no clause for nil.
  defp attribute(nil, _name), do: nil

  defp attribute(node, name), do: node |> Floki.attribute(name) |> List.first()
end
