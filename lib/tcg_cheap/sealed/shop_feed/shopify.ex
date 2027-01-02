defmodule TcgCheap.Sealed.ShopFeed.Shopify do
  @moduledoc """
  Reads the public product list of a Shopify shop: `/products.json`, or
  `/collections/<collection>/products.json` when the shop has a Pokémon
  `collection`, 250 products per page up to the first empty page, at most
  `max_pages` pages. The shop's currency (`/meta.json`) must be its
  configured `currency`. Every product of the shop's `singles_categories`
  (collection handles, each read the same way) is a single, priced with a
  0.10 minimum, without a category (see `with_kind/2`). A shop with
  `singles_markers` reads its whole list instead, and a product is a single
  when its title or vendor says Pokémon and it carries one of the markers.

  Price and availability are per variant, so each variant is one offer. A
  product counts as sealed when its title names a sealed product
  (`TcgCheap.Sealed.Matcher.sealed_title?/1`), none of the shop's
  `excluded_markers` is its vendor, product type or tag, none of its
  `excluded_phrases` is in its title, handle or description, none of its
  `excluded_title_phrases` is in its title or handle and, when the whole shop is
  read, its title or vendor also says Pokémon (`mixed_listing: false`
  declares a shop that sells only Pokémon, so nothing has to say it). A
  description that holds one of the shop's `excluded_description_phrases` (a
  damaged copy) drops the product, as an excluded title does, and one that
  holds a `preorder_description_phrases` phrase makes it a pre-order, not in
  stock (`TcgCheap.Sealed.ShopFeed.description_mark/2`). A sealed product with
  a tag of the shop's `category_languages` gets that tag's language word at the
  end of its title, unless the title says it. Product
  URLs are built from the validated handle; images (the variant's own, else
  the product's) may come from the shop's host or Shopify's CDN; EANs come
  from variant SKUs. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  A shop with a `path_prefix` is read under it.

  Shopify limits bots that do not sign their requests most strictly (its
  changelog, May 2026): in November 2026 every listing request from production
  got 429 `local_rate_limited` (`Retry-After: 60`), over HTTP/1.1 and HTTP/2,
  on `/products.json` and on collections alike, 20 s apart and after waiting
  out the `Retry-After`. Requests are therefore signed (`TcgCheap.Bot`, as every request of the bot; the bot
  must also be registered with Shopify), go over HTTP/2 15 s apart and wait
  out a `Retry-After` of up to a minute; Shopify shops are fetched one at a
  time in a queue of their own (`TcgCheap.Sealed.FetchWorker`).

  With the signature, `/products.json` answers, while
  `/collections/<handle>/products.json` still gets 429 (production,
  2026-11-15). Shops are therefore configured without a `collection` and
  their own filter picks the Pokémon products out of the whole list (the
  whole list is paged to its end, so `max_pages` must cover it).

  A shop with Shopify Markets charges buyers of another country prices of
  their own: in their currency at the shop's exchange rate and rounding, or
  with their country's VAT. `/products.json?country=SE` answers with those
  prices and names their currency in its `cart_currency` cookie, which must
  be the one recorded for the country (`price_currency` of
  `TcgCheap.Sealed.Shop`'s `deliveries`). The whole list is read once more
  for each such country, up to its first short page, and every offer
  carries what it costs there (`market_prices`); a product that list lacks
  has no price in that country. A failed read for one country fails the
  fetch like any other page.

  `/products.json` calls a variant available when the shop sells it without
  having it. For a shop seen to do so (`backorders`), the Storefront API,
  which answers this without a token, is asked last which of the offers in
  stock are on backorder (`currentlyNotInStock`), 250 per request; those are
  not in stock. A request that is refused or cannot be read ends the
  questions, and the offers not answered for stay as the list says.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Bot
  alias TcgCheap.Sealed.{Ean, Matcher, Shop, ShopFeed, Shops}

  @per_page 250
  @request_opts [pause_ms: 15_000, protocols: [:http2], max_retry_after_ms: 60_000]
  @storefront_path "/api/2026-10/graphql.json"
  @backorders_query "query Backorders($ids: [ID!]!) { nodes(ids: $ids) { ... on ProductVariant { id currentlyNotInStock } } }"
  @variant_gid "gid://shopify/ProductVariant/"
  @handle ~r/\A[a-z0-9]+(?:[-_][a-z0-9]+)*\z/

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, "cdn.shopify.com"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with :ok <- check_currency(shop, req_options),
         {:ok, sealed} <- sealed_products(shop, req_options),
         {:ok, prices} <- market_prices(shop, req_options) do
      singles =
        with {:ok, singles} <- singles_products(shop, req_options),
             do: {:ok, Enum.map(singles, &{:single, &1})}

      sealed
      |> Enum.map(&{:sealed, &1})
      |> ShopFeed.with_singles(
        singles,
        &ShopFeed.offers(shop, &1, fn p -> normalize(shop, p, prices) end)
      )
      |> without_backorders(shop, req_options)
    end
  end

  defp without_backorders(result, %Shop{backorders: false}, _req_options), do: result

  defp without_backorders(result, shop, req_options) do
    offers = elem(result, 1)

    # A pre-order the title alone tells is marked later, from an offer in stock
    # (`TcgCheap.Sealed.Refresh`).
    ids =
      for offer <- offers,
          offer.in_stock,
          not Matcher.preorder_title?(offer.title),
          do: offer.shop_product_id

    backordered = backordered(shop, ids, req_options)

    offers =
      Enum.map(offers, fn offer ->
        if MapSet.member?(backordered, offer.shop_product_id),
          do: %{offer | in_stock: false},
          else: offer
      end)

    put_elem(result, 1, offers)
  end

  defp backordered(shop, ids, req_options) do
    ids
    |> Enum.chunk_every(@per_page)
    |> Enum.reduce_while(MapSet.new(), fn batch, backordered ->
      case backordered_batch(shop, batch, req_options) do
        {:ok, ids} ->
          {:cont, MapSet.union(backordered, MapSet.new(ids))}

        {:error, reason} ->
          Logger.warning("sealed fetch #{shop.key}: backorders not read: #{inspect(reason)}")
          {:halt, backordered}
      end
    end)
  end

  # A refusal ends the questions, not the fetch: the shop's list is read.
  defp backordered_batch(shop, ids, req_options) do
    body = %{query: @backorders_query, variables: %{ids: Enum.map(ids, &(@variant_gid <> &1))}}
    req_options = Keyword.merge(req_options, method: :post, json: body)
    opts = [optional: true] ++ @request_opts

    with {:ok, response} <-
           Bot.catch_stop(fn ->
             ShopFeed.get(shop, @storefront_path, [], req_options, opts)
           end),
         {:ok, %{"data" => %{"nodes" => nodes}} = answer}
         when is_list(nodes) and not is_map_key(answer, "errors") <- ShopFeed.decode(response) do
      {:ok, for(%{"id" => @variant_gid <> id, "currentlyNotInStock" => true} <- nodes, do: id)}
    else
      {:ok, other} -> ShopFeed.unexpected_json(other)
      {:error, reason} -> {:error, reason}
    end
  end

  defp sealed_products(%Shop{singles_only: true}, _req_options), do: {:ok, []}

  defp sealed_products(shop, req_options),
    do: fetch_pages(shop, products_path(shop), req_options, 1, [])

  defp singles_products(%Shop{singles_markers: [_ | _] = markers} = shop, req_options) do
    with {:ok, products} <- fetch_pages(shop, "/products.json", req_options, 1, []) do
      {:ok, Enum.filter(products, &(pokemon?(&1) and marked?(&1, markers)))}
    end
  end

  defp singles_products(%Shop{singles_categories: nil}, _req_options), do: {:ok, []}

  defp singles_products(shop, req_options) do
    Enum.reduce_while(shop.singles_categories, {:ok, []}, fn handle, {:ok, acc} ->
      case fetch_pages(shop, "/collections/#{handle}/products.json", req_options, 1, []) do
        {:ok, products} -> {:cont, {:ok, acc ++ products}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp check_currency(shop, req_options) do
    with {:ok, response} <-
           get(shop, "/meta.json", [], req_options),
         {:ok, %{"currency" => currency}} when currency == shop.currency <-
           ShopFeed.decode(response) do
      :ok
    else
      {:ok, _meta} -> {:error, :unexpected_currency}
      {:error, reason} -> {:error, reason}
    end
  end

  defp fetch_pages(shop, path, req_options, page, acc) do
    case request(shop, path, req_options, page) do
      {:ok, products} when page > shop.max_pages and products != [] ->
        {:error, :too_many_pages}

      {:ok, []} ->
        {:ok, acc |> Enum.reverse() |> List.flatten()}

      {:ok, products} ->
        fetch_pages(shop, path, req_options, page + 1, [products | acc])

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp request(shop, path, req_options, page) do
    params = [limit: @per_page, page: page]

    with {:ok, response} <- get(shop, path, params, req_options),
         {:ok, %{"products" => products}} when is_list(products) <- ShopFeed.decode(response) do
      {:ok, products}
    else
      {:ok, other} -> ShopFeed.unexpected_json(other)
      {:error, reason} -> {:error, reason}
    end
  end

  defp get(shop, path, params, req_options),
    do: ShopFeed.get(shop, "#{shop.path_prefix}#{path}", params, req_options, @request_opts)

  # What each variant costs in the countries the shop prices apart, by
  # variant id and country, as the shop wrote it.
  defp market_prices(shop, req_options) do
    shop
    |> Shops.price_currencies()
    |> Enum.sort()
    |> Enum.reduce_while({:ok, %{}}, fn {country, currency}, {:ok, prices} ->
      case market_pages(shop, {country, currency}, req_options, 1, prices) do
        {:ok, prices} -> {:cont, {:ok, prices}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  # Pages are full up to the last one, so a short page ends the list without
  # one more request; should a short page come earlier, the products after it
  # only go without a price in this country.
  defp market_pages(shop, {country, currency} = market, req_options, page, prices) do
    params = [limit: @per_page, page: page, country: country]

    with {:ok, response} <- get(shop, "/products.json", params, req_options),
         :ok <- check_market_currency(response, currency),
         {:ok, %{"products" => products}} when is_list(products) <- ShopFeed.decode(response) do
      prices = Enum.reduce(products, prices, &put_market_prices(&1, market, &2))

      cond do
        length(products) < @per_page -> {:ok, prices}
        page > shop.max_pages -> {:error, :too_many_pages}
        true -> market_pages(shop, market, req_options, page + 1, prices)
      end
    else
      {:ok, other} -> ShopFeed.unexpected_json(other)
      {:error, reason} -> {:error, reason}
    end
  end

  # The response names the currency of its prices only in this cookie.
  defp check_market_currency(response, currency) do
    cookies = Req.Response.get_header(response, "set-cookie")

    if Enum.any?(cookies, &String.starts_with?(&1, "cart_currency=#{currency};")),
      do: :ok,
      else: {:error, :unexpected_currency}
  end

  defp put_market_prices(%{"variants" => variants}, {country, currency}, prices)
       when is_list(variants) do
    for %{"id" => id, "price" => price} <- variants, reduce: prices do
      prices ->
        Map.update(
          prices,
          id,
          %{country => %{price: price, currency: currency}},
          &Map.put(&1, country, %{price: price, currency: currency})
        )
    end
  end

  defp put_market_prices(_product, _market, prices), do: prices

  defp products_path(%Shop{collection: nil}), do: "/products.json"
  defp products_path(%Shop{collection: handle}), do: "/collections/#{handle}/products.json"

  defp normalize(shop, {kind, %{"variants" => [_ | _] = variants} = product}, prices) do
    with {:ok, title} <- ShopFeed.title(product["title"]),
         true <- (kind == :single or sealed?(shop, product, title)) || :ignore,
         mark = description_mark(shop, kind, product),
         true <- mark != :excluded || :ignore,
         {:ok, handle} <- handle(product["handle"]) do
      product_offer = %{
        kind: kind,
        title: title,
        url: "https://#{shop.host}#{shop.path_prefix}/products/#{handle}",
        image_url: image_url(shop, product["images"]),
        image_hosts: image_hosts(shop),
        single?: match?([_], variants),
        preorder?: mark == :preorder,
        store_only?: mark == :store_only,
        language: if(kind == :sealed, do: tag_language(shop.category_languages, product["tags"]))
      }

      offers = Enum.map(variants, &variant_offer(product_offer, &1, prices))

      if Enum.all?(offers, &match?({:ok, _offer}, &1)),
        do: {:ok, Enum.map(offers, fn {:ok, offer} -> with_kind(offer, kind) end)},
        else: :invalid
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(_shop, _product, _prices), do: :invalid

  # A description can state what the title does not: a damaged copy
  # (`excluded_description_phrases`) or a pre-order
  # (`preorder_description_phrases`). A single's condition is the shop's own
  # business, so only sealed products are read for it.
  defp description_mark(_shop, :single, _product), do: :plain

  defp description_mark(shop, :sealed, product),
    do: ShopFeed.description_mark(shop, product["body_html"])

  defp with_kind(offer, :sealed), do: offer

  # Product types of singles name an era ("XY") or a condition, which the
  # card matcher would take for a conflicting set, so singles have no category.
  defp with_kind(offer, :single), do: Map.merge(offer, %{kind: :single, category: nil})

  defp sealed?(shop, product, title) do
    not marked?(product, shop.excluded_markers) and
      not phrased?(product, shop.excluded_phrases, ["title", "handle", "body_html"]) and
      not phrased?(product, shop.excluded_title_phrases, ["title", "handle"]) and
      Matcher.sealed_title?(title) and
      (pokemon_only?(shop) or pokemon?(product))
  end

  # The normalized text of the given product fields ("...-oppnas-live" reads
  # "... oppnas live") holds a phrase as whole words.
  defp phrased?(_product, nil, _keys), do: false

  defp phrased?(product, phrases, keys) do
    texts =
      for key <- keys,
          text = product[key],
          is_binary(text),
          do: " " <> Matcher.normalize(text) <> " "

    Enum.any?(phrases, fn phrase -> Enum.any?(texts, &String.contains?(&1, " #{phrase} ")) end)
  end

  # A collection lists only Pokémon, and so does the whole list of a shop
  # declared `mixed_listing: false`.
  defp pokemon_only?(%Shop{mixed_listing: nil, collection: collection}), do: is_binary(collection)
  defp pokemon_only?(%Shop{mixed_listing: mixed}), do: mixed == false

  # The title or the vendor says Pokémon ("Pokemon", "Pokémon Company").
  defp pokemon?(product), do: Enum.any?([product["title"], product["vendor"]], &pokemon_text?/1)

  defp pokemon_text?(text) when is_binary(text),
    do:
      text
      |> Matcher.normalize()
      |> String.split()
      |> Enum.any?(&String.starts_with?(&1, "pokemon"))

  defp pokemon_text?(_text), do: false

  defp marked?(_product, nil), do: false

  defp marked?(product, markers) do
    values = [product["vendor"], product["product_type"] | List.wrap(product["tags"])]
    markers = Enum.map(markers, &String.downcase/1)

    Enum.any?(values, &(is_binary(&1) and String.downcase(&1) in markers))
  end

  defp handle(handle) when is_binary(handle) and byte_size(handle) <= 255 do
    if Regex.match?(@handle, handle), do: {:ok, handle}, else: :error
  end

  defp handle(_handle), do: :error

  defp variant_offer(product, %{"id" => id, "available" => available} = variant, prices)
       when is_integer(id) and id > 0 and is_boolean(available) do
    with {:ok, price} <- ShopFeed.decimal_price(variant["price"], product.kind),
         {:ok, title} <- variant_title(product, variant["title"]),
         {:ok, title} <- with_language(title, product.language) do
      {:ok,
       %{
         shop_product_id: Integer.to_string(id),
         title: title,
         url: if(product.single?, do: product.url, else: "#{product.url}?variant=#{id}"),
         image_url: variant_image_url(product, variant["featured_image"]),
         ean: Ean.normalize(variant["sku"]),
         price: price,
         market_prices: variant_market_prices(Map.get(prices, id, %{}), product.kind),
         in_stock: available and not product.preorder? and not product.store_only?,
         preorder: product.preorder?
       }}
    end
  end

  defp variant_offer(_product, _variant, _prices), do: :error

  # A price the shop wrote wrongly for a country is no price there.
  defp variant_market_prices(by_country, kind) do
    for {country, %{price: raw, currency: currency}} <- by_country,
        {:ok, price} <- [ShopFeed.decimal_price(raw, kind)],
        into: %{},
        do: {country, %{price: price, currency: currency}}
  end

  defp tag_language(%{} = languages, tags) when is_list(tags),
    do: Enum.find_value(tags, &(is_binary(&1) && languages[String.downcase(&1)]))

  defp tag_language(_languages, _tags), do: nil

  defp with_language(title, nil), do: {:ok, title}

  defp with_language(title, language) do
    if Matcher.tokens(language) -- Matcher.tokens(title) == [],
      do: {:ok, title},
      else: ShopFeed.title("#{title} #{language}")
  end

  # A product's only variant is called "Default Title"; other variants name
  # what differs (a Pokémon, a language), sometimes repeating the product title.
  defp variant_title(%{single?: true, title: title}, _variant_title), do: {:ok, title}

  defp variant_title(%{title: title}, variant_title) do
    with {:ok, variant_title} <- ShopFeed.title(variant_title) do
      if String.contains?(variant_title, title),
        do: {:ok, variant_title},
        else: ShopFeed.title("#{title} – #{variant_title}")
    end
  end

  defp image_url(shop, [%{"src" => src} | _]), do: ShopFeed.image_url(src, image_hosts(shop))
  defp image_url(_shop, _images), do: nil

  defp variant_image_url(product, %{"src" => src}),
    do: ShopFeed.image_url(src, product.image_hosts) || product.image_url

  defp variant_image_url(product, _image), do: product.image_url
end
