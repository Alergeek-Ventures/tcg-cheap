defmodule TcgCheap.Sealed.ShopFeed.DavidPtcg do
  @moduledoc """
  Reads davidptcg.nl's `listing_paths`, its category pages: a WooCommerce shop
  in a theme of its own, whose robots.txt disallows the Store API.

  A category is read from page 1 to the last one its pagination names, at most
  `max_pages` (`<path>page/N/`). Every page states the category's size ("248
  producten"), which the distinct products read must equal
  (`TcgCheap.Sealed.ShopFeed.HtmlListing.read/3`).

  A card carries the product's id (the one the Store API gave), title, link,
  photo and price ("€ 1.499,99", the `ins` amount on sale). It is in stock
  when its button adds it to the cart, and not when the card is marked sold out
  (`oos`) and its button asks for an e-mail address instead. A card with
  neither, or with a price range, counts towards the category's size and
  yields no offer. A pre-order (the theme's pre-order badge, or its title, badge
  or category label by `TcgCheap.Sealed.Matcher.preorder_title?/1`) is never in
  stock. A page whose cards state a stock while none has a button to buy fails
  the fetch. Listings carry no EAN. See `TcgCheap.Sealed.ShopFeed` for the
  shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @total ~r/\A(\d+) product(?:en)?\z/
  @price ~r/\A€ ?(\d{1,3}(?:\.\d{3})*|\d+),(\d{2})\z/u
  @thumbnail_size ~r/-\d+x\d+(?=\.[a-z]+\z)/

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read_listings(shop, fn path ->
             HtmlListing.read(&request(shop, path, &1, req_options), shop.max_pages)
           end) do
      # A damaged copy may be named so in its link alone.
      products = Enum.reject(products, &(&1.path && ShopFeed.excluded_slug?(shop, &1.path)))
      {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
    end
  end

  defp request(shop, path, number, req_options) do
    path = if number == 1, do: path, else: "#{path}page/#{number}/"

    with {:ok, document} <- HtmlListing.page(shop, path, req_options, pause_ms: @pause_ms),
         {:ok, total} <- total(document),
         cards = Floki.find(document, ".shop-main .card"),
         :ok <- check_buttons(cards) do
      pages = page_numbers(document, ".page-numbers")

      {:ok,
       %{
         # A category of one page has no pagination.
         number: document |> page_numbers(".page-numbers.current") |> List.first(1),
         last: Enum.max(pages, fn -> 1 end),
         total: total,
         products: Enum.map(cards, &product(shop, &1))
       }}
    end
  end

  # Cards that state a stock and not one button to buy them: the theme changed,
  # and every such product would be dropped beside the sold-out ones.
  defp check_buttons(cards) do
    if Enum.any?(cards, &(not sold_out?(&1) and Floki.find(&1, ".stk") != [])) and
         Floki.find(cards, "a.dp-add") == [],
       do: {:error, :unrecognised_listing},
       else: :ok
  end

  defp total(document) do
    text = document |> HtmlListing.first(".sortbar .rc") |> HtmlListing.text()

    case Regex.run(@total, text || "") do
      [_, total] -> {:ok, String.to_integer(total)}
      nil -> {:error, :malformed_pagination}
    end
  end

  # The numbers of the links, without the dots and the arrows.
  defp page_numbers(document, selector) do
    for node <- Floki.find(document, ".dp-pagination " <> selector),
        {number, ""} <- [Integer.parse(HtmlListing.text(node) || "")],
        do: number
  end

  defp product(shop, card) do
    title = card |> HtmlListing.first(".ti") |> HtmlListing.text()
    # The photo's badge and the category printed above the title.
    labels = card |> Floki.find(".badge, .v") |> HtmlListing.text()
    path = card |> HtmlListing.attr("a.card-link", "href") |> product_path(shop)
    cart_id = HtmlListing.attr(card, "a.dp-add[data-product_id]", "data-product_id")
    notify_id = HtmlListing.attr(card, "button.qmail[data-pid]", "data-pid")
    stock = stock(sold_out?(card), cart_id, notify_id)

    # The theme's own pre-order badge, or a word for it.
    preorder =
      stock == true and
        (Floki.find(card, ".dp-pre--kaart") != [] or
           Matcher.preorder_title?("#{title} #{labels}"))

    %{
      # A card without a button still is one product of the category's size;
      # its path is no product id, so it becomes no offer.
      id: cart_id || notify_id || path,
      title: title,
      path: path,
      image: image(card),
      price: price(card),
      in_stock: if(preorder, do: false, else: stock),
      preorder: preorder
    }
  end

  defp sold_out?(card),
    do: card |> Floki.attribute("class") |> Enum.any?(&("oos" in String.split(&1)))

  # The card's mark and its button must agree.
  defp stock(false, cart_id, nil) when is_binary(cart_id), do: true
  defp stock(true, nil, notify_id) when is_binary(notify_id), do: false
  defp stock(_sold_out, _cart_id, _notify_id), do: nil

  # Photos load lazily; WordPress names a thumbnail after its upload and size.
  defp image(card) do
    with url when is_binary(url) <- HtmlListing.attr(card, "img[data-src-img]", "data-src-img"),
         do: String.replace(url, @thumbnail_size, "")
  end

  # Two amounts outside a sale are a range of variants, not a price.
  defp price(card) do
    price = HtmlListing.first(card, ".pr") || []
    current = if Floki.find(price, "del") == [], do: price, else: Floki.find(price, "ins")

    with [amount] <- Floki.find(current, ".amount"),
         [_, euros, cents] <- Regex.run(@price, HtmlListing.text(amount) || "") do
      String.replace(euros, ".", "") <> "." <> cents
    else
      _no_single_price -> nil
    end
  end

  defp product_path(url, shop) do
    with {:ok, %URI{query: nil, path: path}} <- ShopFeed.https_url(url, [shop.host]),
         true <- Regex.match?(shop.product_path, path) do
      path
    else
      _ -> nil
    end
  end
end
