defmodule TcgCheap.Sealed.Shops.UnitedKingdom do
  @moduledoc """
  Shops in the United Kingdom, priced in their own currency and compared by their delivery
  to the guide's markets (`TcgCheap.Sealed.Shops`).
  """

  alias TcgCheap.Sealed.Shop

  alias TcgCheap.Sealed.ShopFeed.{
    MagicMadhouse,
    NopCommerce,
    PrestaShop,
    Shopify,
    StackrTcg,
    WooCommerce
  }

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
      singles_categories: ["/pokemon-cards:1"],
      currency: "GBP",
      singles_only: true,
      # https://unicorncards.co.uk/international_shipping (2026-12-26): orders to
      # the EU are "delivered with VAT and Import Duties prepaid under the IOSS
      # scheme", which covers parcels up to 150 EUR.
      eu_duties_prepaid: true,
      country: "GB",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: Decimal.new("20"),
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
    },
    # Read from its WooCommerce Store API (checked 2026-12-11). It is
    # Waterlooville TCG LTD, in Waterlooville
    # (https://waterloovilletcg.co.uk/about-us/). Its
    # Pokémon card categories hold singles, graded cards and Japanese stock
    # beside the sealed ranges, so only its sealed categories are read and a
    # title naming another edition is left out. Left out by title as well: a
    # Pokémon Center edition spelled "Centre" (it reads as the plain edition),
    # a ballot entry (a lottery, not a product), an artwork set (several packs)
    # and a box sold with an acrylic display case (it matched a six-box case).
    # https://waterloovilletcg.co.uk/delivery-information/ (2026-12-11):
    # "Free UK tracked delivery on orders of £100 or more", "Orders from £100
    # to £149.99 qualify for free Royal Mail Tracked 48"; "Below £100, normal
    # delivery charges apply", calculated at checkout, so the cheapest paid
    # rate is unknown. "Local Collection" is offered in Waterlooville.
    %Shop{
      key: "waterloovilletcg",
      name: "Waterlooville TCG",
      host: "waterloovilletcg.co.uk",
      source: WooCommerce,
      category: "20,21,22,18,19,17,23",
      sealed_categories: [
        "blisters-checklane",
        "elite-trainer-boxes",
        "booster-boxes",
        "booster-bundles",
        "sleeved-booster-packs",
        "single-booster-packs",
        "ultra-premium-collection-upc-collection-boxes"
      ],
      excluded_title_phrases: [
        "acrylic case",
        "artwork set",
        "ballot",
        "centre",
        "chinese",
        "japanese",
        "korean"
      ],
      # A damaged box is stated only in the description ("Condition: four small
      # tears on the front").
      excluded_description_phrases: ["small tears"],
      product_path: @product,
      currency: "GBP",
      country: "GB",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: Decimal.new("100"),
      pickup_city: "Waterlooville"
    },
    # Read from the JSON its BigCommerce (Stencil) category pages embed
    # (checked 2026-12-11). It is Magic Madhouse, in Enfield
    # (https://magicmadhouse.co.uk/terms-conditions/). Its sealed ranges also
    # hold Japanese, Chinese and Korean stock, so a product filed under
    # another language is not read and a title naming one is left out.
    # https://magicmadhouse.co.uk/delivery-returns (2026-12-11) names the
    # services it uses but no rate, which is shown at checkout; the banner on
    # every page says "Free UK Delivery Available from £40", so the cheapest
    # paid delivery stays unknown.
    %Shop{
      key: "magicmadhouse",
      name: "Magic Madhouse",
      host: "magicmadhouse.co.uk",
      source: MagicMadhouse,
      listing_paths: [
        "/pokemon/pokemon-sealed-product/advent-calendars",
        "/pokemon/pokemon-sealed-product/blisters",
        "/pokemon/pokemon-sealed-product/booster-box",
        "/pokemon/pokemon-sealed-product/booster-pack",
        "/pokemon/pokemon-sealed-product/collection-box-set",
        "/pokemon/pokemon-sealed-product/decks",
        "/pokemon/pokemon-sealed-product/elite-trainer-boxes",
        "/pokemon/pokemon-sealed-product/prerelease-packs",
        "/pokemon/pokemon-sealed-product/tins"
      ],
      # Left out as well: a misprinted pack (the catalogue prices the ordinary
      # one) and a large tin (the catalogue's tin of that name is the standard
      # one).
      excluded_title_phrases: [
        "chinese",
        "indonesian",
        "japanese",
        "korean",
        "large tin",
        "misprinted"
      ],
      currency: "GBP",
      country: "GB",
      max_pages: 8,
      shipping_from: nil,
      free_shipping_from: Decimal.new("40"),
      pickup_city: nil
    },
    # Read from its WooCommerce Store API (checked 2026-12-11). Its Pokémon
    # product types are top-level categories of their own, so the English
    # sealed ones are requested together by id: English half booster boxes,
    # booster packs, collection boxes, collection tins and Elite Trainer
    # Boxes. Its trade is mostly Japanese, Korean and Chinese, and those boxes
    # sit in categories of their own; a product in one of the read categories
    # whose title names another edition is left out. It links no terms page;
    # https://pokestadiumcards.co.uk/contact/ (2026-12-11) publishes only a VAT
    # number, with no company name or address. It offers no collection.
    # https://pokestadiumcards.co.uk/ (2026-12-11): "all orders are sent royal
    # mail 24 as standard. free shipping on all orders over £50." No paid rate
    # is published, so the cheapest paid delivery stays unknown.
    %Shop{
      key: "pokestadium",
      name: "Pokestadium",
      host: "pokestadiumcards.co.uk",
      source: WooCommerce,
      product_path: ~r|\A/shop/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      category: "79,55,58,59,57",
      sealed_categories: [
        "booster-packs",
        "collection-boxes",
        "collection-tins",
        "elite-trainers-boxes",
        "english-booster-boxes"
      ],
      excluded_title_phrases: ["chinese", "japanese", "korean", "simplified"],
      currency: "GBP",
      country: "GB",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("50"),
      pickup_city: nil
    },
    # Read from its Shopify product list (checked 2026-12-23), which also holds
    # sports cards and other games; the title must name Pokémon. The seller is
    # HJ Clientkicks LTD, a company registered in the United Kingdom, and
    # orders are "packed and dispatched from London"; no collection is offered.
    # https://pluscards.co.uk/policies/shipping-policy (2026-12-23): "Standard
    # UK Delivery Cost : £5 under £75, free over £75", and no international
    # delivery.
    %Shop{
      key: "pluscards",
      name: "PlusCards",
      host: "pluscards.co.uk",
      source: Shopify,
      excluded_title_phrases: ["chinese", "japanese", "korean"],
      currency: "GBP",
      country: "GB",
      max_pages: 2,
      shipping_from: Decimal.new("5"),
      free_shipping_from: Decimal.new("75"),
      pickup_city: nil
    },
    # Read from its PrestaShop category listing (checked 2026-12-12). Its
    # "Single Cards" category holds Pokémon singles only, "English Near Mint"
    # as each product's description says; the graded cards, the accessories
    # and its Lorcana range have categories of their own. It is Pulls &
    # Positivity Ltd, in London.
    # The listing answers the category page's own page-size parameter
    # (`resultsPerPage=300`, checked 2026-12-12: 300 products, 7 pages of its
    # 1 824), which keeps the read well inside the reader's page limit.
    # https://pullsandpositivity.co.uk/content/1-delivery-returns (2026-12-12):
    # it delivers "to addresses in the United Kingdom only", at a flat rate,
    # "Royal Mail Tracked 48 … £3.95" (Tracked 24 £4.95), and states no free
    # delivery.
    %Shop{
      key: "pullsandpositivity",
      name: "Pulls & Positivity",
      host: "pullsandpositivity.co.uk",
      source: PrestaShop,
      singles_categories: ["/11-single-cards?resultsPerPage=300"],
      currency: "GBP",
      singles_only: true,
      country: "GB",
      max_pages: 1,
      shipping_from: Decimal.new("3.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Read from its WooCommerce Store API (checked 2026-12-25). Its Pokémon
    # range is split by kind; the graded cards, singles and accessories have
    # categories of their own, and a title naming another edition is left out.
    # It is WrightyTCG, company no. 16851461, in Newcastle upon Tyne; no
    # collection is offered.
    # https://wrightytcg.com/ (2026-12-25): "UK delivery is £3.49 by Royal Mail
    # Tracked 48 and free over £50."
    %Shop{
      key: "wrightytcg",
      name: "WrightyTCG",
      host: "wrightytcg.com",
      source: WooCommerce,
      category: "1535,1536,1537,1538,1539,1540",
      excluded_title_phrases: ["chinese", "japanese", "korean"],
      product_path: @product,
      currency: "GBP",
      country: "GB",
      max_pages: 3,
      shipping_from: Decimal.new("3.49"),
      free_shipping_from: Decimal.new("50"),
      pickup_city: nil
    },
    # Read from its whole Shopify product list, most of it single cards and
    # accessories, which their product types name; its mystery packs of graded
    # cards are left out too. "Random Art" in a title is the wrapper of an
    # ordinary booster of the set it names. The seller is named by its trade
    # name, PokeToms TCG, with an address in Ashford
    # (https://poketomstcg.co.uk/policies/contact-information, 2026-12-30).
    # https://poketomstcg.co.uk/policies/shipping-policy (2026-12-30): "UK
    # standard shipping costs £2.49 and uses Royal Mail Tracked 48. Standard
    # shipping is free on orders of £50 or more."
    %Shop{
      key: "poketomstcg",
      name: "PokeToms TCG",
      host: "poketomstcg.co.uk",
      source: Shopify,
      excluded_markers: [
        "Pokemon Singles",
        "Card Sleeves",
        "Deck Box",
        "Playmat",
        "Mystery Graded Slab Pack"
      ],
      # "Kyogre MEP 117 Sealed ETB Promo" is a single card.
      excluded_title_phrases: ["etb promo"],
      currency: "GBP",
      country: "GB",
      # 12 pages in December 2026.
      max_pages: 20,
      shipping_from: Decimal.new("2.49"),
      free_shipping_from: Decimal.new("50"),
      pickup_city: nil
    },
    # An online shop in Derby; its one page lists what it has in stock.
    # https://stackrtcg.com/delivery (2026-12-31): "Royal Mail 2nd Class Large
    # Letter (untracked) £1.55–£2.70 by weight: up to 100g £1.55", which a few
    # packs fit in; tracked from £2.90 up to 1 kg, a parcel from £3.75; "Free
    # tracked delivery on orders over £100 to Great Britain". It does not
    # deliver to Northern Ireland or abroad.
    %Shop{
      key: "stackrtcg",
      name: "StackR TCG",
      host: "stackrtcg.com",
      source: StackrTcg,
      feed_path: "/shop",
      currency: "GBP",
      country: "GB",
      max_pages: 1,
      shipping_from: Decimal.new("1.55"),
      free_shipping_from: Decimal.new("100"),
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
