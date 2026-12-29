defmodule TcgCheap.Sealed.ShopFeed.Igraj do
  @moduledoc """
  Reads igraj.si's Pokémon category (`feed_path`), a listing of the shop's own
  platform, page by page (`?page=N`, at most `max_pages` pages). A page names
  the one after it in the frame that loads it as the buyer scrolls; the last
  page has no such frame.

  A card carries the product's id, title, link, photo and price: "€7,90", or,
  for a product on sale, the regular price struck through and then the price a
  buyer pays. A product that cannot be bought is labelled "Razprodano" (sold
  out); its card keeps the cart form, so the label alone tells. A pre-order (its
  label or title, `TcgCheap.Sealed.Matcher.preorder_title?/1`) is never in
  stock. The listing carries no EAN.

  The stock filter states how many products of the category can be bought ("Na
  zalogi (20)"), and as many of those read must be for sale: a renamed "sold
  out" label would otherwise put the whole category in stock, and a lost page
  would end its offers. Its count of the others ("Ni na zalogi") leaves out some
  of the products the listing labels sold out, so nothing is compared with it.
  See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @card_id ~r/\Aproduct-card-(\d+)\z/
  @product_path ~r|\A/products/[a-z0-9]+(?:-[a-z0-9]+)*\z|
  @price ~r/\A€ ?(\d{1,3}(?:\.\d{3})*|\d+),(\d{2})\z/
  @available ~r/\ANa zalogi \( ?(\d+) ?\)\z/
  @next_page ~r/[?&]page=(\d+)\z/

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <- read(shop, req_options, 1, []) do
      {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
    end
  end

  defp read(shop, _req_options, number, _products) when number > shop.max_pages,
    do: {:error, :too_many_pages}

  defp read(shop, req_options, number, products) do
    params = if number == 1, do: [], else: [page: number]

    with {:ok, response} <-
           ShopFeed.get(shop, shop.feed_path, params, req_options, pause_ms: @pause_ms),
         {:ok, document} <- ShopFeed.html(response),
         {:ok, page} <- products(document) do
      products = products ++ page

      case next_page(document) do
        :none -> complete(products, available(document))
        {:ok, next} when next == number + 1 -> read(shop, req_options, next, products)
        _other -> {:error, :pagination_changed}
      end
    end
  end

  defp products(document) do
    products = document |> Floki.find("div.product-card") |> Enum.map(&product/1)
    with :ok <- HtmlListing.check_products(%{products: products}), do: {:ok, products}
  end

  # Only a page without the frame is the last one; a frame whose address is not
  # understood names a page that would be missed.
  defp next_page(document) do
    case Floki.find(document, "turbo-frame#next_page") do
      [] ->
        :none

      frame ->
        src = frame |> Floki.attribute("src") |> List.first()

        case Regex.run(@next_page, src || "") do
          [_, number] -> {:ok, String.to_integer(number)}
          nil -> :unknown
        end
    end
  end

  defp complete(_products, nil), do: {:error, :unrecognised_listing}

  defp complete(products, available) do
    for_sale = products |> Enum.uniq_by(& &1.id) |> Enum.count(&(&1.in_stock or &1.preorder))

    if for_sale == available,
      do: {:ok, products},
      else: {:error, {:stock_mismatch, for_sale, available}}
  end

  defp available(document) do
    document
    |> Floki.find("label")
    |> Enum.find_value(fn label ->
      case Regex.run(@available, HtmlListing.text(label) || "") do
        [_, count] -> String.to_integer(count)
        nil -> nil
      end
    end)
  end

  defp product(card) do
    title = card |> HtmlListing.first(".product-card-title") |> HtmlListing.text()
    label = card |> Floki.find(".product-label") |> HtmlListing.text() || ""
    for_sale = not String.contains?(String.downcase(label), "razprodano")
    preorder = Matcher.preorder_title?("#{title} #{label}")

    %{
      id: card |> Floki.attribute("id") |> List.first() |> card_id(),
      title: title,
      path: card |> HtmlListing.attr("a[href^='/products/']", "href") |> product_path(),
      image: HtmlListing.attr(card, ".product-card-featured-image img", "src"),
      price: price(card),
      in_stock: for_sale and not preorder,
      preorder: for_sale and preorder
    }
  end

  defp card_id(text) do
    case Regex.run(@card_id, text || "") do
      [_, id] -> id
      nil -> nil
    end
  end

  defp product_path(href), do: if(Regex.match?(@product_path, href || ""), do: href)

  # The one price that is not struck through; a card showing none or several
  # does not say what the buyer pays.
  defp price(card) do
    with [node] <- card |> Floki.find(".product-card-price p") |> Enum.reject(&struck_through?/1),
         [_, whole, cents] <- Regex.run(@price, HtmlListing.text(node) || "") do
      String.replace(whole, ".", "") <> "." <> cents
    else
      _ -> nil
    end
  end

  defp struck_through?(node),
    do: node |> Floki.attribute("class") |> Enum.any?(&String.contains?(&1, "line-through"))
end
