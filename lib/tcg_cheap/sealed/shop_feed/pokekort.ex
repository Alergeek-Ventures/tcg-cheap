defmodule TcgCheap.Sealed.ShopFeed.Pokekort do
  @moduledoc """
  Reads pokekort.se's catalogue (`feed_path`), a page of the shop's own
  platform that holds every product it sells.

  A tile carries the product's link (its id), title, photo and price
  ("2 099 kr"), and "Slutsåld" (sold out) over the photo of a product that
  cannot be bought. The page also holds the records the tiles were made from,
  in its script; they alone state a product's stock, kind and language, which
  the title may leave out: a booster titled with its set alone gets the word
  "Booster Pack", and one in another language than English that its title does
  not mark gets that language. Accessories are left out by their kind. The
  listing carries no EAN.

  The page fails the fetch unless its tiles and records are the same products
  and agree on prices and on what is in stock, and when a sealed product
  cannot be read. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @product_path ~r|\A/kort/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\z|
  # Each field is final once found (atomic groups), so a page without one ends
  # the search instead of running into the regex's match limit.
  @record ~r/\{id:"([0-9a-f-]{36})",seller_id:(?>.*?,stock:(\d+),)(?>.*?,language:"([^"]*)",)(?>.*?,price_ore:(\d+),)(?>.*?,product_type:"([^"]*)")/s
  @price ~r/\A(\d{1,3}(?: \d{3})*) kr\z/
  # The marks the matcher reads as a language; "(ETB)" is none.
  @language_mark ~r/\((?:ENG|JPN?|CHN|CN|KOR|KR)\)/
  @accessory "tillbehor"

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, document} <-
           HtmlListing.page(shop, shop.feed_path, req_options, pause_ms: @pause_ms),
         {:ok, products} <- products(document) do
      {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
    end
  end

  defp products(document) do
    tiles = document |> Floki.find("a[href^='/kort/']") |> Enum.map(&tile/1)
    records = records(document)

    cond do
      tiles == [] or Enum.any?(tiles, &is_nil(&1.id)) ->
        {:error, :unrecognised_listing}

      MapSet.new(tiles, & &1.id) != MapSet.new(Map.keys(records)) ->
        {:error, {:incomplete_listing, length(tiles), map_size(records)}}

      true ->
        tiles
        |> Enum.map(&product(&1, records[&1.id]))
        |> Enum.reject(&(&1.kind == @accessory))
        |> check()
    end
  end

  defp check(products) do
    case Enum.find(products, &(is_nil(&1.title) or is_nil(&1.price) or is_nil(&1.in_stock))) do
      nil when products != [] -> {:ok, products}
      nil -> {:error, :unrecognised_listing}
      product -> {:error, {:unreadable_product, product.id}}
    end
  end

  # The records are written as a script, not as JSON.
  defp records(document) do
    script = document |> Floki.find("script") |> Floki.text(js: true)

    for [_, id, stock, language, ore, kind] <- Regex.scan(@record, script), into: %{} do
      {id,
       %{
         in_stock: String.to_integer(stock) > 0,
         language: language,
         ore: String.to_integer(ore),
         kind: kind
       }}
    end
  end

  defp tile(node) do
    path = node |> Floki.attribute("href") |> List.first()

    %{
      id: product_id(path),
      path: path,
      title: node |> HtmlListing.first("h3") |> HtmlListing.text(),
      image: HtmlListing.attr(node, "img", "src"),
      price: node |> Floki.find("span") |> Enum.find_value(&price/1),
      sold_out: node |> Floki.find("span") |> Enum.any?(&(HtmlListing.text(&1) == "Slutsåld"))
    }
  end

  defp product(tile, record) do
    Map.merge(tile, %{
      title: title(tile.title, record),
      kind: record.kind,
      # Nil when the tile and the record disagree.
      price: if(tile.price && String.to_integer(tile.price) * 100 == record.ore, do: tile.price),
      in_stock: if(record.in_stock != tile.sold_out, do: record.in_stock)
    })
  end

  defp title(nil, _record), do: nil

  defp title(title, record) do
    title =
      if record.kind == "booster" and not Matcher.sealed_title?(title),
        do: title <> " Booster Pack",
        else: title

    if record.language in ["", "Engelska"] or Regex.match?(@language_mark, title),
      do: title,
      else: "#{title} (#{record.language})"
  end

  defp product_id(path) do
    case Regex.run(@product_path, path || "") do
      [_, id] -> id
      nil -> nil
    end
  end

  defp price(span) do
    case Regex.run(@price, HtmlListing.text(span) || "") do
      [_, price] -> String.replace(price, " ", "")
      nil -> nil
    end
  end
end
