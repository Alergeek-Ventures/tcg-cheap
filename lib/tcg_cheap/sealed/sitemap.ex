defmodule TcgCheap.Sealed.Sitemap do
  @moduledoc """
  The sitemap's `lastmod` dates: the day a product page's lowest in-stock
  price (`TcgCheap.Sealed.DailyPrice`, `TcgCheap.Sealed.MarketDailyPrice`)
  last changed by more than an exchange rate moves it. A page without history
  has no date. Card pages have none: their only daily history, the
  Cardmarket trend, changes slightly for most cards every day.
  """

  import Ecto.Query

  alias TcgCheap.Repo
  alias TcgCheap.Sealed.{DailyPrice, Market, MarketDailyPrice}

  # A shop abroad has its price converted at the day's rate, which moves it by
  # well under one percent; a shop's own change is hardly ever that small.
  @rate_step Decimal.new("0.01")

  @doc "The day each product's lowest price in the market last changed, by product id."
  @spec product_dates([Ecto.UUID.t()], Market.t()) :: %{Ecto.UUID.t() => Date.t()}
  def product_dates([], _market), do: %{}

  def product_dates(ids, market) do
    from(d in history(market),
      where: d.product_id in ^ids,
      windows: [history: [partition_by: d.product_id, order_by: d.date]],
      select: %{
        key: d.product_id,
        day: d.date,
        price: d.lowest_price,
        previous: over(lag(d.lowest_price), :history)
      }
    )
    |> last_change()
  end

  # Poland's history is its own table, the other markets share one.
  defp history(market) do
    if market == Market.poland(),
      do: DailyPrice,
      else: from(d in MarketDailyPrice, where: d.market == ^market.code)
  end

  # The first day of a history counts as a change when it has a price: the page
  # got it. A product only ever on pre-order has no in-stock price and no date.
  defp last_change(history) do
    from(h in subquery(history),
      where:
        is_nil(h.price) != is_nil(h.previous) or
          fragment("abs(? - ?)", h.price, h.previous) > h.previous * ^@rate_step,
      group_by: h.key,
      select: {h.key, max(h.day)}
    )
    |> Repo.all()
    |> Map.new()
  end
end
