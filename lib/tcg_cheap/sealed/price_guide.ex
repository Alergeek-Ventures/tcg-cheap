defmodule TcgCheap.Sealed.PriceGuide do
  alias TcgCheap.Sealed.Market

  @moduledoc """
  Judges the cheapest price you can buy a product at right now, twice.

  `verdict/4` is the guide's answer: is it a good price today? The typical
  price is the median of today's shops' item prices, one per shop (its lowest
  in-stock item price, the product alone, without delivery), when at least 3
  shops have the product. The cheapest offer is the lowest compared price: a
  shop abroad's with delivery. When it is a shop abroad's, the typical price is
  instead the median of the shops' prices with delivery
  (`Market.delivered_price/2`), so that both sides of the comparison carry
  delivery; the verdict then says `typical_with_delivery`. A shop at home that
  publishes no delivery price is left out of that median, and `typical_shops`
  says how many shops it is of (`item_typical` stays the median without
  delivery, for sums of several products). Then a price is
  never rated good when delivery costs more than the product itself
  (`delivery_over_item`): such an offer is rated normal at best. A price
  is good up to 95% of it, normal up to 110%, and expensive above that, so
  the cheapest offer is good when it clearly undercuts the typical shop.
  A good price must also be at most 95% of each known reference: the usual
  price of the last 30 days (see `past/3`) and the Cardmarket trend with
  shipping to Poland, in PLN. The good limit is the lowest of these
  (`good_limits` has each). Both limits are rounded down to the market's
  step, so a price seen in a physical shop can be judged against the shown
  limits directly and no price above 95%/110% of the typical one is rated
  better than it is.

  Prices and references are in one market's currency (`TcgCheap.Sealed.Market`;
  złoty and PLN above are Poland's): the limits are whole units where a unit
  is small (złoty, forints, kronor), and 0.10 euro in a euro market or 0.10
  pound in the United Kingdom.

  With fewer than 3 shops to compare the Cardmarket trend with a tracked parcel from
  Germany stands in for the shops' typical price (`:cardmarket`): good up to
  95% of it, normal up to 110%, with the same rounded-down limits, and a good
  price must also be at most 95% of the 30-day usual price when known. It is
  never rated good when that parcel costs more than the bare Cardmarket
  price (`cardmarket_delivery_over_item`), mirroring `delivery_over_item`:
  the best such a price can be is normal. Without a Cardmarket price with
  delivery there is not enough data (the bare trend is context only). The
  verdict is never anchored on an official (MSRP) price: only prices you can
  actually buy at count.

  `past/3` shows the history, as on flight price graphs: is it a good price
  for this product historically? The usual price (`usual/2`) is the median
  of the daily lowest in-stock price over the last 30 days, counting only
  days when some shop had stock, when there are at least 7 such days; the
  same 95%/110% limits make it `:low`, `:usual` or `:high`. Beyond the good
  limit above it does not change the verdict. The usual price is only of the days
  whose price is of the same kind as today's, both without delivery or both with
  it (`TcgCheap.Sealed.ComparableDays`), when they are at least half of the days
  with stock. Where the kind of some days cannot be told, it is known only when
  they make no difference. The good limit has its own rule (`usual_at_least/2`).
  """

  @min_shops 3
  @window_days 30
  @min_days_with_stock 7
  @kinds [:same, :with_delivery, :without_delivery, :unknown]
  @good_factor Decimal.new("0.95")
  @normal_factor Decimal.new("1.10")
  @deal_min_ratio Decimal.new("0.6")

  @type status ::
          :good | :normal | :expensive | :cardmarket | :insufficient_data | :out_of_stock
  @type past_status :: :low | :usual | :high | :insufficient_data | :out_of_stock

  @typedoc "A day of a product's history; `kind` as `TcgCheap.Sealed.ComparableDays` marks it, else `:same`."
  @type day :: %{
          required(:date) => Date.t(),
          required(:lowest_price) => Decimal.t() | nil,
          optional(:kind) => :same | :with_delivery | :without_delivery | :unknown,
          optional(atom()) => term()
        }
  @type offer :: %{
          required(:price) => Decimal.t(),
          required(:shop) => String.t(),
          optional(atom()) => term()
        }
  @typedoc "A verdict; `premiere` is the day a product nobody sells yet comes out (`TcgCheap.Sealed.Summary`)."
  @type t :: %{
          required(:status) => status(),
          required(:cheapest) => offer() | nil,
          required(:shop_prices) => [%{shop: String.t(), price: Decimal.t()}],
          required(:typical) => Decimal.t() | nil,
          required(:typical_source) => :shops | :cardmarket | nil,
          required(:typical_shops) => non_neg_integer(),
          required(:item_typical) => Decimal.t() | nil,
          required(:typical_with_delivery) => boolean(),
          required(:delivery_over_item) => boolean(),
          required(:cardmarket_delivery_over_item) => boolean(),
          required(:good_max) => integer() | Decimal.t() | nil,
          required(:good_limits) => %{
            optional(:shops | :past | :cardmarket) => integer() | Decimal.t()
          },
          required(:normal_max) => integer() | Decimal.t() | nil,
          optional(:premiere) => Date.t()
        }
  @type past :: %{
          status: past_status(),
          typical: Decimal.t() | nil,
          days_with_stock: non_neg_integer(),
          bound: %{price: Decimal.t(), days: pos_integer()} | nil,
          good_max: integer() | Decimal.t() | nil,
          normal_max: integer() | Decimal.t() | nil,
          last_known: %{price: Decimal.t(), date: Date.t()} | nil
        }

  def min_shops, do: @min_shops
  def window_days, do: @window_days
  def min_days_with_stock, do: @min_days_with_stock

  @doc """
  Today's verdict for a product given its current in-stock offers (each
  `price` its compared price; an offer that carries an `item_price`, as
  `Market.compared/3` makes it, has the typical price taken from that, else
  from `price`; when the cheapest is a shop abroad's, the typical price is
  taken from the prices with delivery instead), the
  bare Cardmarket trend in the market's currency (context, and the price
  the Cardmarket parcel is weighed against) and the references a good price
  must also undercut: `past:` the usual price (`usual_at_least/2`) and `cardmarket:`
  the Cardmarket trend with shipping in the market's currency, each nil when
  unknown. With fewer than 3 shops and a known `cardmarket:` reference that
  reference is the typical price (`typical_source: :cardmarket`,
  `typical_with_delivery: true`); with only the bare trend the status is
  `:cardmarket` and there are no limits. `stand_in?: false` (pre-orders) keeps
  the `cardmarket:` reference as a good-price bound only.
  """
  @spec verdict(
          [offer()],
          Decimal.t() | nil,
          [{:past | :cardmarket, Decimal.t() | nil} | {:stand_in?, boolean()}],
          Market.t()
        ) ::
          t()
  def verdict(in_stock_offers, cardmarket_price, references, market \\ Market.poland()) do
    shop_prices =
      in_stock_offers
      |> Enum.group_by(& &1.shop, & &1.price)
      |> Enum.map(fn {shop, prices} -> %{shop: shop, price: Enum.min(prices, Decimal)} end)
      |> Enum.sort_by(& &1.price, Decimal)

    cheapest = cheapest(in_stock_offers, market)
    with_delivery? = cheapest != nil and not Market.domestic?(cheapest.shop, market)
    typical_prices = typical_prices(in_stock_offers, with_delivery?, market)
    delivered = reference(references, :cardmarket)
    # Pre-orders still bound a good price by Cardmarket, but it does not
    # stand in for too few shops: before the premiere the trend is unreliable.
    stand_in = if Keyword.get(references, :stand_in?, true), do: delivered

    {typical, source, rated?} = typical_source(typical_prices, stand_in, cardmarket_price)

    with_delivery? = with_delivery?(source, rated?, with_delivery?)
    delivery_over_item? = delivery_over_item?(with_delivery?, cheapest)

    cardmarket_over? =
      cardmarket_parcel_over?(rated? and source == :cardmarket, cardmarket_price, delivered)

    over? = delivery_over_item? or cardmarket_over?

    limits = verdict_limits(source, rated?, typical, references, market)

    status = status(cheapest, typical, source, limits, over?, rated?)

    Map.merge(limits, %{
      status: status,
      cheapest: cheapest,
      shop_prices: shop_prices,
      typical: typical,
      typical_source: source,
      typical_shops: length(typical_prices),
      item_typical: item_typical(in_stock_offers, market),
      typical_with_delivery: with_delivery?,
      delivery_over_item: delivery_over_item?,
      cardmarket_delivery_over_item: cardmarket_over?
    })
  end

  @doc """
  The offer with the lowest compared price, nil without offers. Of equal prices
  a shop at home's: whether the comparison has delivery in it must not hang on
  the order of the offers.
  """
  @spec cheapest([offer()], Market.t()) :: offer() | nil
  def cheapest(offers, market) do
    # The first of equal prices is taken.
    offers
    |> Enum.sort_by(&(not Market.domestic?(&1.shop, market)))
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  # The reference a price is rated against: the shops' median with enough
  # shops, else Cardmarket with delivery, else the bare trend as context.
  # With nothing in stock there is nothing to rate: the bare trend stays
  # context (as before Cardmarket could stand in at all), with no limits.
  defp typical_source([], _delivered, cardmarket_price) do
    if match?(%Decimal{}, cardmarket_price),
      do: {cardmarket_price, :cardmarket, false},
      else: {nil, nil, false}
  end

  defp typical_source(typical_prices, delivered, cardmarket_price) do
    cond do
      length(typical_prices) >= @min_shops -> {median(typical_prices), :shops, true}
      match?(%Decimal{}, delivered) -> {delivered, :cardmarket, true}
      match?(%Decimal{}, cardmarket_price) -> {cardmarket_price, :cardmarket, false}
      true -> {nil, nil, false}
    end
  end

  defp verdict_limits(:shops, _rated?, typical, references, market),
    do: typical |> limits(market) |> with_good_limits(references, market)

  defp verdict_limits(_source, true, typical, references, market),
    do: typical |> limits(market) |> with_good_limits(references, market, :cardmarket)

  defp verdict_limits(_source, false, _typical, _references, market),
    do: Map.put(limits(nil, market), :good_limits, %{})

  defp status(nil, _typical, _source, _limits, _over?, _rated?), do: :out_of_stock
  defp status(_cheapest, nil, _source, _limits, _over?, _rated?), do: :insufficient_data
  defp status(_cheapest, _typical, :cardmarket, _limits, _over?, false), do: :cardmarket

  defp status(cheapest, _typical, _source, limits, over?, _rated?) do
    rated = rate(cheapest.price, limits, {:good, :normal, :expensive})
    if over?, do: not_good(rated), else: rated
  end

  # A good price that costs more in delivery than the product is no
  # recommendation: it is the cheapest of offers that all carry delivery.
  defp not_good(:good), do: :normal
  defp not_good(status), do: status

  defp delivery_over_item?(true, %{item_price: %Decimal{} = item, price: price}),
    do: price |> Decimal.sub(item) |> Decimal.gt?(item)

  defp delivery_over_item?(_with_delivery?, _cheapest), do: false

  defp with_delivery?(:shops, _rated?, with_delivery?), do: with_delivery?
  # The Cardmarket reference a thin product is rated against carries its parcel.
  defp with_delivery?(:cardmarket, true, _with_delivery?), do: true
  defp with_delivery?(_source, _rated?, _with_delivery?), do: false

  # The parcel added to the bare Cardmarket trend costs more than the product
  # itself: such a price is normal at best, as with a shop abroad's delivery.
  defp cardmarket_parcel_over?(true, %Decimal{} = bare, %Decimal{} = delivered),
    do: delivered |> Decimal.sub(bare) |> Decimal.gt?(bare)

  defp cardmarket_parcel_over?(_rated?, _bare, _delivered), do: false

  defp reference(references, key) do
    Enum.find_value(references, fn
      {^key, %Decimal{} = value} -> value
      _other -> nil
    end)
  end

  defp item_typical(in_stock_offers, market) do
    prices = typical_prices(in_stock_offers, false, market)
    if length(prices) >= @min_shops, do: median(prices)
  end

  # One price per shop, its lowest: of the item alone, or with delivery when the
  # price rated against them has it. A shop whose delivery is unknown has no
  # price with it.
  defp typical_prices(in_stock_offers, with_delivery?, market) do
    in_stock_offers
    |> Enum.group_by(& &1.shop, fn offer ->
      if with_delivery?,
        do: Market.delivered_price(offer, market),
        else: Map.get(offer, :item_price, offer.price)
    end)
    |> Enum.flat_map(fn {_shop, prices} ->
      case Enum.reject(prices, &is_nil/1) do
        [] -> []
        known -> [Enum.min(known, Decimal)]
      end
    end)
  end

  @doc """
  How the cheapest current offer (nil when out of stock) compares with the
  product's daily history up to `today`; `bound` is the price a good one must
  undercut (`usual_at_least/2`) and the number of days it is the median of.
  """
  @spec past([day()], offer() | nil, Date.t(), Market.t()) :: past()
  def past(history, cheapest, %Date{} = today, market \\ Market.poland()) do
    typical = usual(history, today)
    limits = limits(typical, market)

    status =
      cond do
        cheapest == nil -> :out_of_stock
        typical == nil -> :insufficient_data
        true -> rate(cheapest.price, limits, {:low, :usual, :high})
      end

    Map.merge(limits, %{
      status: status,
      typical: typical,
      days_with_stock: history |> window_prices(today, [:same]) |> length(),
      bound: bound(history, today),
      last_known: last_known(history)
    })
  end

  @doc """
  The usual price up to `today`: the median daily lowest in-stock price of
  the last 30 days, or nil with fewer than 7 days with stock. Only days of the
  same kind as today's price count, and the price is nil when they are under
  half of the days with stock, so that a few days are not called the usual of
  30. With days of an unknown kind it is nil unless it is the same whichever of
  them are of that kind.
  """
  @spec usual([day()], Date.t()) :: Decimal.t() | nil
  def usual(history, %Date{} = today) do
    prices = window_prices(history, today, [:same])

    if length(prices) >= @min_days_with_stock and
         length(prices) * 2 >= length(window_prices(history, today, @kinds)) do
      unknown = window_prices(history, today, [:unknown])
      usual = median(prices)
      # The highest and the lowest the median can be with some of those days.
      highest = median(prices ++ Enum.filter(unknown, &Decimal.gt?(&1, usual)))
      lowest = median(prices ++ Enum.filter(unknown, &Decimal.lt?(&1, usual)))
      if Decimal.equal?(highest, lowest), do: usual
    end
  end

  @doc """
  What a good price is measured against for the last 30 days: the lowest of the
  usual price (`usual/2`), when there is one, the median of all days with stock
  and the median of those without the days known to have delivery that today's
  price lacks, the medians from 7 days; nil with none. So a good price is never
  over what the product usually cost at all, nor beside a line that calls it
  dear, nor good only because past prices had delivery in them. The days of the
  same kind alone do not count without a usual price: a day is known best when
  it asked today's price, so after a drop they are mostly the days since.
  """
  @spec usual_at_least([day()], Date.t()) :: Decimal.t() | nil
  def usual_at_least(history, today) do
    with %{price: price} <- bound(history, today), do: price
  end

  # That price and how many days it is the median of.
  defp bound(history, today) do
    medians =
      for kinds <- [@kinds, @kinds -- [:with_delivery]],
          prices = window_prices(history, today, kinds),
          length(prices) >= @min_days_with_stock,
          do: %{price: median(prices), days: length(prices)}

    usual =
      for %Decimal{} = price <- [usual(history, today)],
          do: %{price: price, days: length(window_prices(history, today, [:same]))}

    Enum.min_by(medians ++ usual, & &1.price, Decimal, fn -> nil end)
  end

  @doc """
  How many whole percent `price` is under `reference`; `nil` when it is not
  under it or rounds to 0 %, so that no "-0%" is shown.
  """
  @spec discount_percent(Decimal.t(), Decimal.t()) :: pos_integer() | nil
  def discount_percent(price, reference) do
    if Decimal.lt?(price, reference) do
      percent =
        Decimal.new(1)
        |> Decimal.sub(Decimal.div(price, reference))
        |> Decimal.mult(100)
        |> Decimal.round(0)
        |> Decimal.to_integer()

      if percent > 0, do: percent
    end
  end

  @doc """
  The least a deal's price may be of its reference: more than 40% under it, an
  offer is more often matched to the wrong product (half a booster box, a
  promo's other print) than a real deal.
  """
  @spec deal_min_ratio() :: Decimal.t()
  def deal_min_ratio, do: @deal_min_ratio

  # The prices of the window's days of these kinds.
  defp window_prices(history, today, kinds) do
    window_start = Date.add(today, -(@window_days - 1))

    for %{date: date, lowest_price: %Decimal{} = price} = day <- history,
        Date.compare(date, window_start) != :lt and Date.compare(date, today) != :gt,
        Map.get(day, :kind, :same) in kinds,
        do: price
  end

  # A good price is good against every known reference.
  defp with_good_limits(limits, references, market, base \\ :shops) do
    good_limits =
      for {source, %Decimal{} = price} <- references,
          into: %{base => limits.good_max},
          do: {source, good_max(price, market)}

    Map.merge(limits, %{
      good_max: good_limits |> Map.values() |> Enum.min(Decimal),
      good_limits: good_limits
    })
  end

  @doc """
  The good and normal limits around a typical price: 95% and 110% of it,
  rounded down to the market's limit step (nil limits without a price).
  """
  @spec limits(Decimal.t() | nil, Market.t()) :: %{
          good_max: integer() | Decimal.t() | nil,
          normal_max: integer() | Decimal.t() | nil
        }
  def limits(nil, _market), do: %{good_max: nil, normal_max: nil}

  def limits(typical, market),
    do: %{
      good_max: good_max(typical, market),
      normal_max: floor_limit(Decimal.mult(typical, @normal_factor), market)
    }

  defp good_max(typical, market), do: floor_limit(Decimal.mult(typical, @good_factor), market)

  defp floor_limit(value, market) do
    case Market.limit_step(market) do
      1 ->
        whole_zloty(value)

      %Decimal{} = step ->
        value |> Decimal.div(step) |> Decimal.round(0, :floor) |> Decimal.mult(step)
    end
  end

  @doc "Rates a price against a verdict's (or past's) limits, naming the three outcomes."
  def rate(price, %{good_max: good_max, normal_max: normal_max}, {good, normal, expensive}) do
    cond do
      Decimal.compare(price, good_max) != :gt -> good
      Decimal.compare(price, normal_max) != :gt -> normal
      true -> expensive
    end
  end

  @doc "The median of a non-empty list of prices."
  @spec median([Decimal.t(), ...]) :: Decimal.t()
  def median(prices) do
    sorted = Enum.sort(prices, Decimal)
    count = length(sorted)
    middle = div(count, 2)

    if rem(count, 2) == 1 do
      Enum.at(sorted, middle)
    else
      sorted |> Enum.slice(middle - 1, 2) |> Enum.reduce(&Decimal.add/2) |> Decimal.div(2)
    end
  end

  defp whole_zloty(value), do: value |> Decimal.round(0, :floor) |> Decimal.to_integer()

  defp last_known(history) do
    history
    |> Enum.filter(&match?(%{lowest_price: %Decimal{}}, &1))
    |> Enum.max_by(& &1.date, Date, fn -> nil end)
    |> case do
      nil -> nil
      day -> %{price: day.lowest_price, date: day.date}
    end
  end
end
