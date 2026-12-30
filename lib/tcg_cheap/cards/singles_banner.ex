defmodule TcgCheap.Cards.SinglesBanner do
  @moduledoc """
  The singles banner of a market, in its currency: the card a shop sells
  furthest under its Cardmarket price (with delivery where a shop at home
  competes, else the bare trend, as a singles verdict compares), how many cards are in stock in the market's shops and how many
  of them undercut Cardmarket.
  """

  alias TcgCheap.Cards.{Expensive, Guide}
  alias TcgCheap.Sealed.{Cache, Market, PriceGuide}

  @price_floor_pln Decimal.new(20)

  @doc """
  The Cardmarket trend from which a banner names a card, as a deal or as one
  of the most valuable (20 zł, or as much in the market's currency); nil when
  the rate is unknown.
  """
  @spec price_floor(Market.t()) :: Decimal.t() | nil
  def price_floor(%Market{} = market),
    do: Market.pln_limit(@price_floor_pln, market, Date.utc_today())

  @doc """
  The banner across all expansions, for the card list without one: the best
  deal among the cards in stock in the market, how many there are of the
  catalogue's cards, how many undercut Cardmarket, the most valuable one and
  how many shops sell them. Shared for a few minutes.

  The count of the cards in stock and the share undercutting Cardmarket come
  from the card list's own entries (`TcgCheap.Cards.Guide.discovery/1`): the
  shops-only counter of the list shows the same count, so the fact and the
  list cannot state numbers read on either side of a fetch. The share is a
  share of the cards in stock, so that count bounds it.
  """
  @spec market(Market.t()) :: map()
  def market(%Market{} = market) do
    banner = Cache.fetch({:singles_market, market.code}, fn -> read_market(market) end)
    in_stock = in_stock(market)

    banner
    |> Map.put(:in_stock, in_stock)
    |> Map.update!(:cheaper, &min(&1, in_stock))
  end

  @doc """
  The banner of one expansion's `cards` with the `deal` among them
  (`best_deal/2`) and the `images` of the cards it shows: how many of the
  set's cards are in stock in the market and what the whole set costs at its
  cards' Cardmarket trends (`Guide.price/1`).
  """
  @spec of_set([map()], map() | nil, map()) :: map()
  def of_set(cards, deal, images) do
    priced = Enum.map(cards, &Guide.price/1) |> Enum.reject(&is_nil/1)
    stocked = Enum.filter(cards, & &1.offer_price)
    shops = stocked |> Enum.map(&Map.get(&1, :offer_shop)) |> Enum.uniq()

    %{
      deal: deal && deal_view(deal, images),
      in_stock: Enum.count(cards, & &1.offer_price),
      cheaper: cheaper(cards),
      total: length(cards),
      # The shops the in-stock cards come from.
      shops: Enum.reject(shops, &is_nil/1),
      # Every in-stock card is priced without delivery and one shop sells them
      # all: the set reads as one in a market without singles shops at home.
      bare?: stocked != [] and Enum.all?(stocked, & &1.abroad_only?) and length(shops) == 1,
      # A sum missing some cards' prices would understate the set.
      set_price:
        if(priced != [] and length(priced) == length(cards),
          do: Enum.reduce(priced, &Decimal.add/2)
        )
    }
  end

  @doc """
  The card sold furthest under its Cardmarket price with delivery, nil when
  there is none. First editions have no reference of their own, and an old
  card's trend does not say what it costs (see `Guide.card_verdict/4`).
  """
  @spec best_deal([map()], Market.t()) :: map() | nil
  def best_deal(cards, %Market{} = market) do
    case price_floor(market) do
      nil -> nil
      floor -> best_deal_from(cards, floor)
    end
  end

  defp best_deal_from(cards, floor) do
    cards
    |> Enum.filter(
      &(cheaper?(&1) and "firstEdition" not in &1.variants and
          not Expensive.old_card?(&1) and
          Decimal.gte?(&1.cardmarket_trend, floor))
    )
    |> Enum.map(&{&1, Decimal.div(&1.normal_offer.price, &1.cardmarket_delivered)})
    |> Enum.filter(fn {_card, ratio} -> Decimal.gte?(ratio, PriceGuide.deal_min_ratio()) end)
    |> Enum.min_by(&elem(&1, 1), Decimal, fn -> {nil, nil} end)
    |> elem(0)
  end

  defp read_market(market) do
    cards = Guide.market_cards(market)
    deal = best_deal(cards, market)
    deal = deal && Guide.with_public_identity(deal)
    # A card in stock that Cardmarket does not price has no price to rank by.
    top =
      cards
      |> Enum.filter(&Guide.price/1)
      |> Enum.max_by(&Guide.price/1, Decimal, fn -> nil end)

    %{
      deal: deal && deal_view(deal, Guide.images([deal])),
      cheaper: cheaper(cards),
      total: Guide.catalogue_size(),
      # The whole catalogue has no price of its own, as a set does.
      set_price: nil,
      bare?: false,
      top: top && %{card: top, price: Guide.price(top)},
      shops: Guide.shop_count(market)
    }
  end

  # The card list's count of the cards in stock, from the entry its
  # shops-only counter reads (`Guide.discovery/1`), so both pages state one
  # number.
  defp in_stock(market) do
    {_cards, _more, count} = Guide.discovery(market).available
    count
  end

  defp deal_view(deal, images) do
    %{
      card: deal,
      price: deal.normal_offer.price,
      shop: deal.normal_offer.shop,
      abroad_only?: deal.abroad_only?,
      trend: deal.cardmarket_delivered,
      image: Map.fetch!(images, deal.id),
      path: deal.public_path
    }
  end

  defp cheaper(cards), do: Enum.count(cards, &cheaper?/1)

  defp cheaper?(%{
         normal_offer: %{price: price},
         cardmarket_delivered: %Decimal{} = delivered
       }),
       do: Decimal.lt?(price, delivered)

  defp cheaper?(_card), do: false
end
