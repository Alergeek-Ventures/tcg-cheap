defmodule TcgCheap.Sealed.ShopFeed.Tcg4you do
  @moduledoc """
  Reads TCG4You's Pokémon TCG category (`feed_path`), a listing of the shop's
  own platform. The whole category is on one page, which states how many
  products it holds ("67 položek celkem"): the cards read must be as many
  (`TcgCheap.Sealed.ShopFeed.HtmlListing.read/2`), so a category that grows a
  second page fails the fetch instead of losing its products. So do a page of
  another category and a card without the shop's code.

  A card carries the title, the link, a photo, the price in whole koruna, the
  category and the stock: "Skladem" (in stock) or "Vyprodáno" (sold out); a card
  with any other word is skipped. Single cards share the listing and are left
  out by their category. The offer's id is the shop's code ("Kód: 585"), which
  kept a product's number when the shop left Shoptet. The listing carries no
  EAN. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @category "Pokémon TCG"
  @total ~r/\A([0-9]+) polož\w+ celkem\z/u
  @price ~r/\A[0-9]{1,3}(?: [0-9]{3})* Kč\z/u
  @code ~r/\AKód: (\S+)\z/u
  @product_link ~r/\Aprodukt(?:\.php)?\?id=([0-9]{1,10})\z/

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read(fn 1 -> read_page(shop, req_options) end, shop.max_pages) do
      {:ok, ShopFeed.offers(shop, products, &normalize(shop, &1))}
    end
  end

  defp read_page(shop, req_options) do
    with {:ok, document} <-
           HtmlListing.page(shop, shop.feed_path, req_options, pause_ms: @pause_ms),
         @category <- text(document, "h1.pl-title"),
         {:ok, total} <- total(document),
         products = document |> Floki.find("article.pc") |> Enum.map(&product/1),
         true <- Enum.all?(products, & &1.id) do
      {:ok, %{number: 1, last: 1, total: total, products: products}}
    else
      {:error, reason} -> {:error, reason}
      _unclear -> {:error, :unrecognised_listing}
    end
  end

  defp total(document) do
    case Regex.run(@total, text(document, ".pl-sort > span") || "") do
      [_, total] -> {:ok, String.to_integer(total)}
      nil -> {:error, :unrecognised_listing}
    end
  end

  defp product(card) do
    title = text(card, "h3")
    stock = text(card, ".pc-stock")
    preorder = stock != "Vyprodáno" and Matcher.preorder_title?("#{title} #{stock}")

    %{
      id: captured(@code, text(card, ".pc-code")),
      title: title,
      path: card |> HtmlListing.attr("h3 a", "href") |> product_path(),
      image: HtmlListing.attr(card, ".pc-img img", "src"),
      price: card |> text(".pc-price") |> price(),
      in_stock: if(preorder, do: false, else: in_stock(stock)),
      preorder: preorder,
      category: text(card, ".pc-meta")
    }
  end

  defp in_stock("Skladem"), do: true
  defp in_stock("Vyprodáno"), do: false
  defp in_stock(_unclear), do: nil

  # Where the shop redirects its own "produkt.php?id=59" links to.
  defp product_path(href) do
    id = captured(@product_link, href)
    id && "/produkt?id=#{id}"
  end

  defp price(text) do
    if Regex.match?(@price, text || ""), do: String.replace(text, ~r/[^0-9]/, "")
  end

  # `HtmlListing.offers/3` drops a link's query, which here names the product.
  defp normalize(shop, product) do
    with {:ok, title} <- ShopFeed.title(product.title),
         true <- (Matcher.sealed_title?(title) and not single?(product.category)) || :ignore,
         {:ok, id} <- ShopFeed.product_id(product.id),
         path when is_binary(path) <- product.path,
         {:ok, price} <- ShopFeed.decimal_price(product.price),
         in_stock when is_boolean(in_stock) <- product.in_stock do
      {:ok,
       [
         %{
           shop_product_id: id,
           title: title,
           url: "https://#{shop.host}#{path}",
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

  defp single?(category), do: String.ends_with?(category || "", "Single karty")

  # A photo is the shop's own file or a link to another site's, which is left out.
  defp image_url(shop, "assets/" <> _ = path),
    do: ShopFeed.image_url("https://#{shop.host}/#{path}", [shop.host])

  defp image_url(_shop, _elsewhere), do: nil

  defp text(node, selector), do: node |> HtmlListing.first(selector) |> HtmlListing.text()

  defp captured(regex, text) do
    case Regex.run(regex, text || "") do
      [_, value] -> value
      nil -> nil
    end
  end
end
