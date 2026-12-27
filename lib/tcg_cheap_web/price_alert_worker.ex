defmodule TcgCheapWeb.PriceAlertWorker do
  @moduledoc """
  Daily Oban job that sends the price alerts that came true
  (`TcgCheap.Alerts.PriceAlert`), in the morning after the night's shop
  reads. A product is judged as its page judges it (`TcgCheap.Sealed.Summary`);
  a price so far under the typical one that it is more likely a wrong match
  (`PriceGuide.deal_min_ratio/0`) is no reason to call anybody.

  An alert is deleted right after its notification went out, so a job that
  runs again sends nothing twice. One the push service did not take stays for
  the next day.
  """

  use Oban.Worker,
    queue: :alerts,
    max_attempts: 3,
    unique: [period: :infinity, states: [:available, :scheduled, :executing, :retryable]]

  use Gettext, backend: TcgCheapWeb.Gettext

  require Logger

  alias TcgCheap.Alerts
  alias TcgCheap.Alerts.WebPush
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{PriceGuide, Summary}
  alias TcgCheapWeb.{Format, Locale, OfferComponents, Paths, Region}

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(10)

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    if WebPush.public_key(), do: Enum.each(Region.all(), &send_due/1)
    :ok
  end

  defp send_due(region) do
    alerts = Alerts.list_price_alerts!(region.market.code)
    summaries = summaries(alerts, region.market)

    results =
      for alert <- alerts,
          summary = summaries[alert.product_id],
          due?(alert.waits_for, summary),
          do: deliver(alert, summary, region)

    if results != [],
      do: Logger.info("Price alerts in #{region.code}: #{inspect(Enum.frequencies(results))}")
  end

  defp summaries([], _market), do: %{}

  defp summaries(alerts, market) do
    ids = alerts |> Enum.map(& &1.product_id) |> Enum.uniq()

    [query: [filter: [id: [in: ids]], select: Summary.fields()]]
    |> Sealed.list_products!()
    |> Summary.list(DateTime.utc_now(), market)
    |> Map.new(&{&1.product.id, &1})
  end

  defp due?(:good_price, %{verdict: %{status: :good} = verdict}),
    do:
      verdict.cheapest.price
      |> Decimal.div(verdict.typical)
      |> Decimal.gte?(PriceGuide.deal_min_ratio())

  defp due?(:in_stock, %{preorder?: false, verdict: %{cheapest: %{}}}), do: true
  defp due?(_waits_for, _summary), do: false

  defp deliver(alert, summary, region) do
    result = WebPush.send(alert, message(alert, summary, region))

    if result in [:ok, :gone] do
      Alerts.drop_price_alert!(alert)
      result
    else
      :failed
    end
  end

  # What priv/static/sw.js shows and opens.
  defp message(%{language: language, waits_for: waits_for}, summary, region) do
    Locale.put(region, language)
    %{product: product, verdict: %{cheapest: cheapest}} = summary

    Jason.encode!(%{
      title: product.name,
      body: body(waits_for, cheapest),
      url: Paths.page_path(region, {:product, product.slug}) <> "?utm_source=price_alert",
      tag: "#{region.code}-#{product.slug}"
    })
  end

  defp body(:good_price, cheapest),
    do:
      gettext("Dobra cena: %{price} (%{shop})",
        price: Format.price(cheapest.price),
        shop: OfferComponents.priced_shop_name(cheapest)
      )

  defp body(:in_stock, cheapest),
    do:
      gettext("Znów na stanie: %{price} (%{shop})",
        price: Format.price(cheapest.price),
        shop: OfferComponents.priced_shop_name(cheapest)
      )
end
