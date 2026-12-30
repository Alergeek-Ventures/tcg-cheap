defmodule TcgCheap.Sealed.Shops.Slovakia do
  @moduledoc """
  Shops in Slovakia, compared by their delivery to the guide's markets
  (`TcgCheap.Sealed.Shops`).
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.Xzone

  @shops [
    # Xzone SK s.r.o. (Bratislava) sells to Hungary at xzone.hu in forints.
    # https://www.xzone.hu/info.php (2026-12-29): "Üzlet üzemeltetője (nem bolt)
    # Xzone SK s.r.o. Ulica Svornosti 43 821 06 Bratislava, Szlovákia"; it sends
    # orders from its own warehouse, whose country it does not name. It takes
    # part in the Hungarian market with its delivery there
    # (`TcgCheap.Sealed.Shops.Hungary.deliveries/0`).
    %Shop{
      key: "xzone",
      name: "Xzone",
      host: "www.xzone.hu",
      source: Xzone,
      feed_path: "/pokemontcg",
      currency: "HUF",
      country: "SK",
      home_market: false,
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "SK"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc "Deliveries to Slovakia of shops abroad: none, the guide has no market there."
  def deliveries, do: %{}
end
