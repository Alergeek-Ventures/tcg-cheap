defmodule TcgCheap.Sealed.ShopFeed.BangerpackSe do
  @moduledoc """
  Reads bangerpack.se, Bangerpack's shop for buyers in Sweden, priced in
  kronor. It publishes no product export (the Google Shopping exports on the
  shop's CDN are those of bangerpack.com, in euros), so the Pokémon category
  page (the shop's `feed_path`) is read: it answers every product of the
  category in one page, sold out ones included.

  The page states no total, so completeness rests on the shape: the fetch
  fails when the page has no product cards, and a card without an id, a
  title, a whole-krona price, a known stock state or a link is invalid.

  Each card carries the product id, title, price and stock state as data
  attributes; `i-lager` is in stock and `slut` is sold out. The price shown
  on the card must be that amount in kronor ("629 kr"). The category
  also lists accessories, figures and plush toys, so a product counts when
  it is sealed Pokémon (`TcgCheap.Sealed.ShopFeed.sealed_pokemon?/2` on its
  title). Links are relative to the shop's root; images are on the shop
  platform's CDN. There is no EAN in the listing. See
  `TcgCheap.Sealed.ShopFeed` for the shared limits.

  The listing says nothing about the condition of the copy, which the shop
  states only on the product page, so after the listing one more request
  reads the page of every offer that can set a price: the sealed Pokémon
  offers in stock (about 180 in December 2026, about 640 kB each; a sold out
  offer prices nothing and is not asked for). Two things are read there:

    * the page's JSON-LD `description`, the product's specification list
      ending in the shop's `Skick` (condition) line, and only that text: no
      navigation, no translations and no other product of the page. The
      shop's `excluded_description_phrases` drop an offer whose copy the shop
      calls anything other than new (a B-stock or a damaged box) and its
      `preorder_description_phrases` make it a pre-order, through
      `TcgCheap.Sealed.ShopFeed.description_mark/2`. The description must
      belong to the offer's own page (the JSON-LD `url` is the offer's);
    * the product's variants (`qs_options` in the page's script data), where
      it has any. The shop sells a dented tin or a box with a bent carton as
      a cheaper variant beside the new one ("Ny"), and the listing shows the
      cheapest variant's price. The offer then takes the price and the stock
      of the variant named "Ny"; a product whose variants name no new copy
      (a choice of colour, say) is left out, with a warning of its own.

  A page that cannot be read, or that lacks the description or the variants
  its product data announces, leaves its offer out of the fetch, as an unknown
  condition is not priced. Its failure is kept by the fetch's journal (the
  request is `optional`), so a later step of the same fetch does not ask for
  it again. The fetch fails as soon as more than a tenth of the pages have
  failed (one page is always forgiven), and when the listing has more in-stock
  offers than this reader reads pages for. A refusal, a path robots.txt
  disallows, a rate limit or a wait the host asks for ends the fetch at once,
  so that the worker's own wait and reporting apply; the page that was
  rate-limited stays out of the attempt that follows.

  The listing's script data also names the products the shop has announced
  but not released (`FORBOK`, its "kommer snart" page): every one of them is
  sold out, and its page offers a notification when it arrives, not a
  purchase, so they stay sold out here.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Bot
  alias TcgCheap.Sealed.{Matcher, Shop, ShopFeed}

  @path ~r|\A/[a-z0-9-]+(?:/[a-z0-9-]+){1,3}\z|
  @price ~r/\A[1-9][0-9]{0,6}\z/
  @shown_price ~r/\A([0-9][0-9 \x{00A0}]*) kr\z/u
  # Failed product pages, in percent of the ones to read, after which the
  # fetch fails instead of leaving those offers out.
  @max_failed_percent 10
  # The shop had about 180 sealed Pokémon offers in stock in December 2026; a
  # listing with far more is not the page this reader knows.
  @max_condition_pages 400
  @variants ~r/\bqs_options\s*=\s*(\[.*?\]);/s
  # The page's product data says whether the product is sold in variants.
  @has_variants ~r/"hasVariants":\s*(true|false)/
  # The variant of a product that is its new, undamaged copy.
  @new_variant "ny"

  @impl true
  def image_hosts(%Shop{host: host}), do: [host, "cdn.quickbutik.com"]

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    with {:ok, response} <- ShopFeed.get(shop, shop.feed_path, [], req_options),
         {:ok, document} <- ShopFeed.html(response),
         {:ok, cards} <- cards(document) do
      offers = ShopFeed.offers(shop, cards, &normalize(shop, &1))
      read_conditions(shop, offers, req_options)
    end
  end

  defp cards(document) do
    case Floki.find(document, "div.pcard[data-product-id]") do
      [] -> {:error, :malformed_listing}
      cards -> {:ok, cards}
    end
  end

  defp normalize(shop, card) do
    attribute = &(card |> Floki.attribute(&1) |> List.first())
    path = card |> Floki.find("a.pk-bild") |> Floki.attribute("href") |> List.first()

    with {:ok, title} <- ShopFeed.title(attribute.("data-s-title")),
         true <- ShopFeed.sealed_pokemon?(title, nil) || :ignore,
         {:ok, id} <- ShopFeed.product_id(attribute.("data-product-id")),
         true <- is_binary(path) and Regex.match?(@path, path),
         {:ok, price} <- price(attribute.("data-price"), card),
         {:ok, in_stock} <- in_stock(attribute.("data-lager")) do
      {:ok,
       [
         %{
           shop_product_id: id,
           title: title,
           url: "https://#{shop.host}#{path}",
           image_url: image_url(shop, card),
           ean: nil,
           price: price,
           in_stock: in_stock
         }
       ]}
    else
      :ignore -> :ignore
      _ -> :invalid
    end
  end

  defp price(value, card) when is_binary(value) do
    shown = card |> Floki.find(".pk-pris") |> Floki.text() |> String.trim()

    with true <- Regex.match?(@price, value),
         [_, digits] <- Regex.run(@shown_price, shown),
         ^value <- String.replace(digits, [" ", "\u00A0"], "") do
      ShopFeed.decimal_price(value)
    else
      _ -> :error
    end
  end

  defp price(_value, _card), do: :error

  defp in_stock("i-lager"), do: {:ok, true}
  defp in_stock("slut"), do: {:ok, false}
  defp in_stock(_state), do: :error

  # The card's picture is a 400 px rendition; the CDN serves the original
  # without the query.
  defp image_url(shop, card) do
    src = card |> Floki.find("img.bp-prod-img") |> Floki.attribute("src") |> List.first()

    case src && String.split(src, "?", parts: 2) do
      [original | _query] -> ShopFeed.image_url(original, ShopFeed.image_hosts(shop))
      nil -> nil
    end
  end

  # Each in-stock offer's own page states the condition of its copy and, for
  # a product sold in variants, the price of the new one; an offer whose page
  # cannot be read is left out, since an unknown condition is not priced, but
  # too many of those are a failed fetch rather than a few broken pages.
  defp read_conditions(shop, offers, req_options) do
    in_stock = Enum.filter(offers, & &1.in_stock)
    total = length(in_stock)

    with :ok <- few_enough(total),
         {:ok, pages, failed} <- pages(shop, in_stock, req_options, max_failed(total)) do
      warn_unread(shop, failed, total)
      warn_no_new_variant(shop, Enum.count(pages, &match?({_id, %{variant: :unknown}}, &1)))
      {:ok, Enum.flat_map(offers, &with_page(&1, pages))}
    end
  end

  defp few_enough(total) when total > @max_condition_pages, do: {:error, :too_many_pages}
  defp few_enough(_total), do: :ok

  defp warn_unread(_shop, 0, _total), do: :ok

  defp warn_unread(shop, failed, total) do
    Logger.warning(
      "sealed fetch #{shop.key}: #{failed} of #{total} condition pages unread, " <>
        "their offers left out"
    )
  end

  defp warn_no_new_variant(_shop, 0), do: :ok

  defp warn_no_new_variant(shop, count) do
    Logger.warning(
      "sealed fetch #{shop.key}: #{count} offers whose variants name no new copy left out"
    )
  end

  defp max_failed(total), do: max(1, div(total * @max_failed_percent, 100))

  # By product id, what each page says; stops at a page whose failure ends
  # the fetch and as soon as more pages have failed than the fetch forgives.
  defp pages(shop, offers, req_options, max_failed) do
    Enum.reduce_while(offers, {:ok, %{}, 0}, fn offer, {:ok, pages, failed} ->
      case page(shop, offer, req_options) do
        {:ok, page} ->
          {:cont, {:ok, Map.put(pages, offer.shop_product_id, page), failed}}

        {:error, reason} ->
          unread(reason, pages, failed, max_failed, length(offers))
      end
    end)
  end

  defp unread(reason, pages, failed, max_failed, total) do
    cond do
      ends_fetch?(reason) -> {:halt, {:error, reason}}
      failed >= max_failed -> {:halt, {:error, {:condition_pages_failed, failed + 1, total}}}
      true -> {:cont, {:ok, pages, failed + 1}}
    end
  end

  # A refused or rate-limited page ends the fetch so that the worker's own
  # wait applies; any other unreadable page is one offer left out.
  defp ends_fetch?({:http_status, 429}), do: true
  defp ends_fetch?(reason), do: Bot.final?(reason) or not is_nil(Bot.wait_seconds(reason))

  defp with_page(%{in_stock: true} = offer, pages) do
    case Map.get(pages, offer.shop_product_id) do
      %{mark: :excluded} -> []
      # Its variants name no new copy.
      %{variant: :unknown} -> []
      %{mark: mark, variant: variant} -> [offer |> sold_as(variant) |> marked(mark)]
      # Its page could not be read.
      nil -> []
    end
  end

  defp with_page(offer, _pages), do: [offer]

  defp sold_as(offer, :none), do: offer

  defp sold_as(offer, %{price: price, in_stock: in_stock}),
    do: %{offer | price: price, in_stock: in_stock}

  defp marked(offer, :preorder),
    do: offer |> Map.put(:preorder, true) |> Map.put(:in_stock, false)

  defp marked(offer, :store_only),
    do: offer |> Map.put(:preorder, false) |> Map.put(:in_stock, false)

  defp marked(offer, :plain), do: offer

  # An `optional` request: the journal keeps its failure, so a step that
  # replays the fetch does not ask a failing page again and again.
  defp page(shop, offer, req_options) do
    with {:ok, response} <-
           ShopFeed.get(shop, URI.parse(offer.url).path, [], req_options, optional: true),
         {:ok, document} <- ShopFeed.html(response),
         {:ok, description} <- description(document, offer.url),
         {:ok, variant} <- new_variant(document) do
      {:ok, %{mark: ShopFeed.description_mark(shop, description), variant: variant}}
    end
  end

  # The new copy among a product's variants: `:none` for a product its page
  # says has no variants, whose listing price is its only one, and `:unknown`
  # when its variants name no new copy. A page that announces variants and
  # shows none, or says nothing about them, is unread.
  defp new_variant(document) do
    scripts = document |> Floki.find("script") |> Floki.text(js: true)

    case {Regex.run(@has_variants, scripts), Regex.run(@variants, scripts)} do
      {[_, "false"], nil} -> {:ok, :none}
      {[_, "true"], [_, json]} -> json |> Jason.decode() |> new_among()
      _unknown -> {:error, :no_variants}
    end
  end

  defp new_among({:ok, [_ | _] = variants}) do
    case Enum.find(variants, &new?/1) do
      nil -> {:ok, :unknown}
      variant -> sold(variant)
    end
  end

  defp new_among(_malformed), do: {:error, :malformed_variants}

  defp sold(%{"price_raw" => price, "available" => available})
       when is_boolean(available) and (is_integer(price) or is_binary(price)) do
    case ShopFeed.decimal_price(to_string(price)) do
      {:ok, price} -> {:ok, %{price: price, in_stock: available}}
      :error -> {:error, :malformed_variants}
    end
  end

  defp sold(_variant), do: {:error, :malformed_variants}

  defp new?(%{"title" => title}) when is_binary(title),
    do: Matcher.normalize(title) == @new_variant

  defp new?(_variant), do: false

  # The description of the offer's own product, from the page's JSON-LD; a
  # page whose JSON-LD does not describe the offer is not read.
  defp description(document, url) do
    document
    |> Floki.find(~s(script[type="application/ld+json"]))
    |> Enum.flat_map(&json_ld/1)
    |> Enum.find_value({:error, :no_description}, fn
      %{"url" => ^url, "description" => text} when is_binary(text) -> {:ok, text}
      _product -> nil
    end)
  end

  defp json_ld(script) do
    case script |> Floki.text(js: true) |> Jason.decode() do
      {:ok, data} -> products(data)
      {:error, _reason} -> []
    end
  end

  defp products(list) when is_list(list), do: Enum.flat_map(list, &products/1)
  defp products(%{"@graph" => graph}), do: Enum.flat_map(graph, &products/1)
  defp products(%{"@type" => "Product"} = product), do: [product]

  defp products(%{"@type" => types} = product) when is_list(types),
    do: if("Product" in types, do: [product], else: [])

  defp products(_node), do: []
end
