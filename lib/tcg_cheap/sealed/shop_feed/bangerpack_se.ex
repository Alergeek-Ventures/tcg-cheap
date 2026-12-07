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
  offer prices nothing and is not asked for). The page's JSON-LD
  `description` is the product's specification list, ending in the shop's
  `Skick` (condition) line, and only that text is read: no navigation, no
  translations and no other product of the page. The shop's
  `excluded_description_phrases` drop an offer whose copy the shop calls
  anything other than new (a B-stock or a damaged box), through
  `TcgCheap.Sealed.ShopFeed.description_mark/2`. The description must belong
  to the offer's own page (the JSON-LD `url` is the offer's); a page that
  cannot be read, or whose JSON-LD is missing, leaves its offer out of the
  fetch, as an unknown condition is not priced, and the fetch fails when more
  than a tenth of the pages fail. A refusal or a rate limit ends it at once,
  as for any other request.

  The listing's script data also names the products the shop has announced
  but not released (`FORBOK`, its "kommer snart" page): every one of them is
  sold out, and its page offers a notification when it arrives, not a
  purchase, so they stay sold out here.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  require Logger

  alias TcgCheap.Bot
  alias TcgCheap.Sealed.{Shop, ShopFeed}

  @path ~r|\A/[a-z0-9-]+(?:/[a-z0-9-]+){1,3}\z|
  @price ~r/\A[1-9][0-9]{0,6}\z/
  @shown_price ~r/\A([0-9][0-9 \x{00A0}]*) kr\z/u
  # Failed product pages, in percent of the ones read, after which the fetch
  # fails instead of leaving those offers out.
  @max_failed_percent 10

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
      [original | _query] -> ShopFeed.image_url(original, image_hosts(shop))
      nil -> nil
    end
  end

  # Each in-stock offer's own page states the condition of its copy; an offer
  # whose page cannot be read is left out, since an unknown condition is not
  # priced, but too many of those are a failed fetch rather than a shop that
  # happens to hold a few B-stock products.
  defp read_conditions(shop, offers, req_options) do
    in_stock = Enum.filter(offers, & &1.in_stock)

    case condition_marks(shop, in_stock, req_options) do
      {:ok, marks, failed} -> finish_conditions(shop, offers, marks, failed, length(in_stock))
      {:error, reason} -> {:error, reason}
    end
  end

  defp finish_conditions(_shop, _offers, _marks, failed, total)
       when failed * 100 > total * @max_failed_percent,
       do: {:error, {:condition_pages_failed, failed, total}}

  defp finish_conditions(shop, offers, marks, failed, total) do
    if failed > 0 do
      Logger.warning(
        "sealed fetch #{shop.key}: #{failed} of #{total} condition pages unread, " <>
          "their offers left out"
      )
    end

    {:ok, mark_offers(offers, marks)}
  end

  defp condition_marks(shop, offers, req_options) do
    Enum.reduce_while(offers, {:ok, %{}, 0}, fn offer, {:ok, marks, failed} ->
      case condition(shop, offer, req_options) do
        {:ok, mark} ->
          {:cont, {:ok, Map.put(marks, offer.shop_product_id, mark), failed}}

        {:error, reason} ->
          step_failure(reason, marks, failed)
      end
    end)
  end

  defp step_failure(reason, marks, failed) do
    if ends_fetch?(reason),
      do: {:halt, {:error, reason}},
      else: {:cont, {:ok, marks, failed + 1}}
  end

  defp mark_offers(offers, marks) do
    Enum.flat_map(offers, fn
      %{in_stock: true} = offer ->
        case Map.get(marks, offer.shop_product_id) do
          :plain -> [offer]
          # Its page states a condition other than new, or could not be read.
          _excluded -> []
        end

      offer ->
        [offer]
    end)
  end

  # A refused or rate-limited page ends the fetch so that the worker's own
  # wait applies; any other unreadable page is one offer left out.
  defp ends_fetch?({:http_status, 429}), do: true

  defp ends_fetch?(reason),
    do: Bot.final?(reason) or not is_nil(Bot.wait_seconds(reason))

  defp condition(shop, offer, req_options) do
    with {:ok, response} <-
           ShopFeed.get(shop, URI.parse(offer.url).path, [], req_options, optional: true),
         {:ok, document} <- ShopFeed.html(response),
         {:ok, description} <- description(document, offer.url) do
      {:ok, ShopFeed.description_mark(shop, description)}
    end
  end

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
