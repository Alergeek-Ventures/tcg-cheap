defmodule TcgCheapWeb.ProductLive.PriceAlert do
  @moduledoc """
  The product page's price alert: a button that asks the browser for one
  notification when the product has a good price, or when a shop has it again
  (`TcgCheap.Alerts`). The browser holds the subscription, so the `PriceAlert`
  hook (assets/js/hooks/price_alert.js) says what the button shows; a browser
  without push notifications never shows it.
  """

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Alerts
  alias TcgCheap.Alerts.WebPush
  alias TcgCheapWeb.Analytics

  @doc "Assigns the page's alert: what it would wait for and its state in this browser."
  @spec assign_price_alert(Phoenix.LiveView.Socket.t(), map()) :: Phoenix.LiveView.Socket.t()
  def assign_price_alert(socket, page),
    do: assign(socket, waits_for: waits_for(page), alert: :unknown)

  # A good price needs no alert, and an unrated product promises none: nobody
  # knows when enough shops will have it.
  defp waits_for(%{verdict: %{status: :out_of_stock}}), do: :in_stock

  # Nor does one whose delivery costs more than it: it is never rated good.
  defp waits_for(%{
         verdict: %{
           status: status,
           delivery_over_item: false,
           cardmarket_delivery_over_item: false
         }
       })
       when status in [:normal, :expensive],
       do: :good_price

  defp waits_for(_page), do: nil

  @doc "Handles the hook's events (`alert-*`)."
  @spec handle_event(String.t(), map(), Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t()
  def handle_event("alert-restore", params, socket) do
    if stored(params["subscription"], socket),
      do: assign(socket, :alert, :on),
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
    socket = assign(socket, :alert, :off)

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

  def price_alert(assigns) do
    assigns = assign(assigns, :key, WebPush.public_key())

    ~H"""
    <div :if={@key} id="price-alert" class="price-alert" phx-hook="PriceAlert" data-key={@key}>
      <button
        :if={@state == :on or (@waits_for && @state != :unknown)}
        id="price-alert-toggle"
        type="button"
        aria-pressed={to_string(@state == :on)}
        class="price-alert-button"
      >
        <.fluent_icon name={if(@state == :on, do: :checkmark_circle, else: :alert)} class="size-5" />
        <span>{label(@state, @waits_for)}</span>
      </button>
      <p id="price-alert-note" class="guide-note" role="status">{note(@state)}</p>
    </div>
    """
  end

  defp label(:on, _waits_for), do: gettext("Damy znać. Anuluj")
  defp label(_state, :good_price), do: gettext("Daj znać, gdy cena będzie dobra")
  defp label(_state, :in_stock), do: gettext("Daj znać, gdy znów będzie w sklepie")

  defp note(:on),
    do: gettext("Jedno powiadomienie w tej przeglądarce, bez konta i e-maila.")

  defp note(:blocked),
    do:
      gettext(
        "Ta przeglądarka blokuje nasze powiadomienia. Możesz je włączyć w jej ustawieniach."
      )

  defp note(:failed), do: gettext("Nie udało się włączyć powiadomienia. Spróbuj ponownie.")
  defp note(_state), do: nil
end
