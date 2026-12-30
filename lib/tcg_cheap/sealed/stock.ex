defmodule TcgCheap.Sealed.Stock do
  @moduledoc """
  Which products a market has in stock. Poland reads the availability stored
  on each product; another market derives it from its shops' current offers
  at the market's compared prices (`TcgCheap.Sealed.Market.compared/3`).
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Cache, Market}

  @doc """
  The products some shop of the market has in stock now at a compared price
  (one that counts in its verdicts), as the market's lists order them. A
  pre-order is not in stock. `priced` lists the products the market can
  price, cheapest first, each at the price its row shows: its in-stock offers'
  when it has any, else its pre-orders' (as `TcgCheap.Sealed.Summary` rates
  them).
  """
  @spec in_stock_ids(Market.t(), DateTime.t()) :: MapSet.t(Ecto.UUID.t())
  def in_stock_ids(%Market{} = market, %DateTime{}), do: market_stock(market).in_stock

  @doc """
  The products some shop of the market sells now at a compared price, from
  stock or as a pre-order.

  This is the one rule behind where a product is indexed outside Poland: its
  page's robots meta and alternates (`TcgCheapWeb.SEO.Product`) and the
  region's sitemap (`TcgCheapWeb.CrawlController`) both read this set, so
  they name the same products.
  """
  @spec offered_ids(Market.t(), DateTime.t()) :: MapSet.t(Ecto.UUID.t())
  def offered_ids(%Market{} = market, %DateTime{}), do: market_stock(market).offered

  @doc """
  The filter for products in stock in the market: the stored availability
  for Poland, else the ids in stock now.
  """
  @spec in_stock_filter(Market.t(), DateTime.t()) :: keyword()
  def in_stock_filter(market, %DateTime{}) do
    if market == Market.poland(),
      do: [available: true],
      else: [id: [in: MapSet.to_list(market_stock(market).in_stock)]]
  end

  @doc """
  The arguments that order the product list: nil for Poland, which orders by
  the availability stored on each product; otherwise its products in stock and
  on pre-order now. `sort` `:asc` or `:desc` orders every list, Poland's
  too, by the price its rows show, those the market cannot price last.
  """
  @spec list_order(Market.t(), DateTime.t(), :asc | :desc | nil) ::
          %{
            optional(:in_stock) => [Ecto.UUID.t()],
            optional(:preorder) => [Ecto.UUID.t()],
            optional(:priced) => [Ecto.UUID.t()],
            optional(:sort) => :asc | :desc
          }
          | nil
  def list_order(market, now, sort \\ nil)

  # `priced` binds every product the market can price (a few thousand ids)
  # into each page's query; cheap enough as an id array, a ranks table would be
  # the next step if the catalogue grows much larger.
  def list_order(%Market{} = market, %DateTime{}, sort) when sort in [:asc, :desc],
    do: %{priced: market_stock(market).priced, sort: sort}

  def list_order(market, %DateTime{}, nil) do
    if market == Market.poland() do
      nil
    else
      stock = market_stock(market)
      %{in_stock: MapSet.to_list(stock.in_stock), preorder: MapSet.to_list(stock.preorder)}
    end
  end

  # The products a market's shops have in stock, and those they sell as a
  # pre-order, from their current offers at the market's compared prices: what
  # `available` and `lowest_preorder_price` store for Poland. Shared like the
  # other whole-site reads: offers change with the shop fetches, not with the
  # reader's time. The read takes the time itself: the cache runs it again
  # later, with no reader, and a time kept from the first one would never move
  # the cutoff of current offers.
  defp market_stock(market) do
    Cache.fetch({:market_stock, market.code}, fn ->
      now = DateTime.utc_now()

      offers =
        now
        |> Sealed.current_offers(:all,
          select: [
            :product_id,
            :price,
            :shop_price,
            :currency,
            :market_prices,
            :in_stock,
            :preorder
          ]
        )
        |> Enum.filter(&(&1.product_id && (&1.in_stock or &1.preorder)))
        |> Market.compared(market, DateTime.to_date(now))

      {in_stock, preorders} = Enum.split_with(offers, & &1.in_stock)

      %{
        in_stock: MapSet.new(in_stock, & &1.product_id),
        preorder: MapSet.new(preorders, & &1.product_id),
        offered: MapSet.new(offers, & &1.product_id),
        priced: priced(offers)
      }
    end)
  end

  # Each product's price as its row shows it, cheapest product first. With
  # nothing in stock its pre-orders are rated (Summary.build/5 makes the same
  # choice), so the order follows the figure on the row.
  defp priced(offers) do
    offers
    |> Enum.group_by(& &1.product_id)
    |> Enum.map(fn {product_id, offers} ->
      in_stock = for offer <- offers, offer.in_stock, do: offer.price
      prices = if in_stock == [], do: Enum.map(offers, & &1.price), else: in_stock
      {product_id, Enum.min(prices, Decimal)}
    end)
    |> Enum.sort_by(&elem(&1, 1), Decimal)
    |> Enum.map(&elem(&1, 0))
  end
end
