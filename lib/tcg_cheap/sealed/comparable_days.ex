defmodule TcgCheap.Sealed.ComparableDays do
  @moduledoc """
  The past days of a product's price history that today's cheapest price can be
  compared with: a shop at home's price has no delivery in it, a shop abroad's
  has (`TcgCheap.Sealed.Market`), and a day of one kind says nothing about a
  price of the other.

  A stored day has its lowest price, not the shop that asked it, so its kind is
  read from the product's offers that were current then:

    * an offer that still asks exactly the day's price set it;
    * with no such offer, any of them may have.

  When those offers are all of one kind, so is the day. Otherwise its kind is
  unknown: a price no shop asks any more says something changed, so such days
  are marked, not left out silently. `TcgCheap.Sealed.PriceGuide.usual/2` gives
  a usual price only when it is the same with them and without them.

  A price with delivery below what the product alone used to cost is lower for
  certain. So when today's price has delivery, the days without it still count
  towards the limit of a good price
  (`TcgCheap.Sealed.PriceGuide.usual_at_least/2`).
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Market, PriceGuide}

  @typedoc "An offer at its compared price, with the times it was first and last seen."
  @type offer :: %{
          required(:shop) => String.t(),
          required(:price) => Decimal.t(),
          required(:inserted_at) => DateTime.t(),
          required(:last_seen_at) => DateTime.t(),
          optional(atom()) => term()
        }

  @doc """
  The offers of the products that may have set a price in the last
  `PriceGuide.window_days/0` days, current or not, at their compared prices in
  the market, by product id.
  """
  @spec offers([Ecto.UUID.t()], Market.t(), Date.t()) :: %{Ecto.UUID.t() => [offer()]}
  def offers(product_ids, market, %Date{} = today) do
    # An offer counts for some days after its shop was last read.
    since =
      today
      |> Date.add(-(PriceGuide.window_days() - 1) - current_days())
      |> DateTime.new!(~T[00:00:00])

    since
    |> Sealed.list_offers_seen_since_for_products!(product_ids,
      query: [
        select: [
          :product_id,
          :shop,
          :price,
          :shop_price,
          :currency,
          :market_prices,
          :inserted_at,
          :last_seen_at
        ]
      ]
    )
    |> Market.compared(market, today)
    |> Enum.group_by(& &1.product_id)
  end

  @doc """
  The days of `history` with a price, each with its `kind`: the `:same` as the
  `cheapest` offer's, the other one (`:with_delivery` or `:without_delivery`),
  or `:unknown`. With nothing to compare (`nil`) the history as it is.
  """
  @spec mark([PriceGuide.day()], PriceGuide.offer() | nil, [offer()], Market.t()) ::
          [PriceGuide.day()]
  def mark(history, nil, _offers, _market), do: history

  def mark(history, cheapest, offers, market) do
    domestic? = Market.domestic?(cheapest.shop, market)

    offers =
      for offer <- offers do
        %{
          domestic?: Market.domestic?(offer.shop, market),
          price: offer.price,
          from: DateTime.to_date(offer.inserted_at),
          to: offer.last_seen_at |> DateTime.to_date() |> Date.add(current_days())
        }
      end

    for %{lowest_price: %Decimal{} = price, date: date} <- history do
      kind = offers |> kinds(date, price) |> kind(domestic?)
      %{date: date, lowest_price: price, kind: kind}
    end
  end

  # Of a day by whether the shops that may have set its price are at home, and
  # whether the shop of today's price is.
  defp kind([same], same), do: :same
  defp kind([true], false), do: :without_delivery
  defp kind([false], true), do: :with_delivery
  defp kind(_kinds, _domestic?), do: :unknown

  defp kinds(offers, date, price) do
    current =
      Enum.filter(
        offers,
        &(Date.compare(&1.from, date) != :gt and Date.compare(&1.to, date) != :lt)
      )

    asking =
      case Enum.filter(current, &Decimal.equal?(&1.price, price)) do
        [] -> current
        same_price -> same_price
      end

    asking |> Enum.map(& &1.domestic?) |> Enum.uniq()
  end

  defp current_days, do: div(Sealed.current_for_seconds(), 86_400)
end
