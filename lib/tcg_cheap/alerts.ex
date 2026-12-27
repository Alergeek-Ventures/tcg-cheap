defmodule TcgCheap.Alerts do
  @moduledoc """
  Price alerts: a visitor asks a product page to say once when the product is
  worth buying, and their browser gets one push notification
  (`TcgCheap.Alerts.WebPush`). No account and no e-mail address: an alert
  knows only the browser's push subscription.
  """

  use Ash.Domain,
    otp_app: :tcg_cheap

  resources do
    resource TcgCheap.Alerts.PriceAlert do
      define :set_price_alert, action: :set

      define :get_price_alert,
        action: :of_browser,
        args: [:endpoint, :market, :product_id],
        not_found_error?: false

      define :list_price_alerts, action: :of_market, args: [:market]
      define :drop_price_alert, action: :destroy
    end
  end
end
