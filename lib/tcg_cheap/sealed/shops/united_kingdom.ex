defmodule TcgCheap.Sealed.Shops.UnitedKingdom do
  @moduledoc """
  Shops in the United Kingdom, priced in their own currency and compared by their delivery
  to the guide's markets (`TcgCheap.Sealed.Shops`).
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.{NopCommerce, WooCommerce}

  @root_product ~r|\A/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @product ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|

  @shops [
    # It is Unicorn Cards and Games Ltd, in Saltaire
    # (https://unicorncards.co.uk/uk-shipping, 2026-12-11): "Enjoy FREE Royal
    # Mail 48h Tracked delivery on single card orders over £20 and on sealed
    # product orders over £30!" Nothing else publishes a rate, so the
    # cheapest paid delivery stays unknown; the shop reads single cards only.
    %Shop{
      key: "unicorncards",
      name: "Unicorn Cards",
      host: "unicorncards.co.uk",
      source: NopCommerce,
      singles_categories: ["1:1"],
      currency: "GBP",
      singles_only: true,
      country: "GB",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Read from its WooCommerce Store API (checked 2026-12-11). Its Pokémon
    # category also lists Japanese and Korean boxes, binders, portfolios and
    # playmats, so only its sealed categories are read and a title naming
    # another edition is left out. It is a UK online shop in Crewe with no
    # collection.
    # https://trainershaven.co.uk/shipping-policy/ (2026-12-11): "Free UK
    # shipping on orders over £120", "Flat-rate UK shipping of £2.40 on all
    # other orders".
    %Shop{
      key: "trainershaven",
      name: "Trainer's Haven",
      host: "trainershaven.co.uk",
      source: WooCommerce,
      category: "72",
      sealed_categories: [
        "booster-boxes",
        "collection-boxes",
        "trainer-boxes",
        "booster-bundles",
        "battle-decks",
        "booster-packs",
        "tins-pokemon",
        "special-sets",
        "blister-sets",
        "mini-tins",
        "poster-collection",
        "sticker-collection"
      ],
      excluded_title_phrases: ["japanese", "korean"],
      product_path: @root_product,
      currency: "GBP",
      country: "GB",
      max_pages: 3,
      shipping_from: Decimal.new("2.40"),
      free_shipping_from: Decimal.new("120"),
      pickup_city: nil
    },
    # Read from its WooCommerce Store API (checked 2026-12-11). Its collection
    # box category mixes English, Japanese and Chinese stock, and its other
    # categories other games, so only its two English Pokémon categories are
    # read and a title naming another edition is left out. The seller is in
    # Stewarton; it is an online shop with no collection. Its Store
    # API keeps sold-out lines out of the catalogue: a request for its
    # out-of-stock products returns none (checked 2026-12-11), so every line it
    # lists is buyable. A Pokémon Center edition it spells "Centre" reads as
    # the plain edition, so those lines are left out by title, as is a CDU (a
    # display of bundles).
    # https://visiontcg.co.uk/delivery-information/ (2026-12-11): "Tracked 48
    # – £10.00", "Tracked 24 – £15.00"; no free delivery threshold is stated.
    %Shop{
      key: "visiontcg",
      name: "Vision TCG",
      host: "visiontcg.co.uk",
      source: WooCommerce,
      category: "20,23",
      excluded_title_phrases: ["cdu", "centre", "chinese", "japanese", "korean"],
      product_path: @product,
      currency: "GBP",
      country: "GB",
      max_pages: 3,
      shipping_from: Decimal.new("10"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Read from its WooCommerce Store API (checked 2026-12-11). It is Invicta
    # TCG Ltd, in Congleton (https://invictatcg.co.uk/terms-and-conditions/).
    # Its English
    # Pokémon category and the cross-game collection box category some English
    # boxes are filed under are read; the title must name Pokémon, so other
    # games' boxes stay out, and one naming another edition is left out. A line
    # priced 0 (not for sale) is left out for having no price, and one spelling
    # a Pokémon Center edition "Centre" as the plain edition.
    # https://invictatcg.co.uk/delivery-policy/ (2026-12-11): it delivers
    # "primarily within Great Britain" and shows the charge at checkout; its
    # product pages state "UK delivery: DPD Next Day, £2.99". No free threshold
    # and no collection.
    %Shop{
      key: "invictatcg",
      name: "Invicta TCG",
      host: "invictatcg.co.uk",
      source: WooCommerce,
      category: "257,237",
      mixed_listing: true,
      excluded_title_phrases: ["centre", "chinese", "japanese", "korean"],
      product_path: @product,
      currency: "GBP",
      country: "GB",
      max_pages: 4,
      shipping_from: Decimal.new("2.99"),
      free_shipping_from: nil,
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "GB"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc "Deliveries to the United Kingdom of shops abroad, by shop key: none recorded."
  def deliveries, do: %{}
end
