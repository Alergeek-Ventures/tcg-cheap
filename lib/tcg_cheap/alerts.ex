defmodule TcgCheap.Alerts do
  @moduledoc """
  Price alerts: a visitor asks a product's or a card's page to say when it is
  worth buying, and their browser gets a push notification each time it
  becomes so (`TcgCheap.Alerts.WebPush`). No account and no e-mail address: an alert
  knows only the browser's push subscription.
  """

  use Ash.Domain,
    otp_app: :tcg_cheap

  resources do
    resource TcgCheap.Alerts.PriceAlert do
      define :set_price_alert, action: :set

      define :list_browser_alerts, action: :of_browser, args: [:endpoint, :market]
      define :list_price_alerts, action: :of_market, args: [:market]
      define :mark_alert_notified, action: :notified
      define :let_alert_wait_again, action: :wait_again
      define :drop_price_alert, action: :destroy
    end
  end
end
