defmodule TcgCheapWeb.PriceAlertWorker do
  @moduledoc """
  Daily Oban job that sends the price alerts that came true
  (`TcgCheap.Alerts.PriceAlert`), in the morning after the night's shop
  reads. A product is judged as its page judges it (`TcgCheap.Sealed.Summary`),
  and so is a card (`TcgCheap.Cards.Guide.page/4`); a price so far under the
  usual one that it is more likely a wrong match
  (`PriceGuide.deal_min_ratio/0`) is no reason to call anybody.

  An alert stops waiting right after its notification went out, so a job that
  runs again sends nothing twice. It waits again once the price is no longer
  good or the shops have sold out, and speaks at most once a week. One the push
  service did not take stays for the next day.
  """

  use Oban.Worker,
    queue: :alerts,
    max_attempts: 3,
    unique: [period: :infinity, states: [:available, :scheduled, :executing, :retryable]]

  use Gettext, backend: TcgCheapWeb.Gettext

  require Logger

  alias TcgCheap.Alerts
  alias TcgCheap.Alerts.WebPush
  alias TcgCheap.Cards
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{PriceGuide, Summary}
  alias TcgCheapWeb.{Format, ListingComponents, Locale, OfferComponents, Paths, Region}

  # Days, not hours: the daily job does not start at the same second.
  @rest_days 7

  # The switch promised one notification to those who turned it on before.
  @lasting_since ~U[2026-12-30 13:00:00Z]

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(10)

  @impl Oban.Worker
  def perform(%Oban.Job{}) do
    if WebPush.public_key(), do: Enum.each(Region.all(), &send_due/1)
    :ok
  end

  defp send_due(region) do
    alerts = Alerts.list_price_alerts!(region.market.code)
    items = Map.merge(products(alerts, region.market), cards(alerts, region.market))

    results =
      for alert <- alerts,
          item = items[alert.product_id || alert.card_id],
          do: judge(alert, due?(alert.waits_for, item), item, region)

    if results != [],
      do: Logger.info("Price alerts in #{region.code}: #{inspect(Enum.frequencies(results))}")
  end

  # Each item by its id, as its own page reads it.
  defp products(alerts, market) do
    case ids(alerts, :product_id) do
      [] ->
        %{}

      ids ->
        [query: [filter: [id: [in: ids]], select: Summary.fields()]]
        |> Sealed.list_products!()
        |> Summary.list(DateTime.utc_now(), market)
        |> Map.new(&{&1.product.id, {:product, &1}})
    end
  end

  defp cards(alerts, market) do
    case ids(alerts, :card_id) do
      [] ->
        %{}

      ids ->
        for card <-
              Cards.list_cards!(
                query: [filter: [id: [in: ids]]],
                load: [:tcgdex_set, :cardmarket_price]
              ),
            %{expansion_name: name, public_path: path} = Cards.Guide.with_public_identity(card),
            is_binary(path),
            into: %{},
            do: {card.id, {:card, Cards.Guide.page(card, name, path, market)}}
    end
  end

  defp ids(alerts, key),
    do: alerts |> Enum.map(&Map.fetch!(&1, key)) |> Enum.reject(&is_nil/1) |> Enum.uniq()

  # The state it waits for is over, so the next one is news again.
  defp judge(%{waiting: false} = alert, false, _item, _region) do
    Alerts.let_alert_wait_again!(alert)
    :waits_again
  end

  defp judge(%{waiting: true} = alert, true, item, region) do
    if rested?(alert), do: deliver(alert, item, region), else: :too_soon
  end

  defp judge(_alert, _due?, _item, _region), do: :nothing_new

  defp rested?(%{notified_at: nil}), do: true

  defp rested?(%{notified_at: notified_at}),
    do: Date.diff(Date.utc_today(), DateTime.to_date(notified_at)) >= @rest_days

  defp due?(:good_price, {:product, %{verdict: %{status: :good} = verdict}}),
    do: likely?(verdict.cheapest.price, verdict.typical)

  defp due?(:in_stock, {:product, %{preorder?: false, verdict: %{cheapest: %{}}}}), do: true

  defp due?(waits_for, {:card, page}) do
    case {waits_for, Cards.Guide.primary(page)} do
      {:good_price, %{verdict: :cheaper} = answer} ->
        # A good price is under the trend itself, which delivery can double.
        likely?(answer.cheapest.price, answer.trend)

      {:in_stock, %{cheapest: %{}}} ->
        true

      _other ->
        false
    end
  end

  defp due?(_waits_for, _item), do: false

  defp likely?(price, usual),
    do: price |> Decimal.div(usual) |> Decimal.gte?(PriceGuide.deal_min_ratio())

  defp deliver(alert, item, region) do
    result = WebPush.send(alert, message(alert, item, region))

    cond do
      result == :gone -> Alerts.drop_price_alert!(alert)
      result == :ok and once?(alert) -> Alerts.drop_price_alert!(alert)
      result == :ok -> Alerts.mark_alert_notified!(alert)
      true -> :kept
    end

    if result in [:ok, :gone], do: result, else: :failed
  end

  defp once?(%{product_id: nil}), do: false
  defp once?(alert), do: DateTime.before?(alert.created_at, @lasting_since)

  # What priv/static/sw.js shows and opens.
  defp message(%{language: language, waits_for: waits_for}, item, region) do
    Locale.put(region, language)

    item
    |> content(region)
    |> Map.update!(:url, &(&1 <> "?utm_source=price_alert"))
    |> Map.update!(:body, &body(waits_for, &1))
    |> Jason.encode!()
  end

  defp content({:product, %{product: product, verdict: %{cheapest: cheapest}}}, region) do
    %{
      title: product.name,
      body: {cheapest.price, OfferComponents.priced_shop_name(cheapest)},
      url: Paths.page_path(region, {:product, product.slug}),
      tag: "#{region.code}-#{product.slug}"
    }
  end

  defp content({:card, %{card: card} = page}, region) do
    %{cheapest: cheapest} = Cards.Guide.primary(page)
    print = ListingComponents.print_note(cheapest, card.name)

    %{
      title:
        "#{card.name} #{Cards.Guide.printed_number(card)}" <>
          if(print, do: " (#{print})", else: ""),
      body: {cheapest.price, OfferComponents.card_shop_name(cheapest)},
      url: Paths.localize(page.path),
      tag: "#{region.code}-card-#{card.id}"
    }
  end

  defp body(:good_price, {price, shop}),
    do: gettext("Dobra cena: %{price} (%{shop})", price: Format.price(price), shop: shop)

  defp body(:in_stock, {price, shop}),
    do: gettext("Znów na stanie: %{price} (%{shop})", price: Format.price(price), shop: shop)
end
