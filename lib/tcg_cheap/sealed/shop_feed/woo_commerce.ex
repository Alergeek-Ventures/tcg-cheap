defmodule TcgCheap.Sealed.ShopFeed.WooCommerce do
  @moduledoc """
  Reads the public WooCommerce Store API of a shop
  (`/wp-json/wc/store/v1/products`, or the shop's `feed_path` where that
  one is answered by a bot check), limited to the shop's Pokémon `category`
  ids and at most `max_pages` pages of 100 products.

  A product counts as sealed when it is in one of the shop's
  `sealed_categories`, or, for a shop without curated sealed categories, when
  its title names a sealed product (`TcgCheap.Sealed.Matcher.sealed_title?/1`).
  A product whose own categories name a pre-order (name or slug, read like a
  title by `TcgCheap.Sealed.Matcher.preorder_title?/1`) is a pre-order offer
  (`preorder`), not in stock, unless it is out of stock: such a pre-order has
  closed. Not in stock either is a product whose button text is the
  shop's `bundle_only_text`. A product the shop's `store_only_term` marks
  is neither in stock nor a pre-order, and a sealed product or single whose variants' prices differ
  is not read (see `price_range?/1`). The title of a sealed product in one of the
  shop's `category_languages` gets that category's language word. A sealed product whose permalink slug holds one
  of the shop's `excluded_title_phrases` is left out like one whose title does,
  and so is one whose `description` (or `short_description`) holds one of its
  `excluded_description_phrases`; a description holding one of its
  `preorder_description_phrases` makes the product a pre-order, not in stock,
  and one holding a `store_only_description_phrases` phrase is not in stock
  online either, like a `store_only_term` product
  (`TcgCheap.Sealed.ShopFeed.description_mark/2`). Those two fields are
  requested only for a shop with such a list, so every other shop's page stays
  the smaller one.
  Every product of the shop's `singles_categories` (category ids, requested
  separately, in stock only, with the shop's `singles_attribute` term when it
  has one, subcategories included, at most 80 pages instead of `max_pages`)
  is a single, priced with a 0.10 minimum; its category is the
  name of its first category. Its permalink must be on the shop's host and
  match `product_path`, and its price must be in the shop's `currency`. Its image is the Store API's `src`, the full upload,
  except where a plugin has swapped in a smaller copy (see `with_originals/3`).
  See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Sealed.{Ean, Matcher, Shop, ShopFeed}

  @per_page 100
  # Singles categories run far longer than sealed ones (Kolekcjoner Kart: 41
  # pages in November 2026); a page takes 1.5–2.5 s with the pause, so 80
  # stay within the job's 5-minute timeout.
  @max_singles_pages 80
  @products_path "/wp-json/wc/store/v1/products"
  # Singles sold out are left out of the request: a shop's singles category
  # can be many times longer than its stock. The array form is the one the
  # Store API documents.
  @in_stock [{"stock_status[]", "instock"}]
  @fields "id,name,permalink,prices,categories,attributes,images,sku,is_purchasable,is_in_stock,is_on_backorder,add_to_cart"
  # Descriptions run long, so a shop's page is read with them only where the
  # shop marks damage or pre-orders in them (its phrase lists); every other shop
  # keeps the smaller response.
  @description_fields @fields <> ",description,short_description"

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, sealed} <- products(shop, sealed_category(shop), shop.max_pages, req_options) do
      singles =
        with {:ok, singles} <-
               products(
                 shop,
                 singles_category(shop),
                 @max_singles_pages,
                 req_options,
                 @in_stock ++ attribute_filter(shop.singles_attribute)
               ),
             do: {:ok, Enum.map(singles, &{:single, &1})}

      sealed
      |> Enum.map(&{:sealed, &1})
      |> ShopFeed.with_singles(
        singles,
        &ShopFeed.offers(shop, &1, fn p -> normalize(shop, p) end)
      )
    end
  end

  defp sealed_category(%Shop{singles_only: true}), do: nil
  defp sealed_category(shop), do: shop.category

  defp singles_category(%Shop{singles_categories: nil}), do: nil
  defp singles_category(shop), do: Enum.join(shop.singles_categories, ",")

  # A shop whose singles mix languages marks each card's language as a product
  # attribute (PokeMagic: `pa_taal`, "Engels"); the Store API filters by its
  # term id.
  defp attribute_filter(nil), do: []

  defp attribute_filter({taxonomy, term_id}),
    do: [{"attributes[0][attribute]", taxonomy}, {"attributes[0][term_id]", term_id}]

  defp products(shop, category, max_pages, req_options, filter \\ [])

  defp products(_shop, nil, _max_pages, _req_options, _filter), do: {:ok, []}

  defp products(shop, category, max_pages, req_options, filter) do
    query = %{category: category, filter: filter, max_pages: max_pages}
    fetch_pages(shop, query, req_options, 1, nil, [])
  end

  defp fetch_pages(_shop, _query, _req_options, page, {pages, items}, acc) when page > pages do
    products = acc |> Enum.reverse() |> List.flatten()
    if length(products) == items, do: {:ok, products}, else: {:error, :incomplete_listing}
  end

  defp fetch_pages(shop, query, req_options, page, total, acc) do
    with {:ok, products, page_total} <- request(shop, query, req_options, page),
         :ok <- check_page_size(page, products, page_total),
         :ok <- check_total(query.max_pages, total, page_total) do
      fetch_pages(shop, query, req_options, page + 1, page_total, [products | acc])
    end
  end

  # A shop that applies the query answers every page but the last with the 100
  # products it was asked for. One that ignores the query's parameters answers
  # with its own page size and states how many such pages it has (pika answered
  # the singles request with 10 products of 210, page 1 of 21), so a page that
  # is not the last one and holds fewer products than asked for is not the
  # category's listing.
  defp check_page_size(page, products, {pages, _items})
       when page < pages and length(products) < @per_page,
       do: {:error, :filter_ignored}

  defp check_page_size(_page, _products, _page_total), do: :ok

  defp check_total(max_pages, _total, {pages, _items}) when pages > max_pages,
    do: {:error, :too_many_pages}

  defp check_total(_max_pages, nil, _page_total), do: :ok
  defp check_total(_max_pages, total, total), do: :ok
  defp check_total(_max_pages, _total, _page_total), do: {:error, :pagination_changed}

  defp fields(%Shop{
         excluded_description_phrases: nil,
         preorder_description_phrases: nil,
         store_only_description_phrases: nil
       }),
       do: @fields

  defp fields(_shop), do: @description_fields

  defp request(shop, query, req_options, page) do
    params =
      [category: query.category, page: page, per_page: @per_page, _fields: fields(shop)] ++
        query.filter

    with {:ok, response} <-
           ShopFeed.get(shop, shop.feed_path || @products_path, params, req_options),
         {:ok, products} when is_list(products) <- ShopFeed.decode(response),
         {:ok, total} <- total_pages(response, products) do
      {:ok, with_originals(shop, products, req_options), total}
    else
      {:ok, not_a_list} -> ShopFeed.unexpected_json(not_a_list)
      {:error, reason} -> {:error, reason}
    end
  end

  # A WebP plugin on some shops (gralnia.org) replaces every image with a
  # 450 px `webp-450/<attachment id>.webp` copy, and the Store API reports only
  # that. The uploads the copies were made from are looked up in the WordPress
  # media API, one request for the page's images; when it fails, the copies stay
  # and, as it is `optional`, later steps of the fetch do not ask again.
  @webp_copy ~r|\A/wp-content/uploads/webp-[0-9]{1,4}/([0-9]{1,12})\.webp\z|

  defp with_originals(shop, products, req_options) do
    ids =
      for %{"images" => [%{"id" => id, "src" => src} | _]} <- products,
          webp_copy?(src, id),
          uniq: true,
          do: id

    with [_ | _] <- ids,
         {:ok, originals} <- originals(shop, ids, req_options) do
      Enum.map(products, &put_original(&1, originals))
    else
      [] ->
        products

      {:error, reason} ->
        Logger.warning("sealed fetch #{shop.key}: original images not found: #{inspect(reason)}")
        products
    end
  end

  defp webp_copy?(src, id) when is_binary(src) and is_integer(id) do
    case Regex.run(@webp_copy, URI.parse(src).path || "") do
      [_, copy_id] -> copy_id == Integer.to_string(id)
      nil -> false
    end
  end

  defp webp_copy?(_src, _id), do: false

  defp originals(shop, ids, req_options) do
    params = [include: Enum.join(ids, ","), per_page: @per_page, _fields: "id,source_url"]

    with {:ok, response} <-
           ShopFeed.get(shop, "/wp-json/wp/v2/media", params, req_options, optional: true),
         {:ok, media} when is_list(media) <- ShopFeed.decode(response) do
      {:ok,
       for(
         %{"id" => id, "source_url" => url} when is_integer(id) <- media,
         url = ShopFeed.image_url(url, ShopFeed.image_hosts(shop)),
         url != nil,
         into: %{},
         do: {id, url}
       )}
    else
      {:ok, not_a_list} -> ShopFeed.unexpected_json(not_a_list)
      {:error, reason} -> {:error, reason}
    end
  end

  defp put_original(%{"images" => [%{"id" => id} = image | rest]} = product, originals)
       when is_map_key(originals, id),
       do: %{product | "images" => [Map.put(image, "src", originals[id]) | rest]}

  defp put_original(product, _originals), do: product

  # The page count (an empty category, with no single in stock, has no pages
  # at all) and the number of products the category holds (`X-WP-Total`),
  # which the pages together must reach: valid JSON that lost a product fails
  # the fetch.
  defp total_pages(response, products) do
    with [value | _] <- Req.Response.get_header(response, "x-wp-totalpages"),
         {pages, ""} when pages >= 1 or (pages == 0 and products == []) <-
           Integer.parse(String.trim(value)),
         [count | _] <- Req.Response.get_header(response, "x-wp-total"),
         {items, ""} when items >= 0 <- Integer.parse(String.trim(count)) do
      {:ok, {pages, items}}
    else
      _ -> {:error, :malformed_pagination}
    end
  end

  defp normalize(shop, {:sealed, %{} = product}) do
    with {:ok, title} <- sealed_title(shop, product),
         true <- sealed?(shop, product["categories"], title) || :ignore,
         true <- not ShopFeed.excluded_slug?(shop, product["permalink"]) || :ignore,
         true <- not normal_variant?(shop, product["attributes"]) || :ignore,
         true <- not price_range?(product["prices"]) || :ignore,
         mark = ShopFeed.description_mark(shop, description(product)),
         true <- mark != :excluded || :ignore,
         {:ok, offer} <- offer(shop, product, title, :sealed, mark) do
      {:ok, [offer]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(shop, {:single, %{} = product}) do
    with {:ok, title} <- ShopFeed.title(product["name"]),
         true <- not price_range?(product["prices"]) || :ignore,
         {:ok, offer} <- offer(shop, product, title, :single) do
      {:ok, [Map.merge(offer, %{kind: :single, category: single_category(product)})]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp normalize(_shop, _product), do: :invalid

  # A shop that names a product's language only by its category sells sets of
  # one name in several editions under the same title.
  defp sealed_title(%Shop{category_languages: %{} = languages}, product) do
    with {:ok, title} <- ShopFeed.title(product["name"]) do
      case category_language(languages, product["categories"]) do
        nil -> {:ok, title}
        language -> {:ok, "#{title} #{language}"}
      end
    end
  end

  defp sealed_title(_shop, product), do: ShopFeed.title(product["name"])

  defp category_language(languages, categories) when is_list(categories) do
    Enum.find_value(categories, fn
      %{"slug" => slug} -> languages[slug]
      _ -> nil
    end)
  end

  defp category_language(_languages, _categories), do: nil

  # A variable product's Store API price and stock are those of one variant,
  # not necessarily the undamaged one (Pokélio: "Běžný stav" beside variants
  # named for a dent or a scratch); the shop's `normal_variant_terms` name
  # that variant, and such a product is not read.
  defp normal_variant?(%Shop{normal_variant_terms: nil}, _attributes), do: false

  defp normal_variant?(%Shop{normal_variant_terms: terms}, attributes)
       when is_list(attributes) do
    Enum.any?(attributes, fn
      %{"has_variations" => true, "terms" => names} when is_list(names) ->
        Enum.any?(names, &(is_map(&1) and &1["name"] in terms))

      _ ->
        false
    end)
  end

  defp normal_variant?(_shop, _attributes), do: false

  # A variable product's Store API price is its cheapest variant's and its stock
  # is "any variant in stock", so the cheapest variant can be sold out, or can
  # be another item than the one a buyer wants (a box and a case, a single
  # pack and a bundle, another card). While the variants' prices differ
  # (`price_range`) the price cannot be guaranteed to be the titled item's, and
  # such a product is not read; reading each variation is a separate request.
  defp price_range?(%{"price_range" => %{"min_amount" => min, "max_amount" => max}}),
    do: min != max

  defp price_range?(_prices), do: false

  defp offer(shop, product, title, kind, mark \\ :plain) do
    with {:ok, id} <- product_id(product["id"]),
         {:ok, url} <- product_url(shop, product["permalink"]),
         {:ok, price} <- price(product["prices"], shop.currency, kind) do
      store_only = mark == :store_only or store_only?(shop, product["attributes"])

      # An open pre-order is in stock or on backorder; one that is out of stock
      # has closed, though its title and category stay.
      preorder =
        (Matcher.preorder_title?(title) or preorder_category?(product["categories"]) or
           mark == :preorder) and product["is_in_stock"] == true and not store_only

      {:ok,
       %{
         shop_product_id: id,
         title: title,
         url: url,
         image_url: image_url(shop, product["images"]),
         ean: Ean.normalize(product["sku"]),
         price: price,
         in_stock: in_stock?(shop, product) and not preorder and not store_only,
         preorder: preorder
       }}
    end
  end

  # Shops file a pre-order under a category named for it ("Pre-orders") while
  # the product is still "in stock" and its title says nothing.
  defp preorder_category?(categories) when is_list(categories) do
    Enum.any?(categories, fn
      %{"name" => name, "slug" => slug} ->
        Enum.any?([name, slug], &(is_binary(&1) and Matcher.preorder_title?(&1)))

      _ ->
        false
    end)
  end

  defp preorder_category?(_categories), do: false

  # The Store API also returns products of subcategories, which come first in
  # their category list ("DRI - Holo" under English singles).
  defp single_category(%{"categories" => [%{"name" => name} | _]}) do
    case ShopFeed.title(name) do
      {:ok, name} -> name
      :error -> nil
    end
  end

  defp single_category(_product), do: nil

  # The Store API's two description fields: the short one often carries the
  # shop's own condition or pre-order note, above the long product text.
  defp description(product) do
    case Enum.filter([product["short_description"], product["description"]], &is_binary/1) do
      [] -> nil
      parts -> Enum.join(parts, " ")
    end
  end

  defp sealed?(%Shop{mixed_listing: true}, _categories, title),
    do: ShopFeed.sealed_pokemon?(title, nil)

  defp sealed?(%Shop{sealed_categories: nil}, _categories, title),
    do: Matcher.sealed_title?(title)

  defp sealed?(shop, categories, _title) when is_list(categories) do
    Enum.any?(categories, fn
      %{"slug" => slug} when is_binary(slug) -> String.downcase(slug) in shop.sealed_categories
      _ -> false
    end)
  end

  defp sealed?(_shop, _categories, _title), do: false

  defp product_id(id) when is_integer(id) and id > 0, do: {:ok, Integer.to_string(id)}
  defp product_id(_id), do: :error

  defp product_url(shop, url) do
    with {:ok, uri} <- ShopFeed.https_url(url, [shop.host]),
         true <- is_nil(uri.query) and Regex.match?(shop.product_path, uri.path) do
      {:ok, url}
    else
      _ -> :error
    end
  end

  defp image_url(shop, [%{"src" => src} | _]),
    do: ShopFeed.image_url(src, ShopFeed.image_hosts(shop))

  defp image_url(_shop, _images), do: nil

  defp price(
         %{"price" => value, "currency_code" => currency, "currency_minor_unit" => unit},
         currency,
         kind
       )
       when is_binary(value) and is_integer(unit) and unit in 0..4 do
    case Integer.parse(value) do
      {minor, ""} when minor > 0 ->
        minor
        |> Decimal.new()
        |> Decimal.div(Decimal.new(Integer.pow(10, unit)))
        |> ShopFeed.price(kind)

      _ ->
        :error
    end
  end

  defp price(_prices, _currency, _kind), do: :error

  defp in_stock?(shop, product) do
    product["is_in_stock"] == true and product["is_purchasable"] == true and
      product["is_on_backorder"] == false and not bundle_only?(shop, product) and
      not store_only?(shop, product["attributes"])
  end

  defp store_only?(%Shop{store_only_term: nil}, _attributes), do: false

  defp store_only?(%Shop{store_only_term: {taxonomy, slug}}, attributes)
       when is_list(attributes) do
    Enum.any?(attributes, fn
      %{"taxonomy" => ^taxonomy, "terms" => terms} when is_list(terms) ->
        Enum.any?(terms, &(is_map(&1) and &1["slug"] == slug))

      _ ->
        false
    end)
  end

  defp store_only?(_shop, _attributes), do: false

  # A bundle plugin leaves such a product "in stock" and "purchasable" and only
  # swaps its button text; no other field of the Store API tells it apart, and
  # the text is in the shop's language.
  defp bundle_only?(%Shop{bundle_only_text: nil}, _product), do: false

  defp bundle_only?(%Shop{bundle_only_text: text}, product),
    do: get_in(product, ["add_to_cart", "text"]) == text
end
