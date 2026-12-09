defmodule TcgCheap.Sealed.ShopFeed.Quickbutik do
  @moduledoc """
  Reads the category listing of a Quickbutik storefront (a server-rendered shop
  whose tiles are `div.product` elements). A shop entry names its Pokémon
  categories in `listing_paths` (or the one in `feed_path`); page `n` of a
  listing is `?page=n` (page 1 is the listing itself), and every path is a
  listing of its own with its own total, its products de-duplicated across
  paths by their shop id.

  Each page embeds the platform's `pagination` object
  (`total_page_count`, `current_page`, `total_product_count`). The fetch fails
  when page 1 has no such object with all three numbers, when a page's
  `current_page` is not the page asked, when the page count or the total
  changes between pages, or when the distinct product ids read over all pages
  are not the total; a page that adds no product before the total is
  `:empty_page`. The page limit is checked before each request.

  A tile gives its id (`data-pid`), its title (`data-s-title`, HTML-unescaped),
  its price and its stock. Three themes are read, each decided from its own
  markers and a page that shows none of them fails the fetch:

    * "nova": the selling price is the `span.product-price` and the stock is a
      `span` with a non-empty `data-in-stock-text` (in stock) or the
      `span.text-soldout` ("Ej i lager", sold out);
    * "orion"/"swift": the selling price is the `span.product-price` and the
      stock is a `span` with `data-in-stock-text` (in stock); a tile with no
      such span states no stock and is skipped;
    * "lua": the selling price is the `span.text-accent` or
      `span.text-discounted-price` and the stock is the cart button
      (`button[aria-label="Lägg i varukorg"]`, in stock) or its sold-out link
      ("Ej tillgänglig"). Images are the lazy `ix-src`.

  A reduced tile shows the crossed-out price beside the selling one; the price
  read is the selling one, and it must equal the tile's `data-s-price` (or
  `data-price`) amount. A tile whose two prices differ, or whose price cannot be
  read, is skipped and counted rather than stored at a guessed price.

  Pre-orders are never in stock: a tile whose title or text marks it as one
  (`TcgCheap.Sealed.Matcher.preorder_title?/1`, "Släpps", "Kommer snart") is a
  pre-order. A tile marked "Ej i lager" is out of stock; a tile of a theme that
  states no sold-out marker and no in-stock one is skipped and counted, not
  guessed. Product links must be paths on the shop's host, photos the shop's CDN.

  The categories mix plush toys, sleeves, binders, single and graded cards,
  repacks, live-break slots and other games, so a product counts when its title
  names a sealed product (`TcgCheap.Sealed.Matcher.sealed_title?/1`) and names
  nothing the matcher excludes (damaged, opened or used copies, lots, repacks,
  singles and accessories); a title or link the shop marks as damaged is
  dropped too. The matcher's own exclusion rules and edition qualifiers keep
  those apart from the English catalogue products; a title naming "Japansk",
  "Koreansk", "Kinesisk" or a Japanese set code never matches an English one.
  See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @spaces ~r/[\s\x{a0}]+/u
  @price ~r/\A([0-9]{1,7})(?:[.,]([0-9]{1,2}))?\z/u
  @shown_price ~r/\A([0-9]{1,7})(?:[.,]([0-9]{1,2}))?kr\z/iu
  @pagination ~r/"pagination":\{[^{}]*\}/u
  @currency ~r/currency: '([A-Z]{3})'/u
  @page_count ~r/"total_page_count":([0-9]+)/u
  @current_page ~r/"current_page":([0-9]+)/u
  @product_count ~r/"total_product_count":"?([0-9]+)"?/u
  @image_hosts ["cdn.quickbutik.com"]
  # Pre-order marks the shared matcher does not know: a Swedish release date
  # ("Släpps 2026-…") and "Kommer snart", compared as normalized whole words.
  @preorder_words ["slapps", "kommer snart"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read_paths(paths(shop), &read_listing(shop, &1, req_options)) do
      products = Enum.reject(products, &ShopFeed.excluded_slug?(shop, &1.path))
      {:ok, HtmlListing.offers(shop, products, &sealed?/1)}
    end
  end

  @impl true
  def image_hosts(_shop), do: @image_hosts

  defp paths(%Shop{listing_paths: [_ | _] = paths}), do: paths
  defp paths(%Shop{feed_path: path}), do: [path]

  defp sealed?(title), do: Matcher.sealed_title?(title) and not Matcher.excluded?(title)

  # -- Pages -----------------------------------------------------------------

  defp read_listing(shop, path, req_options) do
    read_pages(shop, path, req_options, 1, nil, %{}, [])
  end

  defp read_pages(shop, path, req_options, number, first, ids, acc) do
    with :ok <- within_limit(number, shop.max_pages),
         {:ok, page} <- request(shop, path, req_options, number),
         :ok <- check_page(page, number, first) do
      ids = Enum.reduce(page.products, ids, &put_id(&2, &1.id))
      acc = Enum.reverse(page.products, acc)
      read = map_size(ids)

      Logger.debug(fn ->
        "quickbutik #{shop.key} #{path} page #{number}: #{length(page.products)} tiles, " <>
          "#{page.total} listed, #{read} ids so far"
      end)

      cond do
        read > page.total -> {:error, {:incomplete_listing, read, page.total}}
        number >= page.pages -> finish(ids, page.total, acc)
        true -> read_pages(shop, path, req_options, number + 1, first || page, ids, acc)
      end
    end
  end

  defp put_id(ids, id) when is_binary(id) and id != "", do: Map.put(ids, id, true)
  defp put_id(ids, _id), do: ids

  defp finish(ids, total, acc) do
    read = map_size(ids)

    if read == total,
      do: {:ok, Enum.reverse(acc)},
      else: {:error, {:incomplete_listing, read, total}}
  end

  defp within_limit(number, max_pages) when number > max_pages, do: {:error, :too_many_pages}
  defp within_limit(_number, _max_pages), do: :ok

  defp check_page(page, number, first) do
    cond do
      page.page != number -> {:error, :pagination_changed}
      not consistent?(page, first) -> {:error, :pagination_changed}
      page.pages < number -> {:error, :pagination_changed}
      page.products == [] and page.total > 0 -> {:error, :empty_page}
      true -> :ok
    end
  end

  # Every page of a listing must repeat its first page's page count and total.
  defp consistent?(_page, nil), do: true
  defp consistent?(page, first), do: page.pages == first.pages and page.total == first.total

  defp request(shop, path, req_options, number) do
    with {:ok, response} <- ShopFeed.get(shop, page_path(path, number), [], req_options),
         {:ok, document} <- ShopFeed.html(response) do
      parse_page(shop, document)
    end
  end

  defp page_path(path, 1), do: path
  defp page_path(path, number), do: "#{path}?page=#{number}"

  defp parse_page(shop, document) do
    tiles =
      document
      |> Floki.find("div.product")
      |> Enum.filter(&readable_tile?/1)

    with {:ok, pagination} <- pagination(document),
         {:ok, theme} <- theme(tiles),
         :ok <- stated_currency(shop, document) do
      {:ok,
       %{
         page: pagination.page,
         pages: pagination.pages,
         total: pagination.total,
         products: Enum.map(tiles, &tile(shop, theme, &1))
       }}
    else
      :error -> {:error, :unrecognised_listing}
      {:error, _reason} = error -> error
    end
  end

  # A page that states its prices in another currency than the shop's own is no
  # price of this shop. Two of the three themes never name one, so a page that
  # names none is read as the shop's own.
  defp stated_currency(shop, document) do
    expected = shop.currency

    case currency(document) do
      ^expected ->
        :ok

      nil ->
        :ok

      other ->
        Logger.warning("quickbutik #{shop.key} served prices in #{other}, not #{shop.currency}")

        {:error, {:wrong_currency, other}}
    end
  end

  # The currency the page's prices are in: the storefront's currency switcher
  # names it, and its analytics config repeats it.
  defp currency(document) do
    dropdown = document |> Floki.find("#currencyDropdown") |> Floki.text() |> String.trim()

    if dropdown == "", do: script_currency(document), else: dropdown
  end

  defp script_currency(document) do
    document
    |> Floki.find("script")
    |> Enum.find_value(fn script ->
      case Regex.run(@currency, Floki.raw_html(script)) do
        [_, code] -> code
        nil -> nil
      end
    end)
  end

  # The platform's own pagination, in the page's store JSON. It is present on
  # every page of a paged listing; a category with pagination turned off states
  # null in all three fields, which is no proof of completeness and fails the
  # fetch like a missing object.
  defp pagination(document) do
    script =
      document
      |> Floki.find("script")
      |> Enum.map(&Floki.raw_html/1)
      |> Enum.find(&String.contains?(&1, "\"pagination\":"))

    with script when is_binary(script) <- script,
         [object] <- Regex.run(@pagination, script),
         [_, pages] <- Regex.run(@page_count, object),
         [_, page] <- Regex.run(@current_page, object),
         [_, total] <- Regex.run(@product_count, object) do
      {:ok,
       %{
         pages: String.to_integer(pages),
         page: String.to_integer(page),
         total: String.to_integer(total)
       }}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  # A tile the listing's own template renders with a handlebars expression is
  # not a product; neither is a div.product without a product id.
  defp readable_tile?(tile) do
    id = attribute(tile, "data-pid")
    class = class(tile)

    is_binary(id) and id != "" and
      not String.contains?(class, "{{") and
      not String.contains?(class, "${") and
      not String.contains?(Floki.text(tile), "{{")
  end

  # -- Themes ----------------------------------------------------------------

  defp theme([]), do: {:ok, nil}

  defp theme(tiles) do
    case for(theme <- [:lua, :nova, :swift], present?(tiles, theme), do: theme) do
      [theme] -> {:ok, theme}
      _none_or_several -> :error
    end
  end

  defp present?(tiles, theme), do: Enum.any?(tiles, &marker?(&1, theme))

  defp marker?(tile, :lua), do: attribute(tile, "data-price") != nil

  defp marker?(tile, :nova),
    do: Floki.find(tile, "form.qs-cart") != [] or Floki.find(tile, "span.text-soldout") != []

  defp marker?(tile, :swift), do: Floki.find(tile, "svg.icon-list-cart") != []

  # -- Products --------------------------------------------------------------

  defp tile(shop, theme, tile) do
    availability = availability(theme, tile)

    %{
      id: attribute(tile, "data-pid"),
      title: attribute(tile, "data-s-title"),
      path: product_path(shop, tile),
      image: image(tile),
      price: price(theme, tile),
      in_stock: availability.in_stock,
      preorder: availability.preorder
    }
  end

  # A product link is a path on the shop's host: relative, or absolute HTTPS on
  # it. A tile linking anywhere else is no product of this shop.
  defp product_path(shop, tile) do
    with href when is_binary(href) <- first_href(tile),
         %URI{path: "/" <> _rest = path, host: host, scheme: scheme, port: port} <-
           URI.parse(href),
         true <- is_nil(host) or (scheme == "https" and host == shop.host and port == 443) do
      path
    else
      _ -> nil
    end
  end

  defp first_href(tile) do
    tile |> Floki.find("a") |> Enum.find_value(&attribute(&1, "href"))
  end

  defp image(tile) do
    src = HtmlListing.attr(tile, "img", "ix-src") || HtmlListing.attr(tile, "img", "src")

    if is_binary(src) and String.starts_with?(src, "https://"), do: src
  end

  # The charged price: the tile's own amount and the selling price shown beside
  # any crossed-out one must agree; a tile where they do not is no price.
  defp price(theme, tile) do
    with {:ok, stated} <- amount(attribute(tile, "data-s-price") || attribute(tile, "data-price")),
         {:ok, shown} <- shown_price(theme, tile),
         true <- Decimal.equal?(stated, shown) do
      Decimal.to_string(shown)
    else
      _ -> nil
    end
  end

  defp amount(nil), do: :error

  defp amount(text) do
    case Regex.run(@price, String.replace(text, @spaces, "")) do
      [_, whole] -> {:ok, Decimal.new(whole)}
      [_, whole, cents] -> {:ok, Decimal.new(whole <> "." <> cents)}
      nil -> :error
    end
  end

  defp shown_price(:lua, tile) do
    node =
      HtmlListing.first(tile, "span.text-accent") ||
        HtmlListing.first(tile, "span.text-discounted-price")

    price_text(node)
  end

  defp shown_price(_theme, tile), do: price_text(HtmlListing.first(tile, "span.product-price"))

  defp price_text(nil), do: :error

  defp price_text(node) do
    case Regex.run(@shown_price, String.replace(Floki.text(node), @spaces, "")) do
      [_, whole] -> {:ok, Decimal.new(whole)}
      [_, whole, cents] -> {:ok, Decimal.new(whole <> "." <> cents)}
      nil -> :error
    end
  end

  defp availability(theme, tile) do
    if preorder?(tile),
      do: %{in_stock: false, preorder: true},
      else: %{in_stock: stock(theme, tile), preorder: false}
  end

  # A pre-order is never in stock, whatever button the theme renders.
  defp preorder?(tile) do
    text = tile |> Floki.text(sep: " ") |> Matcher.normalize()
    padded = " " <> text <> " "

    Matcher.preorder_title?(text) or
      Enum.any?(@preorder_words, &String.contains?(padded, " " <> &1 <> " "))
  end

  defp stock(:nova, tile) do
    cond do
      in_stock_marker?(tile) -> true
      Floki.find(tile, "span.text-soldout") != [] -> false
      true -> nil
    end
  end

  defp stock(:swift, tile), do: if(in_stock_marker?(tile), do: true)

  defp stock(:lua, tile) do
    cond do
      labelled?(tile, "button", "Lägg i varukorg") -> true
      labelled?(tile, "a", "Ej tillgänglig") -> false
      true -> nil
    end
  end

  defp in_stock_marker?(tile) do
    tile
    |> Floki.find("span")
    |> Enum.any?(
      &(is_binary(attribute(&1, "data-in-stock-text")) and
          attribute(&1, "data-in-stock-text") != "")
    )
  end

  # The "lua" theme renders its sold-out link with the attribute misspelled
  # ("area-label"); both spellings are read.
  defp labelled?(tile, tag, label) do
    tile
    |> Floki.find(tag)
    |> Enum.any?(&(attribute(&1, "aria-label") == label or attribute(&1, "area-label") == label))
  end

  defp class(node), do: node |> Floki.attribute("class") |> Enum.join(" ")

  # A tile without the attribute read is unreadable, not a crash:
  # `Floki.attribute/2` has no clause for nil.
  defp attribute(nil, _name), do: nil

  defp attribute(node, name), do: node |> Floki.attribute(name) |> List.first()
end
