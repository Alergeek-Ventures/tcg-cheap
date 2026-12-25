defmodule TcgCheap.Sealed.ShopFeed.GoogleFeed do
  @moduledoc """
  Reads a shop's Google Merchant product feed (Atom, or RSS 2.0, with `g:`
  fields) at its `feed_path` in one request. Shoper publishes it for the
  whole shop at `/console/integration/execute/name/GoogleProductSearch`; such
  exports reach tens of megabytes, so the response may be up to 64 MB.

  Configured `singles_categories` prefixes of `g:product_type` identify singles first,
  regardless of title; they use the same validation with a 0.10 zł minimum.
  Otherwise a product counts when it is sealed Pokémon
  (`TcgCheap.Sealed.ShopFeed.sealed_pokemon?/2` on its title and
  `g:product_type`). Its price is `g:price`, or a lower `g:sale_price`
  while `g:sale_price_effective_date` (if given) includes now, in the shop's
  `currency`;
  `g:availability` "in stock" (or `in_stock`) is in stock, "out of stock",
  "preorder" and "backorder" are not; "preorder" is a pre-order (`preorder`).
  Shoper exports pre-orders as "in stock" too, with a `g:max_handling_time`
  of 0: their shipping time ("PREORDER", "Planowana premiera: …") names no
  days, while stock ships in one or more, so such a product is a pre-order.
  An "in stock" product whose `g:product_type` names a pre-order (Shoper
  shops file them under "Przedsprzedaże", read like a title by
  `TcgCheap.Sealed.Matcher.preorder_title?/1`) is a pre-order too. A sold-out
  product at the shop's `sold_out_price` is not read. Links and images must be on the shop's
  host; EANs come from `g:gtin`. See `TcgCheap.Sealed.ShopFeed` for the shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Ean, Matcher, Shop, ShopFeed}

  alias TcgCheap.Sealed.ShopFeed.XmlRecords

  @max_body_bytes 64_000_000
  @fields [
    ["g:id"],
    ["title"],
    ["g:product_type"],
    ["link"],
    ["g:image_link"],
    ["g:availability"],
    ["g:shipping", "g:max_handling_time"],
    ["g:price"],
    ["g:sale_price"],
    ["g:sale_price_effective_date"],
    ["g:gtin"]
  ]

  # Google accepts both formats; the root element tells them apart.
  @rss_root ~r/\A\s*(?:<\?xml[^>]*\?>\s*)?<rss[\s>]/

  @impl true
  def fetch(%Shop{} = shop, req_options) do
    opts = [max_body_bytes: @max_body_bytes]

    with {:ok, response} <- ShopFeed.get(shop, shop.feed_path, [], req_options, opts),
         {:ok, entries} <-
           XmlRecords.parse(
             response.body,
             record_path(response.body),
             @fields,
             &included?(&1, shop)
           ) do
      now = DateTime.utc_now()
      {:ok, ShopFeed.offers(shop, entries, &normalize(shop, now, &1))}
    end
  end

  defp record_path(body) do
    if Regex.match?(@rss_root, body), do: ["rss", "channel", "item"], else: ["feed", "entry"]
  end

  # Products with an invalid title are kept for normalize/3 to count.
  defp included?(entry, shop) do
    case ShopFeed.title(XmlRecords.text(entry, ["title"])) do
      {:ok, title} ->
        ShopFeed.single?(shop, XmlRecords.text(entry, ["g:product_type"])) or
          ShopFeed.sealed_pokemon?(title, XmlRecords.text(entry, ["g:product_type"]))

      :error ->
        true
    end
  end

  defp normalize(shop, now, entry) do
    text = &XmlRecords.text(entry, [&1])

    category = text.("g:product_type")
    kind = if ShopFeed.single?(shop, category), do: :single, else: :sealed

    with {:ok, title} <- ShopFeed.title(text.("title")),
         {:ok, id} <- ShopFeed.product_id(text.("g:id")),
         {:ok, _uri} <- ShopFeed.https_url(text.("link"), [shop.host]),
         {:ok, price} <- price(text.("g:price"), shop.currency, kind),
         {:ok, sale_price} <-
           sale_price(
             text.("g:sale_price"),
             text.("g:sale_price_effective_date"),
             now,
             shop.currency,
             kind
           ),
         {:ok, availability} <-
           availability(
             text.("g:availability"),
             XmlRecords.text(entry, ["g:shipping", "g:max_handling_time"]),
             category
           ) do
      price = lower(sale_price, price)

      offer =
        %{
          kind: kind,
          category: category && String.slice(category, 0, 300),
          shop_product_id: id,
          title: title,
          url: text.("link"),
          image_url: ShopFeed.image_url(text.("g:image_link"), ShopFeed.image_hosts(shop)),
          ean: Ean.normalize(text.("g:gtin")),
          price: price
        }
        |> Map.merge(availability)

      if unpriced?(offer, shop), do: :ignore, else: {:ok, [offer]}
    else
      _ -> :invalid
    end
  end

  defp price(value, currency, kind) when is_binary(value) do
    case String.split(value, " ") do
      [amount, ^currency] -> ShopFeed.decimal_price(amount, kind)
      _ -> :error
    end
  end

  defp price(_value, _currency, _kind), do: :error

  # A sold-out product at the shop's placeholder price has no price to show.
  defp unpriced?(%{in_stock: false, preorder: false, price: price}, %Shop{
         sold_out_price: %Decimal{} = placeholder
       }),
       do: Decimal.eq?(price, placeholder)

  defp unpriced?(_offer, _shop), do: false

  # A "sale" price above the regular one is not a sale.
  defp lower(nil, price), do: price
  defp lower(sale_price, price), do: Decimal.min(sale_price, price)

  defp sale_price(nil, _dates, _now, _currency, _kind), do: {:ok, nil}
  defp sale_price(value, nil, _now, currency, kind), do: price(value, currency, kind)

  defp sale_price(value, dates, now, currency, kind) do
    with [from, to] <- String.split(dates, "/"),
         {:ok, from, _offset} <- DateTime.from_iso8601(from),
         {:ok, to, _offset} <- DateTime.from_iso8601(to),
         {:ok, price} <- price(value, currency, kind) do
      if DateTime.compare(now, from) != :lt and DateTime.compare(now, to) != :gt,
        do: {:ok, price},
        else: {:ok, nil}
    else
      _ -> :error
    end
  end

  # A Shoper pre-order: "in stock" with no days to ship.
  defp availability(value, "0", _category) when value in ["in stock", "in_stock"],
    do: {:ok, %{in_stock: false, preorder: true}}

  defp availability(value, _handling_time, category) when value in ["in stock", "in_stock"] do
    preorder? = is_binary(category) and Matcher.preorder_title?(category)
    {:ok, %{in_stock: not preorder?, preorder: preorder?}}
  end

  defp availability("preorder", _handling_time, _category),
    do: {:ok, %{in_stock: false, preorder: true}}

  defp availability(value, _handling_time, _category)
       when value in ["out of stock", "out_of_stock", "backorder"],
       do: {:ok, %{in_stock: false, preorder: false}}

  defp availability(_value, _handling_time, _category), do: :error
end
