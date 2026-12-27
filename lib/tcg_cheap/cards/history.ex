defmodule TcgCheap.Cards.History do
  @moduledoc """
  One card's Cardmarket trend over the last few months, in the region's
  currency, for the history section of its page. `TcgCheap.Cards.DailyPrice`
  stores the trend in EUR, one row a day the catalogue import ran; a day
  without a row is a gap in the chart. The rate is the one the page already
  uses for the card's trend, so every day is converted alike.
  """

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Reference
  alias TcgCheap.Sealed.Market

  @days 90

  @type t :: %{
          since: Date.t(),
          today: Date.t(),
          points: [{Date.t(), Decimal.t()}],
          first: Date.t() | nil,
          last: Date.t() | nil,
          low: Decimal.t() | nil,
          high: Decimal.t() | nil
        }

  @doc "The days of history a card page shows."
  @spec days() :: pos_integer()
  def days, do: @days

  @doc """
  The stored trend of one card over the last `days/0` days ending today,
  converted into the market's currency at `rate` (the page's euro rate).

  `card` is a card with its `cardmarket_price` loaded. `variant` picks the
  trend the page prices: reverse holos have their own. A stored day whose
  trend is only Cardmarket's placeholder (`Reference.trend/2`) is a gap.
  """
  @spec of(map(), atom(), map(), Market.t(), Date.t()) :: t()
  def of(card, variant, rate, market, today \\ Date.utc_today())

  def of(%{cardmarket_id: nil}, _variant, _rate, %Market{}, today) do
    since = Date.add(today, -(@days - 1))
    %{since: since, today: today, points: [], first: nil, last: nil, low: nil, high: nil}
  end

  def of(card, variant, rate, %Market{} = market, today) do
    since = Date.add(today, -(@days - 1))

    # Days stored before the import left placeholders out still hold them. A
    # day has no lowest price of its own, so today's judges it. It covers the
    # reverse holo too: it is the lowest price of any print.
    low = card.cardmarket_price && card.cardmarket_price.low

    points =
      card.cardmarket_id
      |> Cards.card_history!(since, today)
      |> Enum.flat_map(fn day ->
        case day |> trend(variant) |> Reference.trend(low) |> Market.in_market(rate, market) do
          %Decimal{} = price -> [{day.priced_on, price}]
          nil -> []
        end
      end)

    prices = Enum.map(points, &elem(&1, 1))

    %{
      since: since,
      today: today,
      points: points,
      first: points |> List.first() |> then(&(&1 && elem(&1, 0))),
      last: points |> List.last() |> then(&(&1 && elem(&1, 0))),
      low: if(prices == [], do: nil, else: Enum.min(prices, Decimal)),
      high: if(prices == [], do: nil, else: Enum.max(prices, Decimal))
    }
  end

  @doc "The print whose trend `of/5` reads: a patterned print has none of its own."
  @spec print(atom()) :: :normal | :reverse
  def print(:reverse), do: :reverse
  def print(_variant), do: :normal

  defp trend(%{trend_holo: holo}, :reverse), do: holo
  defp trend(%{trend: trend}, _variant), do: trend
end
