defmodule TcgCheap.Sealed.Plausibility do
  @moduledoc """
  Judges whether an automatically matched offer's price is plausible for its
  product. An in-stock offer under 65% of what the other shops of its country
  usually ask is far more often another edition (a Chinese booster under an
  English title, its language seen only on the photo) or another product than
  a real deal, so `TcgCheap.Sealed.Refresh` holds it out of prices
  (`Offer.held_product_id`) until an administrator assigns or excludes it.

  The reference is the median of the lowest in-stock prices (`price`, the item
  without delivery) of the other shops of the same home country (`Shop.country`)
  for the product, when at least 3 of them have it in stock. Only that
  country's shops count: prices differ between countries for good reasons (a
  Japanese booster costs half as much in the Netherlands as in Poland). Without
  a reference an offer cannot be judged and keeps its state: a held offer stays
  held, a shown one stays shown. Manual assignments are never judged, but count
  in the reference like every other offer, held ones included.
  """

  alias TcgCheap.Sealed.{PriceGuide, Shops}

  @min_ratio Decimal.new("0.65")
  @min_other_shops 3

  @type offer :: %{
          required(:id) => term(),
          required(:shop) => String.t(),
          required(:price) => Decimal.t(),
          required(:in_stock) => boolean(),
          required(:manual?) => boolean(),
          required(:product_id) => term(),
          required(:held_product_id) => term(),
          optional(atom()) => term()
        }

  @doc "The least share of the reference a plausible price is."
  @spec min_ratio() :: Decimal.t()
  def min_ratio, do: @min_ratio

  @doc """
  The verdict on every automatically matched (or held) in-stock offer that has
  a reference, by offer id: `:implausible` under `min_ratio/0` of it, else
  `:plausible`. `offers` are every current offer.
  """
  @spec judge([offer()]) :: %{term() => :implausible | :plausible}
  def judge(offers) do
    lowest = lowest_prices(offers)

    for offer <- offers,
        offer.in_stock and not offer.manual?,
        # A nil product (an unmatched offer) filters the offer out.
        product = product(offer),
        %Decimal{} = reference <- [country_reference(lowest, product, offer.shop)],
        into: %{} do
      {offer.id, verdict(offer.price, reference)}
    end
  end

  @doc """
  The reference price an offer of `shop` for `product` is judged against, nil
  when fewer than 3 other shops of its country have the product in stock.
  `offers` are every current offer.
  """
  @spec reference([offer()], term(), String.t()) :: Decimal.t() | nil
  def reference(offers, product, shop),
    do: offers |> lowest_prices() |> country_reference(product, shop)

  defp country_reference(lowest, product, shop) do
    others =
      for {other, price} <- Map.get(lowest, {product, country(shop)}, %{}),
          other != shop,
          do: price

    if length(others) >= @min_other_shops, do: PriceGuide.median(others)
  end

  defp verdict(price, reference) do
    if Decimal.lt?(price, Decimal.mult(reference, @min_ratio)),
      do: :implausible,
      else: :plausible
  end

  # The product an offer stands for: its match, or the one it is held from.
  defp product(offer), do: offer.product_id || offer.held_product_id

  # By product and the shops' home country, each shop's lowest in-stock price.
  defp lowest_prices(offers) do
    for offer <- offers, offer.in_stock, product = product(offer), reduce: %{} do
      acc ->
        Map.update(acc, {product, country(offer.shop)}, %{offer.shop => offer.price}, fn shops ->
          Map.update(shops, offer.shop, offer.price, &Decimal.min(&1, offer.price))
        end)
    end
  end

  # Nil for a shop no longer configured: its offers stop being current with
  # its last fetch.
  defp country(shop) do
    case Shops.fetch(shop) do
      {:ok, %{country: country}} -> country
      :error -> nil
    end
  end
end
