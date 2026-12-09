defmodule TcgCheap.Sealed.ShopFeed.Quickbutik do
  @moduledoc """
  Reads the category listing of a Quickbutik storefront (a server-rendered shop
  whose tiles are `div.product` elements). A shop entry names its Pokémon
  categories in `listing_paths` (or the one in `feed_path`); page `n` of a
  listing is `?page=n&sort=pid_0`, and every path is a listing of its own with
  its own total, its products de-duplicated across paths by their shop id.

  Each page embeds the platform's `pagination` object with its page count, the
  page it is, the product total and the listing's own sort key. The fetch fails
  when page 1 has no such object with all four, when a page's `current_page` is
  not the page asked for, when the page count or the total changes between
  pages, when the listing announces more pages than the shop's `max_pages`, when
  a page is served in another order than the one asked for, or when the distinct
  product ids read over all pages are not the total; a page that adds no product
  before the total is `:empty_page`, and a page whose products are none of them
  readable (nor a recognised sold-out tile) fails as `:unrecognised_listing`
  instead of being skipped. The page walk, the limit and the completeness check
  are `TcgCheap.Sealed.ShopFeed.HtmlListing.read/3`; the limit is judged from
  page 1's stated count before any later page is requested.

  Every page is requested in one pinned order, product id (`sort=pid_0`), the
  order key the platform's own listing script puts in the URL and one saved
  page's default. A total order is what keeps a tie from reshuffling a product
  from one page to another between requests; a page that states another order
  fails the fetch rather than reading as an incomplete listing. (The parameter
  and the key are the page's own; no page was requested to re-confirm them.)

  A tile gives its id (`data-pid`), its title (`data-s-title`, which the HTML
  parser has already unescaped) and its price. Three themes are read. The theme
  is decided per page, in the order of how specific its marker is — "lua" by a
  tile's `data-price`, "swift" (the orion template) by its cart icon, "nova" by
  its cart form or, on a page of sold-out tiles only, its sold-out class — and a
  page showing none of them fails the fetch. Because the order decides, another
  theme's sold-out class on a lua or swift page cannot make that page
  unreadable.

    * "nova": the selling price is the `span.product-price`; in stock is the
      shop's stock span whose printed text is its own `data-in-stock-text`
      label, sold out is `span.text-soldout` ("Ej i lager");
    * "swift": the same price and the same stock span; a swift tile with no
      stock span states no stock and is skipped, as its sold-out markup was
      never seen;
    * "lua": the selling price is the `span.text-accent` or
      `span.text-discounted-price` (never the crossed-out one beside it), and
      the stock is the cart button (`button[aria-label="Lägg i varukorg"]`, in
      stock) or its sold-out link ("Ej tillgänglig"). Images are the lazy
      `ix-src`.

  The stock is read from what the tile prints, never from an attribute alone: a
  span carrying `data-in-stock-text` counts as in stock only when its text is
  that label (with or without its period), and any known sold-out marker of any
  theme in the tile — `span.text-soldout`, "Ej tillgänglig", or a span, link or
  button printing "Ej i lager", "Slut i lager", "Slutsåld" or "Tillfälligt
  slut" — makes it out of stock. A tile with both is not read (skipped and
  counted, never taken as in stock). A tile a theme cannot state either way is
  skipped and counted, not assumed out of stock. A sold-out or pre-order tile
  that shows no price is no offer (every offer has a price) and is counted
  apart, quietly: that is a normal state of the listing, not a broken tile, and
  it raises no "invalid products" warning. Such a product therefore has no offer
  while it is sold out, and none is kept as unavailable in its place. A tile that
  says it is in stock but shows no readable price is a broken read and counts as
  an invalid product.

  A reduced tile shows the crossed-out price beside the selling one; the price
  read is the selling one, and it must equal the tile's `data-s-price` (or
  `data-price`) amount. A tile whose two prices differ, or whose price cannot be
  read, is skipped and counted rather than stored at a guessed price. The shown
  price must say kronor ("279 kr", "2 499 kr", or "SEK"). That is the only unit
  check where a page names no currency (Swepoke's listing), and the check is
  partial by nature: "kr" is also the Norwegian and Danish krone, and the bot
  keeps no session, so a foreign rendering would have to be served unasked.
  Where a page does name a currency (its switcher, else its scripts), it must be
  the shop's own.

  Pre-orders are never in stock, whatever button the theme renders. The shared
  matcher's pre-order words are read from the tile's text and from the product's
  URL slug, where a shop keeps them after dropping the mark from a released
  title ("forhandsbokning", "forbestallning", "forbokning", "preorder",
  "pre-order"); a tile that says "Släpps" or "Kommer snart", or whose title
  holds a release word followed by a date ("RELEASE DEC 10"), is one too.

  Product links must be paths on the shop's host, photos the shop's CDN.

  The categories mix plush toys, sleeves, binders, single and graded cards,
  repacks, live-break slots and other games, so a product counts when its title
  names a sealed product (`TcgCheap.Sealed.Matcher.sealed_title?/1`) and names
  nothing the matcher excludes (damaged or opened copies, lots, repacks,
  singles and accessories); the shop's own `excluded_title_phrases` drop the
  damaged, B-stock and ambiguous titles it marks ("b vara", "bvara"), in the
  title or the slug, and are not shared with other shops. The matcher's edition
  qualifiers keep Japanese, Korean and Chinese products apart from the English
  catalogue: a title naming "Japansk", "Koreansk", "Kinesisk" or a Japanese set
  code never matches an English product. See `TcgCheap.Sealed.ShopFeed` for the
  shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @spaces ~r/[\s\x{a0}]+/u
  @amount ~r/\A([0-9]{1,7})(?:[.,]([0-9]{1,2}))?(?:kr|sek)?\.?\z/iu
  @kronor ~r/(?:kr|sek)\.?\z/iu
  @pagination ~r/"pagination":\{[^{}]*\}/u
  @currency ~r/currency: '([A-Z]{3})'/u
  @page_count ~r/"total_page_count":([0-9]+)/u
  @current_page ~r/"current_page":([0-9]+)/u
  @product_count ~r/"total_product_count":"?([0-9]+)"?/u
  @sort ~r/"sort":"([^"]*)"/u
  @image_hosts ["cdn.quickbutik.com"]
  # The order every page is asked for: product id, a total order, so no tie can
  # reshuffle a product from one page to another. The platform's listing script
  # sets the listing's `sort` parameter from its order selector, and one saved
  # page's own default is this key.
  @order "pid_0"
  # The Swedish sold-out labels the themes print.
  @sold_out_labels [
    "ej i lager",
    "ej tillganglig",
    "slut i lager",
    "slutsald",
    "tillfalligt slut"
  ]
  # Pre-order marks the shared matcher does not know: a Swedish release date
  # ("Släpps 2026-…") and "Kommer snart", all normalized.
  @preorder_words ["slapps", "kommer snart"]
  @release ~r/\brelease\b[^0-9]{0,15}[0-9]{1,2}\b/u

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, products} <-
           HtmlListing.read_paths(paths(shop), &read_listing(shop, &1, req_options)) do
      products = Enum.reject(products, &ShopFeed.excluded_slug?(shop, &1.path))
      {:ok, HtmlListing.offers(shop, priced(shop, products), &sealed?/1)}
    end
  end

  @impl true
  def image_hosts(_shop), do: @image_hosts

  defp paths(%Shop{listing_paths: [_ | _] = paths}), do: paths
  defp paths(%Shop{feed_path: path}) when is_binary(path) and path != "", do: [path]
  # A shop with no path configured reads nothing rather than the empty path.
  defp paths(_shop), do: []

  defp sealed?(title), do: Matcher.sealed_title?(title) and not Matcher.excluded?(title)

  # An offer needs a price and a known stock state. A sold-out or pre-order tile
  # that shows no price is no offer (every offer has a price), and neither is a
  # tile whose theme states no stock; both are counted here and dropped before
  # `offers/3`, quietly, because a sold-out product without a shown price is a
  # normal state of the listing, not a broken tile. They still proved the
  # listing complete. A tile that says it is in stock but shows no readable
  # price is not dropped here: it reaches `offers/3` as invalid, so a broken
  # price stays visible.
  defp priced(shop, products) do
    {offers, skipped} =
      Enum.split_with(
        products,
        &(is_boolean(&1.in_stock) and (is_binary(&1.price) or &1.in_stock))
      )

    no_price = Enum.count(skipped, &is_nil(&1.price))
    no_stock = length(skipped) - no_price

    if skipped != [] do
      Logger.debug(fn ->
        "quickbutik #{shop.key}: #{no_price} without a shown price, " <>
          "#{no_stock} without a known stock state"
      end)
    end

    offers
  end

  # -- Pages -----------------------------------------------------------------

  defp read_listing(shop, path, req_options),
    do: HtmlListing.read(&request(shop, path, req_options, &1), shop.max_pages)

  defp request(shop, path, req_options, number) do
    with {:ok, response} <- ShopFeed.get(shop, page_path(path, number), [], req_options),
         {:ok, document} <- ShopFeed.html(response) do
      parse_page(shop, document)
    end
  end

  # Every page is asked for in the pinned order (see `@order`), so the listing
  # cannot hand out another one; page 1 states the total and the page count.
  defp page_path(path, number) do
    separator = if String.contains?(path, "?"), do: "&", else: "?"
    path <> separator <> "page=" <> Integer.to_string(number) <> "&sort=" <> @order
  end

  defp parse_page(shop, document) do
    tiles =
      document
      |> Floki.find("div.product")
      |> Enum.filter(&readable_tile?/1)

    with {:ok, pagination} <- pagination(document),
         :ok <- pinned_order(pagination.sort),
         {:ok, theme} <- theme(tiles),
         :ok <- stated_currency(shop, document) do
      products = Enum.map(tiles, &tile(shop, theme, &1))

      {:ok,
       %{
         number: pagination.page,
         last: pagination.pages,
         total: pagination.total,
         products: products,
         recognised: Enum.all?(products, &described?/1)
       }}
    else
      :error -> {:error, :unrecognised_listing}
      {:error, _reason} = error -> error
    end
  end

  # A listing served in another order than the one asked for cannot be trusted
  # to be complete over its pages, whatever it states.
  defp pinned_order(@order), do: :ok

  defp pinned_order(sort) do
    Logger.warning("quickbutik listing served in order #{inspect(sort)}, not #{@order}")
    {:error, {:unexpected_order, sort}}
  end

  # A tile this reader knows even without a price: identity (id, title, path)
  # plus a stock state, with the price only where one is shown (an in-stock
  # tile must show one). `HtmlListing.check_products/1` accepts a page when at
  # least one tile is readable or the page is recognised; a page of sold-out
  # tiles with no prices is recognised, while a page whose tiles are all
  # unreadable fails as `:unrecognised_listing`.
  defp described?(product) do
    Enum.all?([:id, :title, :path], &is_binary(product[&1])) and is_boolean(product.in_stock) and
      (is_binary(product.price) or product.in_stock == false)
  end

  # A page that states its prices in another currency than the shop's own is no
  # price of this shop. A page that names none is read as the shop's own (the
  # price's kronor unit is checked on every tile).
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
  # names it, and its analytics config repeats it (Shinycards' only statement).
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
  # null in all fields, which is no proof of completeness and fails the fetch
  # like a missing object.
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
         [_, total] <- Regex.run(@product_count, object),
         [_, sort] <- Regex.run(@sort, object),
         true <- sort != "" do
      {:ok,
       %{
         pages: String.to_integer(pages),
         page: String.to_integer(page),
         total: String.to_integer(total),
         sort: sort
       }}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  # A `div.product` without a product id is no product of the listing; the
  # platform renders no tile without one.
  defp readable_tile?(tile) do
    id = attribute(tile, "data-pid")
    is_binary(id) and id != ""
  end

  # -- Themes ----------------------------------------------------------------

  defp theme([]), do: {:ok, nil}

  # A theme is decided by a marker its pages always render, in order of how
  # specific it is: a lua tile owns its price in `data-price`, a swift one shows
  # its cart icon, and the rest is nova, whose cart form (or, on a page of
  # sold-out tiles only, sold-out class) is what a nova page always renders.
  # Because the order decides, a sold-out class of another theme in a swift or
  # lua page cannot make that page unrecognisable.
  defp theme(tiles) do
    cond do
      present?(tiles, :lua) -> {:ok, :lua}
      present?(tiles, :swift) -> {:ok, :swift}
      present?(tiles, :nova) -> {:ok, :nova}
      true -> :error
    end
  end

  defp present?(tiles, theme), do: Enum.any?(tiles, &marker?(&1, theme))

  defp marker?(tile, :lua), do: attribute(tile, "data-price") != nil
  defp marker?(tile, :swift), do: Floki.find(tile, "svg.icon-list-cart") != []

  defp marker?(tile, :nova),
    do: Floki.find(tile, "form.qs-cart") != [] or Floki.find(tile, "span.text-soldout") != []

  # -- Products --------------------------------------------------------------

  defp tile(shop, theme, tile) do
    path = product_path(shop, tile)
    availability = availability(theme, tile, path)

    %{
      id: attribute(tile, "data-pid"),
      title: attribute(tile, "data-s-title"),
      path: path,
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
  # any crossed-out one must agree; a tile where they do not is no price. The
  # shown one must carry kronor, the only unit a page that names no currency is
  # trusted by.
  defp price(theme, tile) do
    with {:ok, stated} <- amount(attribute(tile, "data-s-price") || attribute(tile, "data-price")),
         {:ok, shown} <- shown_price(theme, tile),
         true <- Decimal.equal?(stated, shown) do
      Decimal.to_string(shown)
    else
      _ -> nil
    end
  end

  defp shown_price(theme, tile) do
    node =
      case theme do
        :lua ->
          HtmlListing.first(tile, "span.text-accent") ||
            HtmlListing.first(tile, "span.text-discounted-price")

        _nova_or_swift ->
          HtmlListing.first(tile, "span.product-price")
      end

    with node when node != nil <- node,
         text when is_binary(text) <- HtmlListing.text(node),
         true <- Regex.match?(@kronor, text) do
      amount(text)
    end
  end

  defp amount(nil), do: :error

  defp amount(text) do
    case Regex.run(@amount, String.replace(text, @spaces, "")) do
      [_, whole] -> {:ok, Decimal.new(whole)}
      [_, whole, cents] -> {:ok, Decimal.new(whole <> "." <> cents)}
      nil -> :error
    end
  end

  defp availability(theme, tile, path) do
    if preorder?(tile, path) do
      %{in_stock: false, preorder: true}
    else
      case {sold_out?(tile), in_stock?(theme, tile)} do
        {true, true} -> %{in_stock: nil, preorder: false}
        {true, false} -> %{in_stock: false, preorder: false}
        {false, true} -> %{in_stock: true, preorder: false}
        {false, false} -> %{in_stock: nil, preorder: false}
      end
    end
  end

  # A pre-order is never in stock, whatever button the theme renders. The
  # shared matcher knows the shops' pre-order words (Swedish "Förhandsbokning",
  # "Förhandsbeställning", "Förbeställning", "Förboka", English "pre-order"),
  # so its test runs on the tile's text and on the product's URL slug, where the
  # shop keeps the word after dropping it from a released title.
  defp preorder?(tile, path) do
    title = attribute(tile, "data-s-title") || ""
    text = Floki.text(tile, sep: " ")
    normalized = Matcher.normalize(title <> " " <> text)

    Matcher.preorder_title?(title <> " " <> text) or
      Matcher.preorder_title?(to_string(path)) or
      Enum.any?(@preorder_words, &String.contains?(" " <> normalized <> " ", " " <> &1 <> " ")) or
      Regex.match?(@release, normalized)
  end

  # The stock a tile prints. A theme's in-stock state is its own marker: lua's
  # buy button, else the stock span whose visible text is the shop's in-stock
  # label. The sold-out labels of every theme are read together, so one theme's
  # sold-out tile on another theme's page is still out of stock.
  defp in_stock?(:lua, tile), do: labelled?(tile, "button", "Lägg i varukorg")

  defp in_stock?(_nova_or_swift, tile) do
    tile
    |> Floki.find("span[data-in-stock-text]")
    |> Enum.any?(fn span ->
      label = attribute(span, "data-in-stock-text")
      text = HtmlListing.text(span) || ""

      is_binary(label) and label != "" and same_label?(text, label)
    end)
  end

  defp same_label?(text, label) do
    text = String.downcase(text)
    text == String.downcase(label) or text == String.downcase(label) <> "."
  end

  # Every theme's sold-out state, read from what the tile prints: nova's
  # `span.text-soldout`, lua's "Ej tillgänglig" link, or any span, link or
  # button whose whole text is one of the Swedish sold-out labels. Reading them
  # together keeps one theme's sold-out tile out of stock on another theme's
  # page.
  defp sold_out?(tile) do
    Floki.find(tile, "span.text-soldout") != [] or
      labelled?(tile, "a", "Ej tillgänglig") or
      labelled?(tile, "button", "Ej tillgänglig") or
      tile
      |> Floki.find("span, a, button")
      |> Enum.any?(&(Matcher.normalize(HtmlListing.text(&1) || "") in @sold_out_labels))
  end

  # The "lua" theme renders its sold-out link with the attribute misspelled
  # ("area-label"); both spellings are read.
  defp labelled?(tile, tag, label) do
    tile
    |> Floki.find(tag)
    |> Enum.any?(&(attribute(&1, "aria-label") == label or attribute(&1, "area-label") == label))
  end

  # A tile without the attribute read is unreadable, not a crash:
  # `Floki.attribute/2` has no clause for nil.
  defp attribute(nil, _name), do: nil

  defp attribute(node, name), do: node |> Floki.attribute(name) |> List.first()
end
