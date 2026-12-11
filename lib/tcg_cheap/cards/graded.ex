defmodule TcgCheap.Cards.Graded do
  @moduledoc """
  Slabs and raw cards in a market's shops today: the priciest in-stock graded
  offers with their company and grade, how many graded and raw offers the
  market has, and where the same card is in stock both graded and raw (its
  normal print), what the slab asks over the raw copy.

  A slab and a raw card are not one market: the guide separates them, and
  never presents a graded ask as the card's value. A market whose shops sell
  no graded cards comes back with an empty list, not with raw prices called
  graded.
  """

  import Ecto.Query

  alias TcgCheap.Cards.{Card, Guide, Price, Set}
  alias TcgCheap.Repo
  alias TcgCheap.Sealed.{Cache, Market, Shops}

  @limit 25
  @max_limit 100

  @type slab :: %{
          card: map(),
          set: map(),
          shop: String.t(),
          shop_name: String.t(),
          offer_url: String.t() | nil,
          price: Decimal.t(),
          cardmarket: Decimal.t() | nil,
          grading: String.t(),
          language: String.t(),
          variant: atom() | nil,
          condition: atom() | nil
        }

  @type gap :: %{
          card: map(),
          set: map(),
          raw: Decimal.t(),
          graded: Decimal.t(),
          grading: String.t(),
          premium: Decimal.t(),
          ratio: Decimal.t() | nil,
          shop: String.t(),
          shop_name: String.t()
        }

  @type result :: %{
          market: String.t(),
          currency: String.t(),
          on: Date.t(),
          shop_count: non_neg_integer(),
          graded: non_neg_integer(),
          raw: non_neg_integer(),
          slabs: [slab()],
          gaps: [gap()]
        }

  @doc """
  The market's graded offers, at most `limit` slabs (at most #{@max_limit}),
  dearest first, and up to that many cards in stock both graded and raw, by
  the premium the slab asks. Shared for the cache's lifetime: the ranking is
  read once per market and cut here, and the read takes the time itself.
  """
  @spec graded(Market.t(), keyword()) :: result()
  def graded(%Market{} = market, opts \\ []) do
    limit = opts |> Keyword.get(:limit, @limit) |> max(1) |> min(@max_limit)

    result =
      Cache.fetch({:graded_cards, market.code}, fn ->
        read(market, DateTime.utc_now())
      end)

    Map.merge(result, %{
      slabs: Enum.take(result.slabs, limit),
      gaps: Enum.take(result.gaps, limit)
    })
  end

  defp read(market, now) do
    today = DateTime.to_date(now)

    if Shops.singles?(market) do
      counts = counts(market)

      %{
        market: market.code,
        currency: market.currency,
        on: today,
        shop_count: counts.shops,
        graded: counts.graded,
        raw: counts.raw,
        slabs: slabs(market, today),
        gaps: gaps(market)
      }
    else
      %{
        market: market.code,
        currency: market.currency,
        on: today,
        shop_count: 0,
        graded: 0,
        raw: 0,
        slabs: [],
        gaps: []
      }
    end
  end

  # The market's in-stock graded and ungraded offers that count in its
  # prices, without what they show yet.
  defp counted(market) do
    from(o in subquery(Guide.compared_query(market, :all_cards)),
      join: c in Card,
      on: c.id == o.card_id,
      join: s in Set,
      on: s.id == c.tcgdex_set_id,
      where: o.in_stock and s.language == "en"
    )
  end

  defp counts(market) do
    from([o, _c, _s] in counted(market),
      select: %{
        shops: count(o.shop, :distinct),
        graded: filter(count(o.id), not is_nil(o.grading)),
        raw: filter(count(o.id), is_nil(o.grading))
      }
    )
    |> Repo.one()
  end

  # The priciest slabs the market has in stock, one per offer, with the
  # Cardmarket trend converted once.
  defp slabs(market, today) do
    rate = Market.cardmarket_rate(market, today)

    from([o, c, s] in counted(market),
      left_join: p in Price,
      on: p.cardmarket_id == c.cardmarket_id,
      where: not is_nil(o.grading),
      order_by: [desc: o.price, asc: c.id],
      limit: ^@max_limit,
      select: %{
        card: c,
        set: s,
        shop: o.shop,
        url: o.url,
        price: o.price,
        grading: o.grading,
        language: o.language,
        variant: o.variant,
        condition: o.condition,
        trend: p.trend
      }
    )
    |> Repo.all()
    |> Enum.map(&slab(&1, rate, market))
  end

  defp slab(offer, rate, market) do
    offer
    |> Map.drop([:trend, :url])
    |> Map.merge(%{
      shop_name: Shops.name(offer.shop),
      offer_url: offer.url,
      cardmarket: Market.in_market(offer.trend, rate, market),
      language: offer.language || "en"
    })
  end

  # Cards with both a graded and a normal raw offer in stock: the cheapest of
  # each side, the grade of the cheapest slab, and what the slab asks over the
  # raw copy.
  defp gaps(market) do
    rows =
      from([o, _c, _s] in counted(market),
        group_by: o.card_id,
        select: %{
          card_id: o.card_id,
          graded: filter(min(o.price), not is_nil(o.grading)),
          raw: filter(min(o.price), is_nil(o.grading) and o.variant == :normal)
        }
      )
      |> Repo.all()
      |> Enum.flat_map(fn row ->
        if row.graded && row.raw,
          do: [Map.merge(row, %{premium: Decimal.sub(row.graded, row.raw)})],
          else: []
      end)
      |> Enum.sort_by(& &1.premium, {:desc, Decimal})
      |> Enum.take(@max_limit)

    ids = Enum.map(rows, & &1.card_id)

    slabs =
      from([o, c, s] in counted(market),
        where: not is_nil(o.grading) and c.id in ^ids,
        select: %{
          card: c,
          set: s,
          card_id: c.id,
          price: o.price,
          grading: o.grading,
          shop: o.shop
        }
      )
      |> Repo.all()
      |> Enum.group_by(& &1.card_id)
      |> Map.new(fn {card_id, offers} ->
        {card_id, Enum.min_by(offers, & &1.price, Decimal, fn -> nil end)}
      end)

    Enum.flat_map(rows, fn row ->
      case Map.get(slabs, row.card_id) do
        nil ->
          []

        slab ->
          [
            %{
              card: slab.card,
              set: slab.set,
              raw: row.raw,
              graded: row.graded,
              grading: slab.grading,
              premium: row.premium,
              ratio: ratio(row.graded, row.raw),
              shop: slab.shop,
              shop_name: Shops.name(slab.shop)
            }
          ]
      end
    end)
  end

  # A converted and rounded raw price can be zero: no ratio rather than a
  # division by it.
  defp ratio(graded, raw) do
    if Decimal.positive?(raw), do: graded |> Decimal.div(raw) |> Decimal.round(2)
  end
end
