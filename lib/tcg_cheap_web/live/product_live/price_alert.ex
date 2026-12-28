defmodule TcgCheapWeb.ProductLive.PriceAlert do
  @moduledoc """
  The product page's price alert: a switch that asks the browser for one
  notification when the product has a good price, or when a shop has it again
  (`TcgCheap.Alerts`). The browser holds the subscription, so the `PriceAlert`
  hook (assets/js/hooks/price_alert.js) says what the switch shows; a browser
  without push notifications never shows it.
  """

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Alerts
  alias TcgCheap.Alerts.WebPush
  alias TcgCheap.Sealed.{Market, PriceGuide}
  alias TcgCheapWeb.{Analytics, Format}

  @doc "Assigns the page's alert: what it would wait for and its state in this browser."
  @spec assign_price_alert(Phoenix.LiveView.Socket.t(), map()) :: Phoenix.LiveView.Socket.t()
  def assign_price_alert(socket, page),
    do: assign(socket, waits_for: waits_for(page), alert: :unknown)

  # A good price needs no alert, and an unrated product promises none: nobody
  # knows when enough shops will have it.
  defp waits_for(%{verdict: %{status: :out_of_stock}}), do: :in_stock

  defp waits_for(%{verdict: %{status: status} = verdict, market: market})
       when status in [:normal, :expensive],
       do: if(can_be_good?(verdict, market), do: :good_price)

  defp waits_for(_page), do: nil

  # A price whose delivery costs more than the product is never rated good. With
  # enough shops, one of them at home, that lasts only while a shop abroad is
  # the cheapest.
  defp can_be_good?(verdict, market) do
    not (verdict.delivery_over_item or verdict.cardmarket_delivery_over_item) or
      (length(verdict.shop_prices) >= PriceGuide.min_shops() and
         Enum.any?(verdict.shop_prices, &Market.domestic?(&1.shop, market)))
  end

  @doc "Handles the hook's events (`alert-*`)."
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t()
  def handle_event("alert-restore", params, socket) do
    # A waiting alert keeps its own condition, which the page may no longer offer.
    if alert = stored(params["subscription"], socket),
      do: assign(socket, alert: :on, waits_for: alert.waits_for),
      else: assign(socket, :alert, :off)
  end

  def handle_event("alert-on", %{"subscription" => subscription}, socket) do
    %{"endpoint" => endpoint, "keys" => %{} = keys} = subscription

    %{page: %{product: product}, region: region, locale: locale, waits_for: waits_for} =
      socket.assigns

    case Alerts.set_price_alert(%{
           endpoint: endpoint,
           p256dh: keys["p256dh"],
           auth: keys["auth"],
           market: region.market.code,
           language: locale,
           waits_for: waits_for,
           product_id: product.id
         }) do
      {:ok, _alert} ->
        socket
        |> assign(:alert, :on)
        |> Analytics.track("price_alert_set", %{waits_for: waits_for})

      {:error, _error} ->
        failed(socket, "refused")
    end
  end

  def handle_event("alert-off", params, socket) do
    socket = assign(socket, alert: :off, waits_for: waits_for(socket.assigns.page))

    if alert = stored(params["subscription"], socket) do
      Alerts.drop_price_alert!(alert)
      Analytics.track(socket, "price_alert_removed", %{waits_for: alert.waits_for})
    else
      socket
    end
  end

  def handle_event("alert-blocked", _params, socket) do
    socket
    |> assign(:alert, :blocked)
    |> Analytics.track("price_alert_failed", %{reason: "blocked"})
  end

  def handle_event("alert-failed", _params, socket), do: failed(socket, "browser")

  defp failed(socket, reason) do
    socket
    |> assign(:alert, :failed)
    |> Analytics.track("price_alert_failed", %{reason: reason})
  end

  defp stored(%{"endpoint" => endpoint}, socket) do
    %{page: %{product: product}, region: region} = socket.assigns
    Alerts.get_price_alert!(endpoint, region.market.code, product.id)
  end

  defp stored(nil, _socket), do: nil

  attr :waits_for, :atom, required: true
  attr :state, :atom, required: true, values: [:unknown, :off, :on, :blocked, :failed]

  attr :good_max, :any,
    default: nil,
    doc: "the good price to name, when the page does not already"

  def price_alert(assigns) do
    assigns = assign(assigns, :key, WebPush.public_key())

    ~H"""
    <div :if={@key} id="price-alert" class="price-alert" phx-hook="PriceAlert" data-key={@key}>
      <%= if @state == :on or (@waits_for && @state != :unknown) do %>
        <.fluent_icon name={:alert} class="price-alert-icon" />
        <div class="price-alert-text">
          <p id="price-alert-label" class="price-alert-label">{label(@waits_for)}</p>
          <p id="price-alert-note" class="price-alert-note" role="status">
            {note(@state, @waits_for, @good_max)}
          </p>
        </div>
        <button
          id="price-alert-toggle"
          type="button"
          role="switch"
          aria-checked={to_string(@state == :on)}
          aria-labelledby="price-alert-label"
          aria-describedby="price-alert-note"
          class="price-alert-switch"
        ></button>
      <% end %>
    </div>
    """
  end

  defp label(:good_price), do: gettext("Daj znać, gdy cena będzie dobra")
  defp label(:in_stock), do: gettext("Daj znać, gdy znów będzie w sklepie")

  defp note(:on, _waits_for, _good_max), do: gettext("Włączone w tej przeglądarce")

  defp note(:blocked, _waits_for, _good_max),
    do:
      gettext(
        "Ta przeglądarka blokuje nasze powiadomienia. Możesz je włączyć w jej ustawieniach."
      )

  defp note(:failed, _waits_for, _good_max),
    do: gettext("Nie udało się włączyć powiadomienia. Spróbuj ponownie.")

  defp note(:off, :good_price, good_max) when not is_nil(good_max),
    do: gettext("Dobra cena dziś: do %{price}", price: Format.limit_price(good_max))

  defp note(:off, _waits_for, _good_max),
    do: gettext("Jedno powiadomienie, bez zakładania konta")
end
