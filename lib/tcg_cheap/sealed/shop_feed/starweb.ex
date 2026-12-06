defmodule TcgCheap.Sealed.ShopFeed.Starweb do
  @moduledoc """
  Reads the category listing of a Starweb storefront (a server-rendered shop
  with `gallery-item` product tiles). The shop's `feed_path` is its Pokémon
  category; page `n` is `?sortBy=default&page=n`, with the fixed sort so that
  the order does not change between requests.

  The pages are read until the tiles read reach the total the page states:
  the listing announces "Visar 1–48 av 154 resultat", where the first number
  is the count of tiles shown so far (cumulative, not a page size) and the
  last is the category's total. Every page must continue exactly where the
  page before it stopped, and the distinct product ids read must equal the
  total; a page that adds no tile before the total is `:empty_page`, and a
  short listing (or a total that changes between pages) fails the fetch
  instead of being stored truncated. The category carries a Handlebars
  template tile (`gallery-item{{#stockStatusId}}…`) that is not a product and
  is skipped.

  A tile's product id is the link's `data-id`, its title the `h3` of its
  description (the link's `title` attribute holds the subtitle after a
  dash), its price the gross amount in kronor with a non-breaking-space
  thousands separator, its stock the `Lagerstatus` text ("I lager",
  "N st i lager" in stock; "Slutsåld" sold out) and its photo the lazy
  `data-src` on the shop's CDN. Tiles carry no barcode, so no EAN is stored
  (the `data-sku` is the shop's own article number). Links are product paths
  on the shop's host.

  The category also lists plush toys, albums and other games, so a product
  counts when its title names a sealed product
  (`TcgCheap.Sealed.Matcher.sealed_title?/1`); the matcher's own exclusion
  rules and edition qualifiers keep opened items, accessories and Japanese,
  Korean or Chinese editions apart from the English catalogue products. See
  `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @spaces ~r/[\s\x{a0}]+/u
  @image_hosts ["cdn.starwebserver.se"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <- read_pages(shop, req_options, 1, 0, nil, MapSet.new(), []),
         do: {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
  end

  @impl true
  def image_hosts(_shop), do: @image_hosts

  # -- Pages -----------------------------------------------------------------

  defp read_pages(shop, req_options, number, shown, total, ids, acc) do
    with :ok <- within_limit(number, shop.max_pages),
         {:ok, page} <- request(shop, req_options, number),
         :ok <- check_page(page, shown, total) do
      ids = Enum.reduce(page.products, ids, &MapSet.put(&2, &1.id))
      acc = Enum.reverse(page.products, acc)
      total = page.total

      if page.shown == total do
        finish(ids, total, acc)
      else
        read_pages(shop, req_options, number + 1, page.shown, total, ids, acc)
      end
    end
  end

  defp finish(ids, total, acc) do
    read = MapSet.size(ids)

    if read == total,
      do: {:ok, Enum.reverse(acc)},
      else: {:error, {:incomplete_listing, read, total}}
  end

  defp within_limit(number, max_pages) when number > max_pages, do: {:error, :too_many_pages}
  defp within_limit(_number, _max_pages), do: :ok

  defp check_page(page, shown, total) do
    cond do
      not continues?(page, shown, total) -> {:error, :pagination_changed}
      page.products == [] and page.total > shown -> {:error, :empty_page}
      true -> :ok
    end
  end

  defp continues?(page, shown, total) do
    (is_nil(total) or total == page.total) and
      page.shown >= shown and
      page.shown - length(page.products) + 1 == shown + 1 and
      page.shown <= page.total
  end

  defp request(shop, req_options, number) do
    path = "#{shop.feed_path}?sortBy=default&page=#{number}"

    with {:ok, response} <- ShopFeed.get(shop, path, [], req_options),
         {:ok, document} <- ShopFeed.html(response) do
      parse_page(document)
    end
  end

  defp parse_page(document) do
    tiles = document |> Floki.find("li.gallery-item") |> Enum.reject(&template?/1)

    with [shown] <- numbers(document, "em.page-total"),
         [total] <- numbers(document, "em.total"),
         true <- shown >= 0 and total >= shown do
      {:ok, %{shown: shown, total: total, products: Enum.map(tiles, &tile/1)}}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  # The listing's Handlebars template, rendered as a tile by the parser.
  defp template?(tile) do
    class = tile |> Floki.attribute("class") |> Enum.join(" ")

    String.contains?(class, "{{") or String.contains?(Floki.text(tile), "{{")
  end

  defp numbers(document, selector) do
    for node <- Floki.find(document, selector),
        {number, ""} <- [node |> Floki.text() |> String.trim() |> Integer.parse()],
        uniq: true,
        do: number
  end

  # -- Products --------------------------------------------------------------

  defp tile(tile) do
    %{
      id: HtmlListing.attr(tile, "a.gallery-info-link", "data-id"),
      title: title(tile),
      path: HtmlListing.attr(tile, "a.gallery-info-link", "href"),
      image: image(tile),
      price: price(tile),
      in_stock: in_stock(tile)
    }
  end

  defp title(tile) do
    HtmlListing.text(HtmlListing.first(tile, ".gallery-item-description h3")) ||
      HtmlListing.attr(tile, "a.gallery-info-link", "title")
  end

  defp image(tile) do
    src =
      HtmlListing.attr(tile, "img", "data-src") ||
        HtmlListing.attr(tile, "img", "src")

    if is_binary(src) and String.starts_with?(src, "https://"), do: src
  end

  # "749 kr", "2 299 kr": a whole-krona gross price in the listing's currency.
  # A reduced product shows its selling price first, then the price it had.
  defp price(tile) do
    selling = HtmlListing.first(tile, ".product-price .price") || []
    currency = selling |> Floki.find(".currency") |> Floki.text() |> String.trim()
    amount = selling |> HtmlListing.first(".amount") |> HtmlListing.text()

    with "kr" <- String.replace(currency, @spaces, ""),
         amount when is_binary(amount) <- amount,
         true <- Regex.match?(~r/\A[0-9]{1,7}\z/, String.replace(amount, @spaces, "")) do
      String.replace(amount, @spaces, "")
    else
      _ -> nil
    end
  end

  defp in_stock(tile) do
    text = tile |> Floki.find("dd.stock-status") |> Floki.text() |> String.trim()

    cond do
      text == "I lager" -> true
      Regex.match?(~r/\A[0-9]+ st i lager\z/, text) -> true
      text == "Slutsåld" -> false
      true -> nil
    end
  end
end
