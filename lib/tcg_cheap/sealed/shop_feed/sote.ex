defmodule TcgCheap.Sealed.ShopFeed.Sote do
  @moduledoc """
  Reads the category pages of a SOTE shop (the shop's `listing_paths`,
  `/category/<name>`), page by page (`/category/<name>/<n>` from `n = 2`).
  The listing states no product count, so completeness is proven by its
  paging: every page must name itself as the active one and agree on the
  number of the last page, the page that is that last one ends the listing,
  every page but the last holds as many products as the first, none holds
  more, and the distinct products must be as many as the products read. A
  pager that fails this fails the fetch as `{reason, pages}`: what arrived
  (`t:arrived/0`) for the page before, when there is one, and for the page that
  failed, so that the layout can be told from the failure report. Going past
  `max_pages` pages, a product box that cannot be read or a page where no box
  says whether it can be bought fails the fetch.

  A product counts when it is sealed Pokémon
  (`TcgCheap.Sealed.ShopFeed.sealed_pokemon?/2` on its title and the listing's
  heading). The price is the current one shown in złoty. It is in stock when
  its availability says there is some ("Duża ilość", "Średnia ilość",
  "Ostatnie sztuki") and its "add to cart" button is enabled; "Brak", a
  disabled button and "Przedsprzedaż" (pre-sale; with the button enabled, a
  pre-order: `preorder`) are not. The listing shows
  the photo's `small_` thumbnail; the offer takes its `big_` one, the photo
  the product page's gallery opens (about 1000 px). The listing carries no
  EAN. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @in_stock ["Duża ilość", "Średnia ilość", "Ostatnie sztuki"]
  @out_of_stock ["Brak", "Przedsprzedaż"]
  @page_number ~r/\A[0-9]{1,3}\z/
  @page_address ~r|/([0-9]{1,3})\z|

  @typedoc "What a page of the listing held; `links` are its pager's, as text and address."
  @type arrived :: %{
          page: pos_integer(),
          status: pos_integer(),
          title: String.t() | nil,
          products: non_neg_integer(),
          links: String.t()
        }

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read_listings(shop, &read_pages(shop, req_options, &1, 1, nil, nil, [])) do
      {:ok, ShopFeed.offers(shop, products, &normalize(shop, &1))}
    end
  end

  # `previous` is the page before: the last page it names and what arrived.
  defp read_pages(%Shop{max_pages: max}, _req_options, _path, page, _previous, _size, _acc)
       when page > max,
       do: {:error, :too_many_pages}

  defp read_pages(shop, req_options, path, page, previous, size, acc) do
    with {:ok, response} <- ShopFeed.get(shop, page_path(path, page), [], req_options),
         {:ok, document} <- ShopFeed.html(response),
         {:ok, products, boxes} <- products(document),
         arrived = arrived(response, document, page, boxes),
         {:ok, last} <- last_page(document, page, previous, arrived) do
      acc = acc ++ products
      size = size || boxes

      cond do
        boxes == 0 or boxes > size -> {:error, :incomplete_listing}
        page == last -> complete(acc)
        boxes < size -> {:error, :incomplete_listing}
        true -> read_pages(shop, req_options, path, page + 1, {last, arrived}, size, acc)
      end
    end
  end

  defp page_path(path, 1), do: path
  defp page_path(path, page), do: "#{path}/#{page}"

  defp last_page(document, page, previous, arrived) do
    case {paging(document, page), previous} do
      {{:ok, last}, nil} -> {:ok, last}
      {{:ok, last}, {last, _arrived}} -> {:ok, last}
      {{:ok, _last}, {_other, before}} -> {:error, {:pagination_changed, [before, arrived]}}
      {{:error, reason}, nil} -> {:error, {reason, [arrived]}}
      {{:error, reason}, {_last, before}} -> {:error, {reason, [before, arrived]}}
    end
  end

  defp arrived(response, document, page, boxes) do
    links =
      for link <- Floki.find(document, "ul.pagination li a"),
          do: "#{HtmlListing.text(link)} #{HtmlListing.attr(link, "a", "href")}"

    %{
      page: page,
      status: response.status,
      title: HtmlListing.text(HtmlListing.first(document, "title")),
      products: boxes,
      links: Enum.join(links, ", ")
    }
  end

  defp complete(products) do
    distinct = products |> Enum.map(& &1.id) |> Enum.uniq() |> length()
    if distinct == length(products), do: {:ok, products}, else: {:error, :incomplete_listing}
  end

  # The page must be the one asked for; returns the number of the last page. A
  # long listing's pager shows only the numbers around the active page and leads
  # to the last one with "»|". The largest number of all is the last page, so
  # that no link can make the listing shorter than the pages shown.
  defp paging(document, page) do
    active =
      document |> Floki.find("ul.pagination li.active a") |> List.first() |> HtmlListing.text()

    links = Floki.find(document, "ul.pagination li a")

    numbers =
      links
      |> Enum.map(&HtmlListing.text/1)
      |> Enum.filter(&(is_binary(&1) and Regex.match?(@page_number, &1)))
      |> Enum.map(&String.to_integer/1)

    if active == Integer.to_string(page) and numbers != [],
      do: {:ok, Enum.max(numbers ++ linked(links))},
      else: {:error, :malformed_pagination}
  end

  # The pages the addresses of the "»|" links name.
  defp linked(links) do
    for link <- links,
        HtmlListing.text(link) == "»|",
        [_, number] <- [Regex.run(@page_address, HtmlListing.attr(link, "a", "href") || "")],
        do: String.to_integer(number)
  end

  defp products(document) do
    category = HtmlListing.text(HtmlListing.first(document, "h1"))

    boxes = Floki.find(document, "div.product.thumbnail")
    # Products with options still take a place on the page.
    products = boxes |> Enum.map(&product(&1, category)) |> Enum.reject(&(&1 == :options))

    if :error in products or (products != [] and Enum.all?(products, &is_nil(&1.in_stock))),
      do: {:error, :unrecognised_listing},
      else: {:ok, products, length(boxes)}
  end

  # A product with options ("Wybierz opcje") has no price or stock of its own.
  defp product(box, category) do
    link = HtmlListing.first(box, "a.product_name")
    href = if link, do: HtmlListing.attr(link, "a", "href")
    # The visible name is cut with "..."; the full one is the hint's title.
    title = HtmlListing.attr(box, "span.hint", "title") || HtmlListing.text(link)
    price = HtmlListing.text(HtmlListing.first(box, "div.price.nowrap"))

    case HtmlListing.first(box, "a.basket_add_link") do
      nil ->
        if HtmlListing.text(HtmlListing.first(box, "div.product-shopping-cart a")) ==
             "Wybierz opcje",
           do: :options,
           else: :error

      cart ->
        product(box, category, cart, href, title, price)
    end
  end

  defp product(box, category, cart, href, title, price) do
    with true <- Enum.all?([href, title, price], &is_binary/1),
         "product_list_" <> id <- HtmlListing.attr(cart, "a", "id") do
      %{
        id: id,
        href: href,
        title: title,
        price: price,
        in_stock: in_stock(box, cart),
        preorder: preorder?(box, cart),
        image: HtmlListing.attr(box, "div.image img", "src"),
        category: category
      }
    else
      _ -> :error
    end
  end

  defp in_stock(box, cart) do
    label = HtmlListing.text(HtmlListing.first(box, ".product-availability-label"))
    disabled? = "disabled" in (cart |> Floki.attribute("class") |> classes())

    cond do
      label in @out_of_stock or disabled? -> false
      label in @in_stock -> true
      true -> nil
    end
  end

  defp preorder?(box, cart) do
    HtmlListing.text(HtmlListing.first(box, ".product-availability-label")) == "Przedsprzedaż" and
      "disabled" not in (cart |> Floki.attribute("class") |> classes())
  end

  defp classes(values), do: values |> Enum.flat_map(&String.split/1)

  defp normalize(shop, product) do
    with {:ok, title} <- ShopFeed.title(product.title),
         true <- ShopFeed.sealed_pokemon?(title, product.category) || :ignore,
         {:ok, id} <- ShopFeed.product_id(product.id),
         {:ok, url} <- product_url(shop, product.href),
         {:ok, price} <- price(product.price),
         in_stock when is_boolean(in_stock) <- product.in_stock do
      {:ok,
       [
         %{
           shop_product_id: id,
           title: title,
           url: url,
           image_url: image_url(shop, product.image),
           ean: nil,
           price: price,
           in_stock: in_stock,
           preorder: product.preorder
         }
       ]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp price(text) do
    with true <- String.ends_with?(text, " zł"),
         {:ok, plain} <- HtmlListing.price_text(text),
         do: ShopFeed.decimal_price(plain)
  end

  defp product_url(shop, "/" <> _path = href) do
    with {:ok, uri} <- ShopFeed.https_url("https://#{shop.host}#{href}", [shop.host]),
         do: {:ok, "https://#{shop.host}#{uri.path}"}
  end

  defp product_url(_shop, _href), do: :error

  defp image_url(_shop, nil), do: nil

  defp image_url(shop, "/" <> _path = path) do
    path = String.replace(path, "/images/thumbnail/small_", "/images/thumbnail/big_")
    ShopFeed.image_url("https://#{shop.host}#{path}", ShopFeed.image_hosts(shop))
  end

  defp image_url(_shop, _path), do: nil
end
