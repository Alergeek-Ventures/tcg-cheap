defmodule TcgCheap.Sealed.AgentTools.PriceHistory do
  @moduledoc """
  A product's stored daily prices in one market (`action:` `:list`) and the
  removal of single past days a wrong offer match wrote (`:remove`).

  A removal clears the whole day's shop price - the lowest price of all the
  shops that had the product that day - the way a day no shop had the product
  is stored, instead of deleting the row: in Poland the row also carries the
  Cardmarket trend, which the catalogue import wrote and which must stay, and
  for every other market the two read the same everywhere the history is
  shown. All the listed days are cleared in one transaction, under the lock a
  price recomputation takes, or none is.
  """

  use Ash.Resource.Actions.Implementation

  require Logger

  alias Ash.Error.Action.InvalidArgument
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.AgentTools.Json
  alias TcgCheap.Sealed.{CacheWarmup, Market, Product, ProductPage, Refresh}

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
    days = ProductPage.price_history(product.id, market, since)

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

    with :ok <- removable(dates),
         {:ok, removed, nothing_stored} <- clear(product, market, dates) do
      if removed != [] do
        log(product, market, removed, args.reason)

        # The home page's deals and banners read the history too, and keep what
        # they read for minutes: read them again as after a changing job.
        CacheWarmup.reread_soon()
      end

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

  # A day whose row holds no shop price is one to report as nothing stored, and
  # one that may have no row at all.
  defp stored_days(dates, product, market) do
    query = [filter: [date: [in: dates]]]

    days =
      if market == Market.poland(),
        do: Sealed.list_price_history!(product.id, hd(dates), query: query),
        else: Sealed.list_market_price_history!(product.id, market.code, hd(dates), query: query)

    Enum.filter(days, &match?(%Decimal{}, &1.lowest_price))
  end

  # One transaction under the lock a recomputation takes, so a failure anywhere
  # leaves every listed day as it was and a running recompute cannot interleave.
  # The log line and the cache re-read happen only after the commit.
  defp clear(product, market, dates) do
    case Refresh.with_recompute_lock(fn -> do_clear(product, market, dates) end) do
      {:ok, {removed, nothing_stored}} ->
        {:ok, removed, nothing_stored}

      {:error, %InvalidArgument{} = error} ->
        {:error, error}

      {:error, error} ->
        {:error,
         invalid(
           :dates,
           "nothing was removed; the days could not be cleared together: " <> cause(error)
         )}
    end
  end

  defp do_clear(product, market, dates) do
    days = dates |> stored_days(product, market) |> Enum.sort_by(& &1.date, Date)

    case clear_all(days, market) do
      :ok -> {:ok, {days, dates -- Enum.map(days, & &1.date)}}
      {:error, error} -> {:error, error}
    end
  rescue
    error -> {:error, error}
  end

  defp clear_all(days, market) do
    Enum.reduce_while(days, :ok, fn day, :ok ->
      case clear_day(day, market) do
        {:ok, _record, _notifications} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  # Nothing subscribes to price notifications; drop them inside the transaction,
  # as the other sealed writes do.
  defp clear_day(day, market) do
    if market == Market.poland(),
      do: Sealed.clear_daily_price(day, return_notifications?: true),
      else: Sealed.clear_market_daily_price(day, return_notifications?: true)
  end

  # The cause of a failed write for the operator: an Ash error class holds the
  # underlying errors, whose own messages carry no breadcrumbs; the stack frames
  # a raised error appends are cut off.
  defp cause(%{errors: [_ | _] = errors}), do: Enum.map_join(errors, "; ", &cause/1)

  defp cause(error) do
    message = error |> Exception.message() |> String.replace(~r/\s+/, " ") |> String.trim()

    message
    |> String.replace_prefix("** ", "")
    |> String.split(~r/ \([a-z_0-9]+ \d+\.\d+/, parts: 2)
    |> hd()
    |> String.slice(0, 300)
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
             "(UTC) can be removed; fixing the match recomputes today's price at once, so fix " <>
             "the match instead"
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

  # Both given: accepted only when they name the same product, so a client with
  # a diverging pair never clears another product's history.
  defp product(%{slug: slug, id: id}) when is_binary(slug) and is_binary(id) do
    with {:ok, by_slug} <- product(%{slug: slug}),
         {:ok, by_id} <- product(%{id: id}) do
      if by_slug.id == by_id.id do
        {:ok, by_slug}
      else
        {:error, invalid(:id, "the slug and the id name different products; give one of them")}
      end
    end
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
