defmodule TcgCheap.Sealed.ShopFeed.JatekMakettCentrum do
  @moduledoc """
  Reads Játék Makett Centrum's Pokémon TCG category (`feed_path`), a listing
  of the shop's own platform. The whole category is on one page, which states
  how many products it holds ("22 termék"): the rows read must be as many
  (`TcgCheap.Sealed.ShopFeed.HtmlListing.read/2`), so a category that grows a
  second page fails the fetch instead of losing its products.

  A row carries the title, the link, the price in whole forints and, while the
  product can be bought, its "Kosárba" (add to cart) button; a row without the
  button is not in stock. The shop names a product by the slug in its address,
  whose hash is the offer's id, since a slug is longer than an id may be. The
  listing carries no EAN. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @total ~r/\A(\d+) termék\z/u
  @price ~r/\A\d{1,3}(?: \d{3})* Ft\z/
  # Every title ends with the item number in brackets ("(PCI10403-101)"), whose
  # digits the matcher would read as part of the product's name.
  @item_number ~r/ ?\([A-Z]*[0-9][0-9A-Z-]*\)\z/
  @product_path ~r|\A/Termekek/[^/]+/([^/]+)/cp\z|

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read(fn 1 -> read_page(shop, req_options) end, shop.max_pages) do
      {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
    end
  end

  defp read_page(shop, req_options) do
    with {:ok, document} <- HtmlListing.page(shop, shop.feed_path, req_options),
         {:ok, total} <- total(document) do
      products = document |> Floki.find(".webshopListRow") |> Enum.map(&product(shop, &1))
      {:ok, %{number: 1, last: 1, total: total, products: products}}
    end
  end

  defp total(document) do
    summary = document |> HtmlListing.first(".webshopListSummary") |> HtmlListing.text()

    case Regex.run(@total, summary || "") do
      [_, total] -> {:ok, String.to_integer(total)}
      nil -> {:error, :unrecognised_listing}
    end
  end

  defp product(shop, row) do
    title = row |> HtmlListing.first("a.webshopGridItemTitle") |> HtmlListing.text() |> title()
    path = row |> HtmlListing.attr("a.webshopGridItemTitle", "href") |> shop_path(shop)
    preorder = Matcher.preorder_title?(title || "")

    %{
      id: id(path),
      title: title,
      path: path,
      image: HtmlListing.attr(row, "img.coverImageImg", "src"),
      price: row |> HtmlListing.first(".webshopPrice") |> HtmlListing.text() |> price(),
      in_stock: Floki.find(row, "a.webshopGridCartButton") != [] and not preorder,
      preorder: preorder
    }
  end

  defp title(nil), do: nil
  defp title(text), do: String.replace(text, @item_number, "")

  defp shop_path(href, %Shop{host: host}) when is_binary(href) do
    case URI.parse(href) do
      %URI{scheme: "https", host: ^host, path: "/" <> _ = path, query: nil} -> path
      _ -> nil
    end
  end

  defp shop_path(_href, _shop), do: nil

  # The slug alone, not the category before it, which may be renamed.
  defp id(path) do
    case Regex.run(@product_path, path || "") do
      [_, slug] ->
        :sha256 |> :crypto.hash(slug) |> Base.encode16(case: :lower) |> String.slice(0, 32)

      nil ->
        nil
    end
  end

  defp price(text) do
    if Regex.match?(@price, text || ""), do: String.replace(text, ~r/[^0-9]/, "")
  end
end
