defmodule TcgCheap.Sealed.Plausibility do
  @moduledoc """
  Judges whether an automatically matched offer's price is plausible for its
  product, so `TcgCheap.Sealed.Refresh` can hold a wrong match out of prices
  (`Offer.held_product_id`) until an administrator assigns or excludes it. Two
  references judge an in-stock offer, in this order:

    * the median of the lowest in-stock prices (`price`, the item without
      delivery) of the other shops of the same home country (`Shop.country`),
      when at least 3 of them have the product in stock. Only that country's
      shops count: prices differ between countries for good reasons (a
      Japanese booster costs half as much in the Netherlands as in Poland). An
      offer under 65% of it is held: far more often another edition (a Chinese
      booster under an English title, its language seen only on the photo) or
      another product than a real deal;
    * when that country has fewer than 3 other shops with the product, the
      product's Cardmarket trend converted to PLN without delivery, from the
      latest NBP rate. Cardmarket sees all of Europe, so its trend is a
      coarser reference and its prices differ from a country's much more;
      only an offer under 15% of it is held. A trend that is missing, zero or
      older than two weeks cannot judge: the nightly import has not refreshed
      it, and a stale European price says nothing about a shop's price today.
      The trend can only hold: it never shows a held offer again. A country
      whose shops fall below 3 and rise again would otherwise release an offer
      held at 50% of their median (usually far more than 15% of the European
      trend) and hold it again day after day, its price entering the history
      on the shown days.

  Without either reference an offer cannot be judged and keeps its state: a
  held offer stays held, a shown one stays shown. Only the country reference
  shows a held offer again; an administrator can always assign or exclude it.
  Manual assignments are never judged, but count in the country reference like
  every other offer, held ones included.
  """

  alias TcgCheap.Sealed.{Market, PriceGuide, Shops}

  @min_ratio Decimal.new("0.65")
  @trend_min_ratio Decimal.new("0.15")
  @min_other_shops 3
  @max_trend_age_days 14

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

  @type product :: %{
          required(:id) => term(),
          required(:cardmarket_trend) => Decimal.t() | nil,
          required(:cardmarket_price_updated_on) => Date.t() | nil
        }

  @typedoc "A price an offer is judged against and the source it came from."
  @type basis :: %{price: Decimal.t(), source: :shops | :cardmarket}
  @type rate :: %{required(:rate) => Decimal.t()} | nil

  @doc "The least share of the other shops' median a plausible price is."
  @spec min_ratio() :: Decimal.t()
  def min_ratio, do: @min_ratio

  @doc "The least share of the Cardmarket trend a plausible price is."
  @spec trend_min_ratio() :: Decimal.t()
  def trend_min_ratio, do: @trend_min_ratio

  @doc """
  The verdict on every automatically matched (or held) in-stock offer that has
  a reference, by offer id: `:implausible` under the reference's ratio, else
  `:plausible`. `offers` are every current offer, `products` the catalogue's
  products (for their Cardmarket trend) and `today` the day the prices are
  judged on.
  """
  @spec judge([offer()], [product()], Date.t(), rate()) ::
          %{term() => :implausible | :plausible}
  def judge(offers, products, %Date{} = today, rate) do
    lowest = lowest_prices(offers)
    products = Map.new(products, &{&1.id, &1})

    for offer <- offers,
        offer.in_stock and not offer.manual?,
        # A nil product (an unmatched offer) filters the offer out.
        product = product(offer),
        reference =
          reference(lowest, Map.get(products, product), product, offer.shop, today, rate),
        reference != nil,
        # The trend only holds: an offer already held keeps its state until its
        # country's shops find it plausible (or an administrator acts). Were
        # the trend allowed to release it, an offer under 50% of the shops'
        # median but above 15% of the European trend would toggle in and out of
        # the prices whenever its country crosses 3 other shops.
        not (reference.source == :cardmarket and offer.held_product_id != nil),
        into: %{} do
      {offer.id, verdict(offer.price, reference)}
    end
  end

  @doc """
  The reference an offer of `shop` for `product` is judged against and its
  source: the other shops' median (`:shops`), or the product's Cardmarket
  trend converted to PLN (`:cardmarket`) when the country has fewer than 3
  other shops with it. `nil` when neither can judge. `offers` are every
  current offer. A held offer is not judged against the trend (`judge/4`).
  """
  @spec reference([offer()], product(), String.t(), Date.t(), rate()) :: basis() | nil
  def reference(offers, product, shop, %Date{} = today, rate),
    do: reference(lowest_prices(offers), product, product.id, shop, today, rate)

  defp reference(lowest, product, product_id, shop, today, rate) do
    case country_reference(lowest, product_id, shop) do
      %Decimal{} = price -> %{price: price, source: :shops}
      nil -> trend_reference(product, today, rate)
    end
  end

  defp country_reference(lowest, product, shop) do
    others =
      for {other, price} <- Map.get(lowest, {product, country(shop)}, %{}),
          other != shop,
          do: price

    if length(others) >= @min_other_shops, do: PriceGuide.median(others)
  end

  # A trend in EUR, at the latest NBP rate, without shipping: the offer's
  # price is the item's, as the country reference is too.
  defp trend_reference(%{cardmarket_trend: %Decimal{} = trend} = product, today, rate) do
    with true <- Decimal.positive?(trend),
         true <- recent_trend?(product.cardmarket_price_updated_on, today),
         true <- is_map(rate),
         %Decimal{} = price <- Market.to_pln(trend, rate) do
      %{price: price, source: :cardmarket}
    else
      _ -> nil
    end
  end

  defp trend_reference(_product, _today, _rate), do: nil

  defp recent_trend?(%Date{} = updated_on, today),
    do: Date.diff(today, updated_on) <= @max_trend_age_days

  defp recent_trend?(_updated_on, _today), do: false

  defp verdict(price, %{price: reference, source: source}) do
    if Decimal.lt?(price, Decimal.mult(reference, min_ratio(source))),
      do: :implausible,
      else: :plausible
  end

  defp min_ratio(:shops), do: @min_ratio
  defp min_ratio(:cardmarket), do: @trend_min_ratio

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
