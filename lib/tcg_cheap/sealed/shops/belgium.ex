defmodule TcgCheap.Sealed.Shops.Belgium do
  @moduledoc """
  Shops in Belgium, priced in their own currency and compared by their delivery
  to the guide's markets (`TcgCheap.Sealed.Shops`).
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.WooCommerce

  @product ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|

  @shops [
    # Based in Hasselt (company address in its terms and on its contact page).
    %Shop{
      key: "collecthors",
      name: "Collecthors",
      host: "www.collecthors.eu",
      source: WooCommerce,
      category: "21965",
      product_path: @product,
      currency: "EUR",
      country: "BE",
      max_pages: 9,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its Pokémon category also lists the shop's own brand of acrylic cases,
    # sleeves and toploaders (filed under "sleeves"; the products themselves
    # are under "strategie", where titles such as "Boosterbox (36 packs)" or
    # "Elite Trainer Miraidon" carry no sealed word), and boxes with a torn
    # seal or a dent.
    # https://www.queenofgames.be/algemene-voorwaarden/ (2026-12-02): in
    # Belgium 5.50 € to a pick-up point, free to one from 100 €.
    %Shop{
      key: "queenofgames",
      name: "Queen of Games",
      host: "www.queenofgames.be",
      source: WooCommerce,
      category: "1926",
      sealed_categories: ["strategie"],
      product_path: @product,
      excluded_title_phrases: [
        "accessory pouch",
        "acrylic",
        "acryl",
        "gescheurde seal",
        "scheurtje",
        "deukje"
      ],
      currency: "EUR",
      country: "BE",
      max_pages: 4,
      shipping_from: Decimal.new("5.50"),
      free_shipping_from: Decimal.new("100"),
      pickup_city: nil
    },
    # https://maximus.be/algemene-voorwaarden/ (2026-12-02): "De
    # verzendingskosten komen op 9 euro binnen België en op 13 euro naar
    # Nederland."; it names no free delivery. Its category of accessories is
    # not read; a box sold with an acrylic case, a loose seal, a dent or
    # damage is not the plain product.
    %Shop{
      key: "maximus",
      name: "Maximus",
      host: "maximus.be",
      source: WooCommerce,
      category: "153",
      sealed_categories: [
        "booster-boxen",
        "elite-trainer-boxen",
        "promoboxen",
        "blisters",
        "decks",
        "tins"
      ],
      product_path: @product,
      # "schade" marks damaged boxes; "Figures Holiday Calendar" is a calendar
      # of figures, not cards; the "japanese" in the URL slug of a Precious
      # Collector Box whose title does not name its edition.
      excluded_title_phrases: [
        "acryl",
        "losse seal",
        "gedeukt",
        "schade",
        "scheur in seal",
        "figures holiday calendar",
        "japanese"
      ],
      # Some damaged boxes say so only in the description, in the shop's own
      # sentence ("LET OP: product kan lichte schade vertonen…", "deze box heeft
      # schade aan de seal"). "schade" alone is the damage-counter dice in every
      # elite trainer box's contents list, so only these marker sentences count.
      excluded_description_phrases: [
        "kan een klein deukje",
        "kan een klein scheurtje",
        "schade aan de seal",
        "schade bevatten",
        "schade vertonen"
      ],
      currency: "EUR",
      country: "BE",
      max_pages: 4,
      shipping_from: Decimal.new("9"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its terms name no delivery price. A "combo" is two boxes in one product.
    %Shop{
      key: "chasecards",
      name: "Chase Cards",
      host: "chasecards.be",
      source: WooCommerce,
      category: "75",
      product_path: ~r|\A/shop/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      excluded_title_phrases: ["combo"],
      currency: "EUR",
      country: "BE",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its Pokémon category (74) lies beside its Lorcana, One Piece and Topps
    # ones, which are not read. Its home page names free delivery from 200 €
    # and no price.
    %Shop{
      key: "hiroshop",
      name: "Hiro Shop",
      host: "www.hiroshop.be",
      source: WooCommerce,
      category: "74",
      product_path: @product,
      currency: "EUR",
      country: "BE",
      max_pages: 4,
      shipping_from: nil,
      free_shipping_from: Decimal.new("200"),
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "BE"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc "Deliveries to Belgium of shops abroad, by shop key: none recorded."
  def deliveries, do: %{}
end
