defmodule TcgCheap.Sealed.ShopFeed.StackrTcg do
  @moduledoc """
  Reads StackR TCG (stackrtcg.com, Derby), a shop of its own make whose one
  page (`feed_path`) lists everything it has in stock.

  A tile (`article.product-card`) carries the product's id, link, name, photo
  and price ("£54.99"), its kind and language ("Booster box · Simplified
  Chinese") and a badge with its stock ("4 in stock"). The name is often a
  set's alone, so the title gets the kind, and the language unless it is
  English. Both are put in words `TcgCheap.Sealed.Matcher` reads: in "Gem Pack
  Vol. 7 Single booster pack" it takes "single" for a single card, and
  "Simplified Chinese" asks for a product named "S-Ch", which a set sold only
  in that language does not have.

  The page also holds the stock of every product the shop knows, sold out ones
  included, as JSON (`#storefront-stock`). It proves the list complete: the page
  fails the fetch unless its tiles are at least the products that record has in
  stock and each badge says what the record does. "Sold out", "Coming soon" and
  "Awaiting stock" are the shop's words for a product it does not have; any
  other badge fails the page, as do a tile that cannot be read, a product whose
  stock the record does not know and a record the shop marks as last known
  instead of current.

  A product's id can be longer than a shop product id may be, so an offer's id
  is a hash of it. The page carries no EAN. See `TcgCheap.Sealed.ShopFeed` for
  the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Matcher, Shop}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  @price ~r/\A£([0-9]{1,3}(?:,?[0-9]{3})*\.[0-9]{2})\z/u
  @in_stock ~r/\A([0-9]{1,5}) in stock\z/
  @not_in_stock ["Sold out", "Coming soon", "Awaiting stock"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, document} <-
           HtmlListing.page(shop, shop.feed_path, req_options, pause_ms: @pause_ms),
         {:ok, stock} <- stock(document),
         {:ok, products} <- products(document, stock) do
      {:ok, HtmlListing.offers(shop, products, &Matcher.sealed_title?/1)}
    end
  end

  # How many pieces of each product the shop has, by the product's id.
  defp stock(document) do
    script = document |> HtmlListing.first("script#storefront-stock") |> List.wrap()

    case script |> Floki.text(js: true) |> Jason.decode() do
      {:ok, %{"lastKnown" => true}} ->
        {:error, :stale_stock}

      {:ok, %{"stock" => %{} = stock}} when stock != %{} ->
        quantities = Enum.map(stock, &quantity/1)

        if Enum.all?(quantities),
          do: {:ok, Map.new(quantities)},
          else: {:error, :unrecognised_listing}

      _ ->
        {:error, :unrecognised_listing}
    end
  end

  defp quantity({id, %{"status" => "in_stock", "quantity" => quantity}})
       when is_integer(quantity),
       do: {id, quantity}

  defp quantity({id, %{"status" => "out_of_stock"}}), do: {id, 0}
  # The shop also knows an "unknown" state, which proves nothing.
  defp quantity(_unclear), do: nil

  defp products(document, stock) do
    products = document |> Floki.find("article.product-card") |> Enum.map(&product(&1, stock))
    listed = MapSet.new(products, & &1[:slug])
    stocked = for {id, quantity} <- stock, quantity > 0, into: MapSet.new(), do: id

    cond do
      not Enum.all?(products) -> {:error, :unrecognised_listing}
      MapSet.subset?(stocked, listed) -> {:ok, products}
      true -> {:error, {:incomplete_listing, MapSet.size(listed), MapSet.size(stocked)}}
    end
  end

  # nil for a tile that cannot be read or that the shop's record contradicts.
  defp product(tile, stock) do
    slug = tile |> Floki.attribute("data-product") |> List.first()

    with {:ok, quantity} <- Map.fetch(stock, slug),
         ^quantity <- tile |> text(".product-stock-badge, .arrival-sticker") |> badge(),
         name when is_binary(name) <- text(tile, "h3"),
         "/" <> _ = path <- HtmlListing.attr(tile, "h3 a", "href"),
         [kind, _ | _] = details <- String.split(text(tile, ".product-info p") || "", " · "),
         [_, price] <- Regex.run(@price, text(tile, "strong.price") || "") do
      %{
        slug: slug,
        id: hash(slug),
        title: title(name, kind, List.last(details)),
        path: path,
        image: HtmlListing.attr(tile, "img", "src"),
        price: String.replace(price, ",", ""),
        in_stock: quantity > 0
      }
    else
      _ -> nil
    end
  end

  defp badge(text) when text in @not_in_stock, do: 0

  defp badge(text) do
    case Regex.run(@in_stock, text || "") do
      [_, quantity] -> String.to_integer(quantity)
      nil -> :unknown
    end
  end

  defp title(name, "Single booster pack", language), do: title(name, "Booster pack", language)
  defp title(name, kind, "Simplified Chinese"), do: title(name, kind, "Chinese")

  # "Binder Collection - 30th Celebration" already names its kind.
  defp title(name, kind, language) do
    named? = String.contains?(String.downcase(name), String.downcase(kind))
    title = if named?, do: name, else: "#{name} #{kind}"
    if language == "English", do: title, else: "#{title} (#{language})"
  end

  defp text(tile, selector), do: tile |> HtmlListing.first(selector) |> HtmlListing.text()

  defp hash(slug),
    do: :sha256 |> :crypto.hash(slug) |> Base.encode16(case: :lower) |> binary_part(0, 32)
end
