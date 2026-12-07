defmodule TcgCheap.Sealed.ShopFeed.Masterpacks do
  @moduledoc """
  Reads the category listing of a Masterpacks storefront (a server-rendered
  shop with `product-card` tiles). The shop's `feed_path` is its Pokémon
  category, sorted by name (`ordenar=nome_asc`): the listing's default order
  is random, and an order that changes between requests could show a product
  on two pages and another on none. Page `n` is the same listing with
  `pagina=n`.

  The pages are read until the distinct product ids read reach the total the
  listing states ("177 produto(s) encontrado(s)", the whole category on every
  page): a page must agree with the first on the total and name itself on the
  pager, the pager's next link must exist until the total is reached, and a
  short listing (or one whose stated total changes) fails the fetch instead
  of being stored truncated. The page limit is checked before each request.

  A tile's product id is the digits ending its link, its title the tile's
  `h3`, its price the selling price (the `product-price-current`, never the
  crossed-out `product-price-old` a reduced tile shows beside it), its stock
  the `product-stock-pill` ("N unidades disponíveis", sold out at "0"), and
  its photo the `img` on the shop's host. A tile marked "Pre-venda" is a
  pre-order, which is never in stock. A tile whose id, title, link, price or
  stock cannot be read fails the page, so no product leaves the offers while
  still counted in the listing's total. Tiles carry no barcode, so no EAN is
  stored.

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
  @total ~r/\A([0-9]{1,6}) produto\(s\) encontrado\(s\)\z/u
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
    path = "#{shop.feed_path}&pagina=#{number}"

    with {:ok, response} <- ShopFeed.get(shop, path, [], req_options),
         {:ok, document} <- ShopFeed.html(response) do
      parse_page(shop, document)
    end
  end

  defp parse_page(shop, document) do
    products = document |> Floki.find("article.product-card") |> Enum.map(&product(shop, &1))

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

  defp total(document) do
    text = document |> HtmlListing.first(".category-results-count") |> HtmlListing.text()

    with [_, total] <- text && Regex.run(@total, text),
         {total, ""} <- Integer.parse(total) do
      {:ok, total}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  # The page the pager marks as its own, or nil when the listing has no pager.
  defp page_number(document) do
    document
    |> pager_links()
    |> Enum.filter(&active?/1)
    |> Enum.find_value(&page(attribute(&1, "href")))
  end

  # Whether the pager offers a page after this one: it ends the listing when
  # its arrow is gone, not at the highest number it shows (it shows a window,
  # "5 … 9", so the last page's pager still holds 5..9).
  defp next?(document), do: document |> pager_links() |> Enum.any?(&(text(&1) == "→"))

  defp pager_links(document),
    do: Floki.find(document, ".category-pagination a.category-page-link")

  defp active?(link), do: link |> class() |> String.split() |> Enum.member?("is-active")

  defp text(node), do: node |> Floki.text() |> String.replace(@spaces, "") |> String.trim()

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

  defp product(shop, tile) do
    link = HtmlListing.first(tile, "a.product-card-link")
    availability = availability(tile)

    %{
      id: product_id(link),
      title: HtmlListing.text(HtmlListing.first(tile, ".product-title")),
      path: product_path(shop, link),
      image: image(tile),
      price: price(tile),
      in_stock: availability.in_stock,
      preorder: availability.preorder
    }
  end

  # The link is absolute on the shop's host; its last path segment ends with
  # the product's id.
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
         true <- host == shop.host do
      path
    else
      _ -> nil
    end
  end

  defp image(tile) do
    src = HtmlListing.attr(tile, "img", "src")

    if is_binary(src) and String.starts_with?(src, "https://"), do: src
  end

  # "4,90 €", "110,90 €": the selling price in euro, the crossed-out price a
  # reduced tile carries beside it never read. An amount below the shared
  # token-price minimum ("0,00 €") is no price: `ShopFeed.price/1` rejects it,
  # so the page fails instead of the offer being dropped later.
  defp price(tile) do
    text = tile |> HtmlListing.first(".product-price-current") |> HtmlListing.text()

    with text when is_binary(text) <- text,
         [_, whole, cents] <- Regex.run(@price, text),
         value = String.replace(whole, ".", "") <> "." <> cents,
         {:ok, _price} <- ShopFeed.price(Decimal.new(value)) do
      value
    else
      _ -> nil
    end
  end

  # A pre-order is never in stock; a tile sold out says "0 unidades".
  defp availability(tile) do
    pill = HtmlListing.first(tile, "span.product-stock-pill")
    classes = pill |> class() |> String.split()
    text = if pill, do: HtmlListing.text(pill), else: nil

    cond do
      is_binary(text) and String.starts_with?(text, "Pre-venda") ->
        %{in_stock: false, preorder: true}

      "none" in classes ->
        %{in_stock: false, preorder: false}

      Enum.any?(classes, &(&1 in ["ok", "low"])) ->
        %{in_stock: true, preorder: false}

      true ->
        %{in_stock: nil, preorder: false}
    end
  end

  defp class(nil), do: ""

  defp class(node) do
    node |> Floki.attribute("class") |> Enum.join(" ")
  end

  # A tile without its link (or with none of the attributes read) is
  # unreadable, not a crash: `Floki.attribute/2` has no clause for nil.
  defp attribute(nil, _name), do: nil

  defp attribute(node, name), do: node |> Floki.attribute(name) |> List.first()
end
