defmodule TcgCheap.Sealed.AgentTools.PriceHistory do
  @moduledoc """
  A product's stored daily prices in one market (`action:` `:list`) and the
  removal of single past days a wrong offer match wrote (`:remove`).

  A removal clears the shop price of a day, the way a day no shop had the
  product is stored, instead of deleting the row: in Poland the row also
  carries the Cardmarket trend, which the catalogue import wrote and which
  must stay, and for every other market the two read the same everywhere the
  history is shown.
  """

  use Ash.Resource.Actions.Implementation

  require Logger

  alias Ash.Error.Action.InvalidArgument
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.AgentTools.Json
  alias TcgCheap.Sealed.{CacheWarmup, Market, Product, ProductPage}

  @markets Market.all() |> Enum.map_join(", ", & &1.code)

  @impl true
  def run(input, opts, _context) do
    args = input.arguments

    with {:ok, product} <- product(args),
         {:ok, market} <- market(args.market) do
      run(opts[:action], args, product, market)
    end
  end

  defp run(:list, args, product, market) do
    since = Map.get(args, :since) || Date.add(today(), -(ProductPage.history_days() - 1))
    days = history(product, market, since)

    {:ok,
     %{
       product: Json.product(product),
       market: market.code,
       currency: market.currency,
       since: since,
       days: Enum.map(days, &day(&1, market))
     }}
  end

  defp run(:remove, args, product, market) do
    dates = args.dates |> Enum.uniq() |> Enum.sort(Date)

    with :ok <- removable(dates) do
      removed = dates |> stored_days(product, market) |> Enum.sort_by(& &1.date, Date)
      nothing_stored = dates -- Enum.map(removed, & &1.date)

      clear(removed, market)
      if removed != [], do: log(product, market, removed, args.reason)

      {:ok,
       %{
         product: Json.product(product),
         market: market.code,
         currency: market.currency,
         reason: args.reason,
         removed: Enum.map(removed, &%{date: &1.date, lowest_price: &1.lowest_price}),
         nothing_stored: nothing_stored
       }}
    end
  end

  # The day a fetch stores prices for (UTC, as `TcgCheap.Sealed.Refresh`).
  defp today, do: DateTime.utc_now() |> DateTime.to_date()

  defp history(product, market, since) do
    if market == Market.poland(),
      do: Sealed.list_price_history!(product.id, since),
      else: Sealed.list_market_price_history!(product.id, market.code, since)
  end

  # A day whose row holds no shop price is one to report as nothing stored,
  # and one that may have no row at all.
  defp stored_days(dates, product, market) do
    days =
      if market == Market.poland(),
        do: Sealed.list_daily_prices_for!(product.id, dates),
        else: Sealed.list_market_daily_prices_for!(product.id, market.code, dates)

    Enum.filter(days, &match?(%Decimal{}, &1.lowest_price))
  end

  defp clear(days, market) do
    Enum.each(days, fn day ->
      if market == Market.poland(),
        do: Sealed.clear_daily_price!(day),
        else: Sealed.clear_market_daily_price!(day)
    end)

    # The home page's deals and banners read the history too, and keep what
    # they read for minutes: read them again as after a changing job.
    if days != [], do: CacheWarmup.reread_soon()
  end

  defp removable(dates) do
    case Enum.filter(dates, &(Date.compare(&1, today()) != :lt)) do
      [] ->
        :ok

      later ->
        {:error,
         invalid(
           :dates,
           "cannot remove #{Enum.map_join(later, ", ", &Date.to_iso8601/1)}: only past days " <>
             "can be removed; today's price is written again by the next fetch, so fix the " <>
             "match instead"
         )}
    end
  end

  defp log(product, market, removed, reason) do
    Logger.info(
      "Removed price points: product=#{product.slug} (#{product.id}), market=#{market.code}, " <>
        "dates=#{Enum.map_join(removed, ", ", &Date.to_iso8601(&1.date))}, " <>
        "prices=#{Enum.map_join(removed, ", ", &to_string(&1.lowest_price))}, " <>
        "reason=#{String.replace(reason, ~r/\s+/, " ")}"
    )
  end

  # Only Poland's history keeps the Cardmarket trend, written by the
  # catalogue import, which a removed day must keep.
  defp day(day, market) do
    fields = Map.take(day, [:date, :lowest_price, :shops_in_stock])

    if market == Market.poland(),
      do: Map.put(fields, :cardmarket_trend, day.cardmarket_trend),
      else: fields
  end

  defp product(%{slug: slug}) when is_binary(slug) do
    case Sealed.get_product_by_slug(slug) do
      {:ok, %Product{} = product} -> {:ok, product}
      _ -> {:error, invalid(:slug, "no such product")}
    end
  end

  defp product(%{id: id}) when is_binary(id) do
    case Sealed.get_product(id) do
      {:ok, %Product{} = product} -> {:ok, product}
      _ -> {:error, invalid(:id, "no product with this id")}
    end
  end

  defp product(_args), do: {:error, invalid(:slug, "give the product's slug or id")}

  defp market(code) do
    case Market.fetch(code) do
      {:ok, market} -> {:ok, market}
      :error -> {:error, invalid(:market, "unknown market; use one of #{@markets}")}
    end
  end

  defp invalid(field, message), do: InvalidArgument.exception(field: field, message: message)
end
