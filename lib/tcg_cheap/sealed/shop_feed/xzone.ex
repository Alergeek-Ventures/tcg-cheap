defmodule TcgCheap.Sealed.ShopFeed.Xzone do
  @moduledoc """
  Reads xzone.hu's Pokémon TCG category (`feed_path`), a listing of the shop's
  own platform that holds every product on one page.

  A tile carries the product's title, link, photo, price ("12 650 Ft", beside
  the struck-through former one) and stock, whose link names the product's
  number. "Készleten" (in stock), with or without a count, is in stock;
  "ELFOGYOTT" (sold out), "Hamarosan" (soon) and "Nincs készleten (10 napon
  belül kiszállítjuk)" (not in stock, sent within 10 days) are not; a word for a
  pre-order (`TcgCheap.Sealed.Matcher.preorder_title?/1`) is a pre-order. The
  listing carries no EAN.

  The category also lists albums, sleeves and playmats; the shop starts the
  title of every card product with "Kártyajáték Pokémon TCG" (card game).

  The page states how many products the category has, and as many must be read:
  a further page, whose address is not known, would otherwise go unnoticed. A
  page without card products, a tile without a title and a card product that
  cannot be read, a new stock word among them, fail the fetch too. See
  `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @card_game "Kártyajáték Pokémon TCG"
  @product_number ~r/[?&]kod=(\d+)\z/
  @product_path ~r|\A/[a-z0-9]+(?:-[a-z0-9]+)*\z|
  @price ~r/\A(\d{1,3}(?: \d{3})*) Ft\z/
  @in_stock ~r/\AKészleten(?: \([1-9]\d* db\))?\z/u
  @not_in_stock ~r/\A(?:ELFOGYOTT|Hamarosan|Nincs készleten(?: \(.+\))?)\z/u

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, "cdn.xzone.hu"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <- HtmlListing.read(&request(shop, &1, req_options), shop.max_pages),
         {:ok, card_games} <- card_games(products) do
      {:ok, HtmlListing.offers(shop, card_games, &Matcher.sealed_title?/1)}
    end
  end

  defp request(shop, 1, req_options) do
    with {:ok, document} <-
           HtmlListing.page(shop, shop.feed_path, req_options, pause_ms: @pause_ms),
         {:ok, total} <- total(document) do
      products =
        document |> Floki.find("#items-holder .item-wrapper") |> Enum.map(&product(shop, &1))

      {:ok, %{number: 1, last: 1, total: total, products: products}}
    end
  end

  defp total(document) do
    case Integer.parse(HtmlListing.text(HtmlListing.first(document, "#celkem_produktu")) || "") do
      {total, ""} -> {:ok, total}
      _ -> {:error, :unrecognised_listing}
    end
  end

  defp card_games(products) do
    untitled = Enum.find(products, &is_nil(&1.title))
    card_games = Enum.filter(products, &String.starts_with?(&1.title || "", @card_game))

    cond do
      untitled -> {:error, {:unreadable_product, untitled.id}}
      card_games == [] -> {:error, :unrecognised_listing}
      unread = Enum.find(card_games, &unread?/1) -> {:error, {:unreadable_product, unread.title}}
      true -> {:ok, card_games}
    end
  end

  defp unread?(product), do: Enum.any?([:id, :path, :price, :in_stock], &is_nil(product[&1]))

  defp product(shop, tile) do
    stock = tile |> HtmlListing.first(".expedice-date a") |> HtmlListing.text() || ""

    %{
      id: tile |> HtmlListing.attr(".expedice-date a", "data-mfp-src") |> product_number(),
      title: tile |> HtmlListing.first(".product-item-name a") |> HtmlListing.text(),
      path: product_path(shop, HtmlListing.attr(tile, ".product-item-name a", "href")),
      image: HtmlListing.attr(tile, ".product-image img", "src"),
      price: price(tile),
      in_stock: in_stock(stock),
      preorder: Matcher.preorder_title?(stock)
    }
  end

  defp product_number(url) do
    case Regex.run(@product_number, url || "") do
      [_, number] -> number
      nil -> nil
    end
  end

  defp product_path(shop, url) do
    with {:ok, uri} <- ShopFeed.https_url(url, [shop.host]),
         true <- is_nil(uri.query) and Regex.match?(@product_path, uri.path) do
      uri.path
    else
      _ -> nil
    end
  end

  defp price(tile) do
    case Regex.run(@price, HtmlListing.text(HtmlListing.first(tile, "span.price")) || "") do
      [_, price] -> String.replace(price, " ", "")
      nil -> nil
    end
  end

  defp in_stock(stock) do
    cond do
      Regex.match?(@in_stock, stock) -> true
      Regex.match?(@not_in_stock, stock) or Matcher.preorder_title?(stock) -> false
      true -> nil
    end
  end
end
