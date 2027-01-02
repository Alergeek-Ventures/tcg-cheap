defmodule TcgCheap.Sealed.ShopFeed.Shoptet do
  @moduledoc """
  Reads sealed products from a Shoptet shop's `listing_paths` and singles
  from its `singles_categories`. Each category is read to the last page its
  pager names, at most `max_pages` pages. The pagination path is taken from
  the listing's links, supporting localized pagers without language rules.

  Shoptet marks every product of a listing (its `.products-page` blocks)
  with microdata (`data-micro="product"`): its id
  (`data-micro-product-id`), name and link,
  and an offer with the price (`data-micro-price`, a plain decimal), its
  currency, which must be the shop's `currency`, and its schema.org
  availability; only `InStock` is in stock, and only on a card that can be
  bought: it has the add-to-cart form, is a product with variants, or shows
  no product code to tell (`purchasable?/1`). Sealed products must name a
  sealed product, and a sold-out one listed at one unit of the currency (a
  placeholder, not a price) is not an offer; singles have a 0.10 minimum and
  no category (the title names the set). A card's microdata price must also be
  the price it shows (`shown_price/1`): a card showing another amount or
  another currency is not an offer, since we cannot know which one the cart
  charges, unless its product page priced it (below). A card whose shown price
  cannot be read with certainty keeps its microdata.
  A card showing a variant code (`product/variant`) that would be an offer in
  stock costs one more request: the product's page, which lists the variants
  and takes the cheapest variant that can be bought as new: one whose name
  states no damage and holds none of the shop's `excluded_title_phrases`. When
  every new variant is sold out, the offer is out of stock at the cheapest one's
  price; a product with no new variant, or whose page is gone, is closed to the
  bot or shows no readable variants, is not an offer. A page the shop did not
  answer for fails the fetch instead, until the last attempt gives it up
  (`TcgCheap.Sealed.ShopFeed.product_page/5`); when that attempt gives up no more
  and the page is a single's, only the singles fail (a refusal or a wait the shop
  asks for always ends the whole fetch). Images
  (`data-micro-image`) come from the shop's host or Shoptet's CDN
  (`cdn.myshoptet.com`);
  listings carry no EAN. The pages must form a complete listing, the total
  being the listing's "položek celkem" count (see
  `TcgCheap.Sealed.ShopFeed.HtmlListing.read/2`). See `TcgCheap.Sealed.ShopFeed` for
  the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{FetchJournal, Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  # A category path of one or two segments: "/pokemon/" or a shop whose
  # canonical categories nest ("/kategorie/pokemon-box-sety\/").
  @path ~r/\A\/(?:[a-z0-9-]+\/){1,2}\z/
  @in_stock "https://schema.org/InStock"
  # The whole text of a card's price, as the theme writes it: "5 499 Kč",
  # "od 199 Kč" (a product with variants), "1 199,00 Kč / ks", "1 699 Kč ?"
  # (a tax tooltip), "€79.90" or "5.499,90 €". The amount is read whole: its
  # thousands are grouped by spaces or dots, and a dot is decimal only before
  # one or two digits ("79.90", never "5.499"). Exactly one currency sign,
  # before or after it. Only ASCII digits: any other text is not read.
  @shown_price ~r/\A(?:od )?(?:(?<before>\p{Sc}) ?)?(?:(?<grouped>[0-9]{1,3}(?:\.[0-9]{3})+)(?:,(?<grouped_cents>[0-9]{1,2}))?|(?<whole>[0-9]{1,3}(?: [0-9]{3})+|[0-9]+)(?:[,.](?<cents>[0-9]{1,2}))?)(?: ?(?<after>\p{Sc}|\p{L}+))?(?: ?\/ ?\p{L}+\.?)?(?: \?)?\z/u
  # What a card's badges and a variant's name (after `Matcher.normalize/1`)
  # say about a copy that is not new, in the languages of the shops. Some
  # shops put the damage or live-opening warning only on a badge.
  @unsafe_flags ~r/\b(?:rip ?(?:and )?ship|poskozen\w*|poskod\w*|kosmeticke vady|kosmeticka vada|natrzen\w*|promack\w*|vadn\w*|vad[auy]?|vadou|vadami|opotreb\w*|defekt\w*|oder\w*|odren\w*|vryp\w*|narazen\w*|dirk\w*|praskl\w*|roztrz\w*|skrab\w*|bez folie|rozbalen\w*|otevren\w*|otevir\w*|open box|opened|used|b ware|damaged|2 jakost|druha jakost|serult|bontott|hasznalt|hibas)\b/

  @variant_key ~r/\A\d+(?:-\d+)*\z/

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, "cdn.myshoptet.com"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, sealed} <- sealed_products(shop, req_options),
         sealed = Enum.map(sealed, &{:sealed, &1}),
         {:ok, sealed, pages} <- buyable_variants(shop, sealed, %{}, req_options) do
      # Read last: no request follows a singles listing that failed, so the
      # journal has no failure to keep, and another attempt asks the shop again.
      listed =
        HtmlListing.read_singles(shop, fn path, _max_pages ->
          read_category(shop, path, req_options)
        end)

      with {:ok, singles} <- priced_singles(shop, listed, pages, req_options),
           do: ShopFeed.with_singles(sealed, singles, &offers(shop, &1))
    end
  end

  # `{:ok, singles}` with the singles as `ShopFeed.with_singles/3` takes them,
  # failed ones too. A single's page that was not read fails the whole fetch
  # while an attempt is left to ask for it again.
  defp priced_singles(_shop, {:error, reason}, _pages, _req_options), do: {:ok, {:error, reason}}

  defp priced_singles(shop, {:ok, singles}, pages, req_options) do
    case buyable_variants(shop, singles, pages, req_options) do
      {:ok, singles, _pages} -> {:ok, {:ok, singles}}
      {:error, reason} -> page_failed(reason, FetchJournal.last_attempt?(req_options[:journal]))
    end
  end

  defp page_failed(reason, true), do: {:ok, {:error, reason}}
  defp page_failed(reason, false), do: {:error, reason}

  # The price check runs after the variant pages: a card priced by its
  # product page is not held to the price its listing shows.
  defp offers(shop, products) do
    {conflicts, products} = Enum.split_with(products, &price_conflict?(shop, &1))

    if conflicts != [] do
      Logger.warning(
        "sealed fetch #{shop.key}: #{length(conflicts)} cards show a price other than their microdata price"
      )
    end

    ShopFeed.offers(shop, products, fn product -> normalize(shop, product) end)
  end

  # A card of a product with variants prices its cheapest variant, which may
  # be sold out or a damaged copy. For such a card that would be an offer in
  # stock, the product's page names the variants: the card then takes the
  # cheapest one a buyer can get as new, or is out of stock at the cheapest new
  # one's price. A card with no new variant is left out, and so is one whose
  # page tells nothing: its price may be a damaged copy's. `pages` are those
  # read before, by product id: a product is asked for once per fetch however
  # many listings show it. `total` counts the pages known so far: while the
  # sealed products are read, the singles are not listed yet.
  defp buyable_variants(shop, products, pages, req_options) do
    asked = for {_kind, %{id: id}} = tagged <- products, asks_page?(shop, tagged), do: id
    total = asked |> Enum.concat(Map.keys(pages)) |> Enum.uniq() |> length()

    read =
      Enum.reduce_while(products, {:ok, [], pages}, fn tagged, {:ok, done, pages} ->
        case buyable_variant(shop, tagged, pages, total, req_options) do
          {:ok, products, pages} -> {:cont, {:ok, [products | done], pages}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    with {:ok, done, all_pages} <- read do
      log_variant_pages(shop, Map.drop(all_pages, Map.keys(pages)))
      {:ok, done |> Enum.reverse() |> Enum.concat(), all_pages}
    end
  end

  defp buyable_variant(shop, {kind, product} = tagged, pages, total, req_options) do
    with true <- asks_page?(shop, tagged),
         {:ok, page} <- variant_page(shop, kind, product, pages, total, req_options) do
      products = for product <- with_page(product, page), do: {kind, product}
      {:ok, products, Map.put(pages, product.id, page)}
    else
      false -> {:ok, [tagged], pages}
      {:error, reason} -> {:error, reason}
    end
  end

  defp asks_page?(shop, {_kind, product} = tagged),
    do: product.variants? and offer_in_stock?(shop, tagged)

  defp variant_page(_shop, _kind, %{id: id}, pages, _total, _req_options)
       when is_map_key(pages, id),
       do: {:ok, Map.fetch!(pages, id)}

  defp variant_page(shop, kind, product, _pages, total, req_options),
    do: new_variant(shop, kind, product.path, total, req_options)

  # The product page's price replaces the card's, so the card's shown price
  # (its cheapest variant's) no longer applies.
  defp with_page(product, {:ok, %{price: price, available?: available?}}),
    do: [
      %{
        product
        | price: Decimal.to_string(price, :normal),
          in_stock: available?,
          shown_price: nil
      }
    ]

  defp with_page(product, :none), do: [product]
  defp with_page(_product, {:ok, nil}), do: []
  defp with_page(_product, unread) when unread in [:unavailable, :given_up, :malformed], do: []

  defp log_variant_pages(shop, pages) do
    counts = pages |> Map.values() |> Enum.frequencies_by(&elem_tag/1)
    without = Map.get(counts, :none, 0)
    malformed = Map.get(counts, :malformed, 0)
    unavailable = Map.get(counts, :unavailable, 0)

    if unavailable > 0,
      do:
        Logger.warning(
          "sealed fetch #{shop.key}: #{unavailable} variant pages gone or closed to the bot, their cards left out"
        )

    if malformed > 0,
      do:
        Logger.warning(
          "sealed fetch #{shop.key}: #{malformed} variant pages malformed, their cards left out"
        )

    if without > 0,
      do: Logger.debug("sealed fetch #{shop.key}: #{without} variant pages without variants")
  end

  defp elem_tag({tag, _variant}), do: tag
  defp elem_tag(tag), do: tag

  # A title `ShopFeed.offers/3` drops makes no offer whatever its page says.
  defp offer_in_stock?(shop, tagged) do
    case normalize(shop, tagged) do
      {:ok, [%{in_stock: true, title: title}]} -> not ShopFeed.excluded_text?(shop, title)
      _no_offer_in_stock -> false
    end
  end

  # What the product's page says: `{:ok, variant}`, the cheapest new variant on
  # sale, else the cheapest new one sold out; `{:ok, nil}`, it lists variants
  # and none is new; `:none`, it has no variants (a code that merely contains a
  # `/`, like a card number); `:malformed`, it cannot be read; `:unavailable`,
  # it is gone or robots.txt closes it to the bot; `:given_up`, the last attempt
  # did not read it either. An error when the shop did not answer for it.
  defp new_variant(shop, kind, path, total, req_options) do
    case ShopFeed.product_page(shop, path, total, req_options) do
      {:ok, response} -> {:ok, page_variant(shop, kind, response)}
      :gone -> {:ok, :unavailable}
      :given_up -> {:ok, :given_up}
      {:error, {:robots_disallowed, _path}} -> {:ok, :unavailable}
      {:error, reason} -> {:error, reason}
    end
  end

  defp page_variant(shop, kind, response) do
    with {:ok, document} <- ShopFeed.html(response),
         {:ok, [_ | _] = variants} <- variants(document, kind) do
      new = Enum.reject(variants, &unsafe_variant?(shop, &1.name))
      {:ok, cheapest(Enum.filter(new, & &1.available?)) || cheapest(new)}
    else
      :none -> :none
      _unreadable -> :malformed
    end
  end

  defp cheapest(variants), do: Enum.min_by(variants, & &1.price, Decimal, fn -> nil end)

  # Where Shoptet's product page lists the variants: the options of a
  # variant select and the radio buttons of a variant list (price in
  # `data-customerprice`; a variant that cannot be ordered carries
  # `data-disable-button`), or, for a product told apart by parameters, the
  # `necessaryVariantData` of its script, keyed `parameter-value` after the
  # parameter selects' options. The select's first option and the radio list's
  # hidden default, both without a value, only ask to choose. `:none` when the
  # page lists none, `:error` when one of them cannot be read or the answer is
  # no product page, whose body Shoptet marks `type-detail` (a maintenance page).
  defp variants(document, kind) do
    listed =
      Floki.find(
        document,
        "select[name=priceId] option:not([value='']), input[type=radio][name=priceId]:not([value=''])"
      )

    cond do
      Floki.find(document, "body.type-detail") == [] -> :error
      listed == [] -> split_variants(document, kind)
      true -> listed_variants(document, listed, kind)
    end
  end

  defp listed_variants(document, nodes, kind) do
    variants =
      Enum.map(nodes, fn {tag, _attributes, _children} = node ->
        name =
          case tag do
            "option" -> HtmlListing.text(node)
            "input" -> radio_name(document, node)
          end

        variant(
          name,
          node |> Floki.attribute("data-customerprice") |> List.first(),
          Floki.attribute(node, "data-disable-button") == [],
          kind
        )
      end)

    if Enum.all?(variants, & &1), do: {:ok, variants}, else: :error
  end

  # The value goes into a selector: only digits, as Shoptet writes it.
  defp radio_name(document, node) do
    id = node |> Floki.attribute("value") |> List.first()

    if Regex.match?(~r/\A\d+\z/, id || "") do
      document |> HtmlListing.first(~s([id="variant-name-#{id}"])) |> HtmlListing.text()
    end
  end

  defp split_variants(document, kind) do
    with json when is_binary(json) <- split_variant_json(document),
         {:ok, %{} = data} when map_size(data) > 0 <- Jason.decode(json) do
      variants = Enum.map(data, fn {key, entry} -> split_variant(document, key, entry, kind) end)
      if Enum.all?(variants, & &1), do: {:ok, variants}, else: :error
    else
      {:error, _reason} -> :error
      _no_variants -> :none
    end
  end

  defp split_variant_json(document) do
    document
    |> Floki.find("script")
    |> Enum.find_value(fn {_tag, _attributes, children} ->
      with [script] when is_binary(script) <- children,
           [_, json] <- Regex.run(~r/necessaryVariantData = (\{.*\});\s*$/m, script) do
        json
      else
        _ -> nil
      end
    end)
  end

  defp split_variant(
         document,
         key,
         %{"priceUnformatted" => price, "isNotSoldOut" => available?},
         kind
       )
       when is_number(price) and is_boolean(available?) do
    # The key goes into a selector: only what Shoptet writes there is let in.
    with true <- Regex.match?(@variant_key, key),
         {:ok, name} <- split_variant_name(document, key) do
      variant(name, plain_price(price), available?, kind)
    else
      _ -> nil
    end
  end

  defp split_variant(_document, _key, _entry, _kind), do: nil

  defp plain_price(price) when is_integer(price), do: Integer.to_string(price)
  defp plain_price(price), do: :erlang.float_to_binary(price, decimals: 2)

  # "29-20": the option with value 20 of the select of parameter 29.
  defp split_variant_name(document, key) do
    values =
      key
      |> String.split("-")
      |> Enum.chunk_every(2)
      |> Enum.map(fn
        [parameter, value] ->
          document
          |> HtmlListing.first(
            ~s(select[data-parameter-id="#{parameter}"] option[value="#{value}"])
          )
          |> HtmlListing.text()

        _odd ->
          nil
      end)

    if Enum.all?(values), do: {:ok, Enum.join(values, " ")}, else: :error
  end

  defp variant(name, price, available?, kind) do
    with name when is_binary(name) <- name,
         {:ok, price} <- ShopFeed.decimal_price(price, kind) do
      %{name: name, price: price, available?: available?}
    else
      _ -> nil
    end
  end

  # A variant name carries the condition of the copy ("Lehké poškození"); the
  # words that deny it ("Bez poškození", "Nepoškozený obal") do not, but
  # "Bez fólie" is a copy without its wrap. A shop's
  # own name for a lesser copy that says nothing of damage ("Běžný stav" beside
  # "TOP stav") is one of its `excluded_title_phrases`.
  defp unsafe_variant?(shop, name) do
    stated = name |> Matcher.normalize() |> String.replace(~r/\bbez (?!folie\b)\w+/, "")
    Regex.match?(@unsafe_flags, stated) or ShopFeed.excluded_text?(shop, name)
  end

  defp sealed_products(%Shop{singles_only: true}, _req_options), do: {:ok, []}

  defp sealed_products(shop, req_options),
    do: HtmlListing.read_listings(shop, &read_category(shop, &1, req_options))

  defp read_category(shop, path, req_options) do
    with true <- Regex.match?(@path, path),
         {:ok, document} <- HtmlListing.page(shop, path, req_options),
         {:ok, first} <- page(document),
         {:ok, prefix} <- pagination_prefix(document, path, first.last) do
      HtmlListing.read(
        fn
          1 -> {:ok, first}
          number -> request(shop, "#{prefix}#{number}/", req_options)
        end,
        shop.max_pages
      )
    else
      false -> {:error, :invalid_category}
      {:error, reason} -> {:error, reason}
    end
  end

  defp pagination_prefix(_document, _path, 1), do: {:ok, nil}

  defp pagination_prefix(document, path, _last) do
    hrefs =
      document
      |> Floki.find(".pagination a[href]")
      |> Floki.attribute("href")

    # A shop whose canonical category nests ("/kategorie/pokemon-box-sety/")
    # may link its pages under the shorter path; such a prefix is taken from
    # the pager's own links below, after the configured path's links.
    pattern = Regex.compile!("\\A(" <> Regex.escape(path) <> "[a-z-]+-)[0-9]+/\\z")
    own = ~r/\A(.*[a-z]-)[0-9]+\/\z/
    paths = Enum.map(hrefs, &(URI.parse(&1).path || ""))

    # The configured path's own links first, over every pager link; only when
    # none of them extends it does a link's own prefix stand.
    prefix =
      Enum.find_value(paths, fn path ->
        case Regex.run(pattern, path) do
          [_, prefix] -> prefix
          nil -> nil
        end
      end) ||
        Enum.find_value(paths, fn path ->
          case Regex.run(own, path) do
            [_, prefix] -> prefix
            nil -> nil
          end
        end)

    if prefix, do: {:ok, prefix}, else: {:error, :malformed_pagination}
  end

  defp request(shop, path, req_options) do
    with {:ok, document} <- HtmlListing.page(shop, path, req_options), do: page(document)
  end

  defp page(document) do
    # A banner in the middle of a listing splits it into several
    # `.products-page` blocks, of which only the first is `#products`. A theme
    # without that wrapper (Pop) lists its tiles bare in its products list;
    # its cards also state wear or a release in the short description, read
    # with the flags there.
    {tiles, bare} =
      case Floki.find(document, ~s(.products-page [data-micro="product"])) do
        [] ->
          {Floki.find(
             document,
             ~s(ul.products[data-testid="productCards"] [data-micro="product"])
           ), true}

        tiles ->
          {tiles, false}
      end

    products = Enum.map(tiles, &product(&1, bare))

    with {:ok, number} <- page_number(document),
         {:ok, total} <- total(document, products) do
      last = last_page(document, number)

      if is_integer(last),
        do: {:ok, %{number: number, last: max(last, number), total: total, products: products}},
        else: {:error, :malformed_pagination}
    end
  end

  # The last page as the theme names it: its last-page link, or the
  # "Page 1 of 2" line the bare theme repeats above and below the tiles.
  defp last_page(document, number) do
    case HtmlListing.first(document, ".pagination__link--last") do
      nil ->
        case document
             |> Floki.find(".pagination-description-pages strong")
             |> Enum.map(&integer(HtmlListing.text(&1))) do
          [_, last | _] when is_integer(last) -> last
          _ -> number
        end

      link ->
        integer(HtmlListing.text(link))
    end
  end

  # A listing of one page has no pager.
  defp page_number(document) do
    node =
      HtmlListing.first(document, ".pagination__currentPage") ||
        HtmlListing.first(document, ".pagination-page-active")

    case node do
      nil ->
        {:ok, 1}

      node ->
        case integer(HtmlListing.text(node)) do
          nil -> {:error, :malformed_pagination}
          number -> {:ok, number}
        end
    end
  end

  # An empty category states no total ("0 produktů") and marks its perex
  # `empty-content-category`; any other page without a total is malformed.
  defp total(document, products) do
    node =
      HtmlListing.first(document, ".itemsTotal strong") ||
        HtmlListing.first(document, ".pagination-description-total strong")

    case node |> HtmlListing.text() |> integer() do
      nil when products == [] -> empty_category(document)
      nil -> {:error, :malformed_pagination}
      total -> {:ok, total}
    end
  end

  defp empty_category(document) do
    if HtmlListing.first(document, ".empty-content-category"),
      do: {:ok, 0},
      else: {:error, :malformed_pagination}
  end

  defp integer(nil), do: nil

  defp integer(text) do
    case Integer.parse(String.replace(text, ~r/\s/u, "")) do
      {value, ""} -> value
      _ -> nil
    end
  end

  defp product(node, bare?) do
    offer = HtmlListing.first(node, ~s([data-micro="offer"]))
    availability = offer && offer |> Floki.attribute("data-micro-availability") |> List.first()
    flags_text = flags(node, bare?)

    %{
      id: node |> Floki.attribute("data-micro-product-id") |> List.first(),
      title: node |> HtmlListing.first(~s([data-micro="name"])) |> HtmlListing.text(),
      variants?: variant_code?(node),
      flags: flags_text,
      path: HtmlListing.attr(node, ~s(a[data-micro="url"]), "href"),
      # Thumbnails load lazily; the microdata names the full image.
      image: image(node),
      price: offer && offer |> Floki.attribute("data-micro-price") |> List.first(),
      currency: offer && offer |> Floki.attribute("data-micro-price-currency") |> List.first(),
      shown_price: shown_price(node),
      availability: availability,
      in_stock:
        availability == @in_stock and purchasable?(node, bare?) and
          not (bare? and dated_release?(flags_text))
    }
  end

  # A bare theme's card states wear, damage or a pre-order in its short
  # description rather than in badges, so there the description reads with
  # the flags; a wrapped card's badges already say it.
  defp flags(node, false) do
    node |> Floki.find(".flags") |> Floki.text(sep: " ") |> Matcher.normalize()
  end

  defp flags(node, true) do
    [node |> Floki.find(".flags") |> Floki.text(sep: " "), description(node)]
    |> Enum.join(" ")
    |> Matcher.normalize()
  end

  # Thumbnails load lazily; the microdata names the full image where the theme
  # writes it, and a bare card's image carries its address in `src`.
  defp image(node) do
    HtmlListing.attr(node, "img[data-micro-image]", "data-micro-image") ||
      HtmlListing.attr(node, ~s(img[data-micro="image"]), "src")
  end

  defp description(node) do
    HtmlListing.first(node, ~s([data-micro="description"])) |> HtmlListing.text() || ""
  end

  # The price a card shows, `{sign, amount}`: the text of Shoptet's card
  # price (`.price-final` marked `data-testid="productCardPrice"`; a unit,
  # club or struck-through price beside it is not marked so) when the card
  # shows one and all of its text reads as one price (`@shown_price`).
  # Otherwise nil: nothing read with certainty.
  defp shown_price(node) do
    nodes =
      case Floki.find(node, ~s(.price-final[data-testid="productCardPrice"])) do
        [] -> Floki.find(node, ~s([data-testid="productCardPrice"]))
        nodes -> nodes
      end

    texts =
      nodes
      |> Enum.map(&HtmlListing.text/1)
      |> Enum.reject(&is_nil/1)

    with [text] <- texts,
         %{} = parts <- Regex.named_captures(@shown_price, text),
         {:ok, sign} <- shown_sign(parts),
         {:ok, amount} <- shown_amount(parts) do
      {sign, amount}
    else
      _ -> nil
    end
  end

  defp shown_sign(%{"before" => sign, "after" => ""}) when sign != "", do: {:ok, sign}
  defp shown_sign(%{"before" => "", "after" => sign}) when sign != "", do: {:ok, sign}
  defp shown_sign(_parts), do: :error

  defp shown_amount(%{"grouped" => "", "whole" => whole, "cents" => cents}),
    do: amount(String.replace(whole, " ", ""), cents)

  defp shown_amount(%{"grouped" => grouped, "grouped_cents" => cents}),
    do: amount(String.replace(grouped, ".", ""), cents)

  defp amount(whole, ""), do: decimal(whole)
  defp amount(whole, cents), do: decimal(whole <> "." <> cents)

  defp decimal(number) do
    case Decimal.parse(number) do
      {decimal, ""} -> {:ok, decimal}
      _ -> :error
    end
  end

  # A card whose valid microdata price (`ShopFeed.decimal_price/2`) is not
  # the price it shows, in amount or in currency, is not an offer. A sign the
  # guide does not know as a currency's (`TcgCheap.Countries.regions/0`)
  # tells nothing and the card keeps its microdata, as does one whose
  # microdata is not a price (an invalid product anyway).
  defp price_conflict?(shop, {kind, %{shown_price: {sign, shown}} = product}) do
    with {:ok, price} <- ShopFeed.decimal_price(product.price, kind),
         [_ | _] = currencies <- sign_currencies(sign) do
      shop.currency not in currencies or not Decimal.eq?(price, shown)
    else
      _ -> false
    end
  end

  defp price_conflict?(_shop, _product), do: false

  # Regions may share a sign ("€").
  defp sign_currencies(sign) do
    for %{currency_symbol: ^sign, currency: currency} <- Countries.regions(),
        uniq: true,
        do: currency
  end

  # Some shops mark a sold-out product `InStock` in the microdata. A wrapped
  # card that can be bought carries the add-to-cart form (`form.pr-action`);
  # one with only a "Detail" link is either sold out or a product with
  # variants, whose card shows the code of the variant it prices
  # (`product/variant`, as the microdata `sku`). So a card with neither is not
  # in stock. A card without a code shows no evidence either way and keeps
  # its microdata. A bare theme wraps every card in its cart form, so there
  # only the cart's own submit control proves a card can be bought: a card
  # that shows only a "Detail" link (its availability text says "on request")
  # is not purchasable however the microdata reads.
  defp purchasable?(node, false) do
    Floki.find(node, "form.pr-action") != [] or is_nil(sku(node)) or variant_code?(node)
  end

  defp purchasable?(node, true) do
    (Floki.find(node, ~s(input[type="submit"])) != [] and
       Floki.find(node, ~s(input[name="amount"])) != []) or variant_code?(node)
  end

  defp variant_code?(node), do: String.contains?(sku(node) || "", "/")

  defp sku(node), do: node |> HtmlListing.first(~s([data-micro="sku"])) |> HtmlListing.text()

  defp normalize(shop, {kind, product}) do
    with {:ok, title} <- ShopFeed.title(product.title),
         true <- not Regex.match?(@unsafe_flags, product.flags) || :ignore,
         true <- (kind == :single or Matcher.sealed_title?(title)) || :ignore,
         {:ok, id} <- ShopFeed.product_id(product.id),
         {:ok, url} <- product_url(shop, product.path),
         true <- product.currency == shop.currency,
         {:ok, price} <- ShopFeed.decimal_price(product.price, kind),
         true <- not placeholder_price?(kind, product, price) || :ignore,
         availability when is_binary(availability) <- product.availability do
      preorder =
        Matcher.preorder_title?(title <> " " <> product.flags) or
          availability == "https://schema.org/PreOrder"

      {:ok,
       [
         %{
           shop_product_id: id,
           title: title,
           url: url,
           image_url: image_url(shop, product.image),
           ean: nil,
           price: price,
           in_stock: product.in_stock and not preorder,
           preorder: preorder,
           kind: kind,
           category: nil
         }
       ]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  # A bare theme's shop states a product's release in its card's short
  # description ("Vychází 16. září", "Vychází 22.5."). Such a statement
  # often names no year, so the reader does not judge whether the date has
  # passed: a card whose description announces a dated release is not shown
  # as buyable: not in stock, and not a pre-order
  # either. A "vychází" with no date after it is ordinary prose and changes
  # nothing. Only a bare card's flags carry its description, so a wrapped
  # card's badges are never read this way.
  @release_date ~r/\bvychazi(?: \w+){0,2}? \d{1,2} (?:\d{1,2}(?: \d{4})?|(?:leden|ledna|unor|unora|brezen|brezna|duben|dubna|kveten|kvetna|cerven|cervna|cervenec|cervence|srpen|srpna|zari|rijen|rijna|listopad|listopadu|prosinec|prosince)(?: \d{4})?)\b/

  defp dated_release?(flags), do: Regex.match?(@release_date, flags)

  # Some shops list a sold-out sealed product at one unit of their currency
  # (1 Kč) instead of a price. As with any item that has no price to pay, it
  # is not an offer; a product in stock keeps whatever price it shows.
  defp placeholder_price?(:sealed, %{in_stock: false}, price),
    do: Decimal.compare(price, 1) != :gt

  defp placeholder_price?(_kind, _product, _price), do: false

  defp product_url(shop, "/" <> _rest = path) do
    url = "https://#{shop.host}#{path}"

    with {:ok, uri} <- ShopFeed.https_url(url, [shop.host]),
         true <- is_nil(uri.query) do
      {:ok, url}
    else
      _ -> :error
    end
  end

  defp product_url(_shop, _path), do: :error

  defp image_url(shop, src), do: ShopFeed.image_url(src, image_hosts(shop))
end
