defmodule TcgCheap.Sealed.Shops.Netherlands do
  @moduledoc """
  Shops in the Netherlands, the guide's region `/nl/` in euro, and the
  deliveries to the Netherlands of shops abroad (`TcgCheap.Sealed.Shops`).

  The Shopify shops are read whole, as their collections answer only
  signed requests with 429 (`TcgCheap.Sealed.ShopFeed.Shopify`); a product
  counts when its title says Pokémon. The WooCommerce shops are read through
  their Store API categories, checked on 2026-11-15 (`wp-json` is allowed in
  their robots.txt), except DavidPTCG, whose robots.txt disallows it and whose
  category pages are read instead, and PackBase,
  whose robots.txt names its published product feed and asks automated
  clients to use it instead. Delivery within the Netherlands is each shop's
  cheapest standard parcel and its free-delivery threshold as the shop states
  them in November 2026; nil where it states none. Single cards are read
  from RareCards, whose loose-card collection is a listing of its own, and
  from Retro Gaming Shop, whose loose-card category is one; from PokeMagic
  through its per-series categories, its language attribute keeping Japanese
  cards out; and from TCG King by product type, the "Single Card" one.
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.{DavidPtcg, PrestaShop, Shopify, WooCommerce, WooCommerceExport}

  @product ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @root_product ~r|\A/[a-z0-9]+(?:-[a-z0-9]+)*/\z|

  @shops [
    # Sells Japanese-language products only, whose titles never say so; its
    # category of booster boxes also holds Pokémon Center boxes and decks. Its
    # singles are not read.
    %Shop{
      key: "tcgjapan",
      name: "TCGjapan",
      host: "tcgjapan.nl",
      source: PrestaShop,
      listing_paths: ["/nl/20-booster-boxen"],
      edition: :ja,
      currency: "EUR",
      country: "NL",
      # 5 pages in November 2026.
      max_pages: 8,
      # https://tcgjapan.nl/nl/content/1-levering-verzending (2026-11-24):
      # "Booster Boxen kunnen alleen verzonden worden via PostNL pakket Track &
      # Trace": €5.99, not the €1.95 and €4 letterbox options, which are for
      # packs and single cards; it states no free-delivery threshold.
      shipping_from: Decimal.new("5.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokefamily",
      name: "PokeFamily",
      host: "pokefamily.nl",
      source: Shopify,
      # Its Rip & Ship products are packs opened live for the buyer.
      excluded_markers: ["Pokémon R&S"],
      currency: "EUR",
      country: "NL",
      # 4 pages in November 2026.
      max_pages: 6,
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pkmwinkel",
      name: "PKMWinkel",
      host: "www.pkmwinkel.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("4.95"),
      free_shipping_from: Decimal.new("75"),
      pickup_city: nil
    },
    %Shop{
      key: "bescards",
      name: "Bescards",
      host: "www.bescards.com",
      source: Shopify,
      excluded_markers: ["product:single"],
      # A copy with a damaged seal is titled so ("… Elite Trainer Box (Damaged
      # Seal)") and filed under the shop's "damaged" category.
      excluded_title_phrases: ["damaged"],
      backorders: true,
      currency: "EUR",
      country: "NL",
      # 14 pages in November 2026.
      max_pages: 18,
      shipping_from: Decimal.new("4.99"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "beamcardshop",
      name: "Beam Card Shop",
      host: "beamcardshop.com",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      # 3 pages in November 2026.
      max_pages: 5,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcgreus",
      name: "TcgReus",
      # The shop answers on www only: the bare domain redirects there.
      host: "www.tcgreus.nl",
      source: Shopify,
      # A damaged copy is stated only in the description ("LET OP: er zit een
      # scheurtje in de seal", "LET OP: het product heeft een scheurtje in de
      # seal"), the one its title sometimes names.
      excluded_description_phrases: ["scheurtje in de seal"],
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.25"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "embertcg",
      name: "Ember TCG",
      host: "embertcg.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("275"),
      pickup_city: nil
    },
    %Shop{
      key: "brothersincards",
      name: "Brothers in Cards",
      host: "brothersincards.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "thetcgplug",
      name: "The TCG Plug",
      host: "www.thetcgplug.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.19"),
      free_shipping_from: Decimal.new("299"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgworld",
      name: "TCG World",
      host: "tcgworld.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.99"),
      free_shipping_from: Decimal.new("200"),
      pickup_city: nil
    },
    %Shop{
      key: "debroergrot",
      name: "De Broergrot",
      host: "debroergrot.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    # A B-stock copy says so in its title and description ("… | Beschadigd",
    # "… | Scheurtje in de seal", "karton buitenkant licht beschadigd") and
    # sells the rest of the box intact.
    %Shop{
      key: "nosticcards",
      name: "Nostic Cards",
      host: "www.nostic-cards.nl",
      source: Shopify,
      excluded_title_phrases: ["beschadigd", "beschadigde", "beschadiging", "scheurtje"],
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "collectorsgarden",
      name: "Collectors Garden",
      host: "collectorsgarden.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      # Its product pages (2026-12-29): "NL: Verzendkosten vanaf € 5,95. Gratis
      # verzending bij besteding van € 149,-".
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: Decimal.new("149"),
      pickup_city: nil
    },
    %Shop{
      key: "vividnerd",
      name: "VividNerd",
      host: "vividnerd.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      # A whole list of other games too: more than 10 pages in November 2026.
      max_pages: 20,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "kingcards",
      name: "King Cards",
      host: "www.kingcards.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "collectibleshop",
      name: "Collectible Shop",
      host: "collectibleshop.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "cardbinder",
      name: "Card-Binder.com",
      host: "card-binder.com",
      source: Shopify,
      # Every product is listed twice: sealed, and a twin marked "[Live]",
      # "(Live-stream)" or "(Lives-stream)" in the title (and "-live" or
      # "-live-stream" in the handle) that the shop opens on a live stream
      # instead of shipping sealed. Only the title and handle are searched:
      # ordinary sealed descriptions also say "live".
      excluded_title_phrases: ["live", "live stream", "lives stream"],
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "pokeyume",
      name: "PokéYume",
      host: "www.pokeyume.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "gamerzparadize",
      name: "GamerzParadize",
      host: "gamerzparadize.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.99"),
      free_shipping_from: Decimal.new("80"),
      pickup_city: nil
    },
    %Shop{
      key: "mistcards",
      name: "MIST Cards",
      host: "mistcards.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgmaniacs",
      name: "TCG Maniacs",
      host: "tcgmaniacs.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("175"),
      pickup_city: nil
    },
    %Shop{
      key: "elveecollectibles",
      name: "Elvee Collectibles",
      host: "elveecollectibles.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "collgamers",
      name: "CollGamers",
      host: "collgamers.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.49"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "deckkingdom",
      name: "Deck Kingdom",
      host: "deckkingdom.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("4.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcgtogether",
      name: "TCG Together",
      host: "tcgtogether.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("275"),
      pickup_city: nil
    },
    %Shop{
      key: "miraicards",
      name: "Mirai Cards",
      host: "www.miraicards.com",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.45"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "evocollects",
      name: "Evocollects",
      host: "evocollects.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "pokeca",
      name: "Pokeca",
      host: "pokeca.nl",
      source: Shopify,
      # Its titles often leave out that a copy is Japanese.
      category_languages: %{"japans" => "JP"},
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("175"),
      pickup_city: nil
    },
    %Shop{
      key: "bkcards",
      name: "BK Cards",
      host: "bkcards.nl",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "oppacards",
      name: "Oppa Cards",
      host: "oppacards.com",
      source: Shopify,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgcompany",
      name: "TCG Company",
      host: "tcgcompany.nl",
      source: WooCommerce,
      category: "72,71,70,38,36,37,40,35",
      sealed_categories: [
        "1-pack-blister-pokemon",
        "2-pack-blister-pokemon",
        "3-pack-blister-pokemon",
        "pokemon-blisters",
        "pokemon-booster-box",
        "pokemon-booster-packs",
        "pokemon-collection-box",
        "pokemon-elite-trainer-box"
      ],
      # A damaged or unsealed copy is stated only in the description ("LET OP:
      # heeft een klein scheurtje in de seal", "er zit geen folie ofwel seal om
      # de booster box"). Its warning that a product's copies may be damaged and
      # cannot be returned ("LET OP: item kan beschadiging hebben … retour op
      # dit product is niet mogelijk", "niet case fresh en kunnen ze beschadigd
      # zijn", "ze zijn ligt beschadigd") counts too: such a copy is not sold as
      # the mint product.
      excluded_description_phrases: [
        "geen folie",
        "kan beschadiging hebben",
        "kunnen ze beschadigd zijn",
        "ligt beschadigd",
        "scheurtje"
      ],
      product_path: @root_product,
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: Decimal.new("175"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgtriarch",
      name: "TCGTriarch",
      host: "www.tcgtriarch.com",
      source: WooCommerce,
      category: "35",
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 6,
      shipping_from: Decimal.new("6.96"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "monkeltcg",
      name: "MonkelTCG",
      host: "monkeltcg.nl",
      source: WooCommerce,
      category: "107,53,54,66,56,55,57",
      sealed_categories: [
        "pokemon_blisters",
        "pokemon_boosterboxen",
        "pokemon_boosterpacks",
        "pokemon_elite-trainer-box",
        "pokemon_tins",
        "pokemon_v-boxen",
        "pokemon_thema-decks"
      ],
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 9,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "gamecardscentral",
      name: "GameCardsCentral",
      host: "gamecardscentral.nl",
      source: WooCommerce,
      category: "76",
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 2,
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "braadscardshop",
      name: "Braad's Card Shop",
      host: "braadscardshop.nl",
      source: WooCommerce,
      category: "82",
      # Its bundle plugin: such a product has a disabled button and is bought
      # only inside a bundle, yet the Store API calls it in stock.
      bundle_only_text: "Alleen in bundels verkrijgbaar",
      # "De boosterbox is licht ingedeukt".
      excluded_description_phrases: ["ingedeukt"],
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 3,
      shipping_from: Decimal.new("5.00"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "zaptoys",
      name: "Zaptoys",
      host: "zaptoys.nl",
      source: WooCommerce,
      category: "1881",
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 3,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "rarecards",
      name: "RareCards",
      host: "rarecards.nl",
      source: Shopify,
      singles_categories: ["losse-pokemon-kaarten"],
      currency: "EUR",
      singles_only: true,
      country: "NL",
      # Its whole list, read for the prices of other countries, has 28 pages in
      # December 2026.
      max_pages: 40,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: Decimal.new("200"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgking",
      name: "TCG King",
      host: "tcgking.nl",
      source: Shopify,
      # Its list also holds other games' cards and sealed products: a single
      # here is a Pokémon product of the "Single Card" type.
      singles_markers: ["Single Card"],
      currency: "EUR",
      singles_only: true,
      country: "NL",
      # 16 pages in November 2026.
      max_pages: 20,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokemagic",
      name: "PokeMagic.nl",
      host: "pokemagic.nl",
      source: WooCommerce,
      # The Scarlet & Violet, Mega Evolution and Sword & Shield series (about
      # 47 pages in November 2026). Pages take about 2.8 s, so the whole
      # singles category (85 pages) and even Sun & Moon on top (61 pages,
      # 173 s before matching) leave too little of the 5-minute job. English
      # cards only: the shop also sells Japanese ones, its language attribute
      # tells them apart.
      singles_categories: ["8871", "8872", "8873"],
      singles_attribute: {"pa_taal", 219},
      product_path: @product,
      currency: "EUR",
      singles_only: true,
      country: "NL",
      max_pages: 1,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # The four shops below were added on 2026-11-24 and are read through their
    # Store API categories, except DavidPTCG, whose robots.txt disallows it
    # since 2026-12-31: its category pages are read. DavidPTCG, PackEmAll and
    # TCG Experts state a free-delivery threshold and no price under it (it
    # appears in the cart), so that price stays nil. Boxes sold with an acrylic case are not the plain product:
    # DavidPTCG and DiddoDeals drop them by their "acryl" title word.
    # https://davidptcg.nl/verzending/: free from 250 € in the Netherlands.
    %Shop{
      key: "davidptcg",
      name: "DavidPTCG",
      host: "davidptcg.nl",
      source: DavidPtcg,
      # 24 pages of 16 products in December 2026, 16 of them the boxes.
      listing_paths: [
        "/product-category/boxen/",
        "/product-category/booster-packs/",
        "/product-category/blisters/",
        "/product-category/tins/"
      ],
      product_path: @product,
      # Damaged items, marked in the title or only in the URL slug.
      excluded_title_phrases: [
        "acryl",
        "kleine scheur",
        "kleine damage",
        "small damage",
        "scheur in seal",
        "kapotte seal",
        "damaged"
      ],
      currency: "EUR",
      country: "NL",
      max_pages: 30,
      shipping_from: nil,
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    # https://packemall.nl/algemene-voorwaarden/: free from 250 €.
    %Shop{
      key: "packemall",
      name: "PackEmAll",
      host: "packemall.nl",
      source: WooCommerce,
      # Its sealed categories, Chinese sets included.
      category: "304,381",
      # A flag or other emoji opening a slug is percent-encoded.
      product_path: ~r"\A/product/(?:[a-z0-9]|%[0-9a-f]{2})+(?:-(?:[a-z0-9]|%[0-9a-f]{2})+)*/\z"i,
      currency: "EUR",
      country: "NL",
      max_pages: 4,
      shipping_from: nil,
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    # Its product pages (https://diddodeals.nl/product/pokemon-surging-sparks-booster-box/,
    # 2026-11-24): "Verzending € 7,20 in Nederland", free from 500 €.
    %Shop{
      key: "diddodeals",
      name: "DiddoDeals",
      host: "diddodeals.nl",
      source: WooCommerce,
      category: "22,99,23,26,49,21,24,95,89",
      product_path: @product,
      excluded_title_phrases: ["acryl"],
      currency: "EUR",
      country: "NL",
      max_pages: 3,
      shipping_from: Decimal.new("7.20"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    # https://tcgexperts.nl/algemene-voorwaarden/: free from 175 € to the
    # Netherlands and Belgium. Its bundles of loose cards are not read.
    %Shop{
      key: "tcgexperts",
      name: "TCG Experts",
      host: "www.tcgexperts.nl",
      source: WooCommerce,
      category: "4192,4189,4202,4195,4196,4212,4211",
      product_path: @product,
      # A torn seal is stated in the URL slug of an acrylic-cased box.
      excluded_title_phrases: ["tear in seal"],
      # Boxes it sells in a damaged copy say so in the description ("LET OP: de
      # originele seal heeft een scheur…", "LET OP: de conditie…").
      excluded_description_phrases: [
        "let op de conditie",
        "let op de originele plastic seal heeft",
        "let op de originele seal heeft"
      ],
      currency: "EUR",
      country: "NL",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("175"),
      pickup_city: nil
    },
    # https://kaartkamer.nl/ (2026-12-02): "We verzenden uitsluitend binnen
    # Nederland. Standaard verzending kost €6,95 per verzending." Its "RIP
    # ONLY" boxes are opened on its live stream and not sent sealed. It sells
    # only Pokémon, and many of its titles name just the set.
    %Shop{
      key: "kaartkamer",
      name: "KaartKamer",
      host: "www.kaartkamer.nl",
      source: Shopify,
      mixed_listing: false,
      excluded_title_phrases: [
        "rip only",
        "accessoires",
        "display case",
        "ultra pro",
        "strijkkralen",
        "promo card set"
      ],
      currency: "EUR",
      country: "NL",
      max_pages: 3,
      shipping_from: Decimal.new("6.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # The three shops below are read through their Store API categories
    # (2026-12-02).
    # Second-hand products carry "2ehands" in their title; its delivery page
    # is not linked from the shop, so the price stays nil.
    %Shop{
      key: "ptcstore",
      name: "PTC Store",
      host: "ptc-store.com",
      source: WooCommerce,
      category: "1381,1385,1375,1382,1383,1376,1370",
      sealed_categories: [
        "blisters",
        "booster-bundles",
        "boosterbox",
        "collection-box",
        "display",
        "elite-trainer-box",
        "tins"
      ],
      product_path: @product,
      excluded_title_phrases: ["2ehands"],
      currency: "EUR",
      country: "NL",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its product links hold the set and the category before the slug
    # (`/shop/mega-evolution-sets/delta-reign/<slug>/`). Its delivery cost
    # (https://tcguniverse.nl/verzenden/) is shown only at checkout, by weight
    # and address.
    %Shop{
      key: "tcguniverse",
      name: "TCG Universe",
      host: "tcguniverse.nl",
      source: WooCommerce,
      category: "23,22,24,31,21,25",
      product_path: ~r|\A/shop(?:/[a-z0-9_]+(?:-[a-z0-9_]+)*){1,3}/\z|,
      currency: "EUR",
      country: "NL",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://pokebro.nl/algemene-voorwaarden/: "Levering vindt plaats binnen
    # Nederland en België, en eventueel andere EU-landen op aanvraag"; it
    # states no price.
    %Shop{
      key: "pokebro",
      name: "Pokébro",
      host: "pokebro.nl",
      source: WooCommerce,
      category: "94,49,47,46,32,26,33,27",
      sealed_categories: [
        "blister-packs",
        "booster-box-eng",
        "booster-boxes",
        "boosterpack-eng",
        "boosterpacks",
        "collectionbox",
        "etb",
        "tins"
      ],
      product_path: @product,
      currency: "EUR",
      country: "NL",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Zy Cards, https://zycards.nl/verzending/ (2026-12-03): "Verzendkosten
    # Nederland en België: € 4,95 (gratis verzending vanaf € 100,-)". Its
    # categories hold boxes, blisters and packs of other games and
    # accessories too, damaged boxes ("beschadigd", "scheurtje"), half boxes
    # and deals of five or ten boxes.
    %Shop{
      key: "zycards",
      name: "Zy Cards",
      host: "zycards.nl",
      source: WooCommerce,
      category: "40,36,457,259,103,372,368,104",
      product_path: @product,
      excluded_title_phrases: [
        "one piece",
        "ultra pro",
        "acryl",
        "acrylic",
        "beschadigd",
        "scheurtje",
        "zie afbeelding",
        "half booster",
        "x5 deal",
        "x10"
      ],
      # A damaged copy is also stated in the description, whose title names the
      # damage only sometimes ("LET OP: dit product heeft een deukje in de
      # bundle", "… een scheur in de seal"). "LET OP" alone opens other notes
      # too (a Chinese edition), so only its damage sentence counts.
      excluded_description_phrases: ["let op dit product heeft"],
      currency: "EUR",
      country: "NL",
      max_pages: 4,
      shipping_from: Decimal.new("4.95"),
      free_shipping_from: Decimal.new("100"),
      pickup_city: nil
    },
    # Its Pokémon categories also list thousands of singles (a title rule keeps
    # sealed products only) and accessories. Its delivery page names no price.
    %Shop{
      key: "globalcardshop",
      name: "Global Card Shop",
      host: "globalcardshop.com",
      source: WooCommerce,
      category: "56,61",
      product_path: @product,
      excluded_title_phrases: ["ninja turtles", "binder", "portfolio"],
      # A damaged box is stated only in the description ("LET OP: box heeft een
      # klein scheurtje", "LET OP: kleine ronde scheurtje in de seal").
      excluded_description_phrases: ["box heeft een klein scheurtje", "scheurtje in de seal"],
      currency: "EUR",
      country: "NL",
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://www.megawereld.nl/verzending-en-levering/ (2026-12-03):
    # "Verzendkosten Nederland 4,99 België 7,99 Europa en wereldwijd
    # Berekend"; "Gratis verzending vanaf €250".
    %Shop{
      key: "megawereld",
      name: "MegaWereld",
      host: "www.megawereld.nl",
      source: WooCommerce,
      category: "233,248,251,245,88,229",
      product_path: @product,
      excluded_title_phrases: ["half booster"],
      currency: "EUR",
      country: "NL",
      max_pages: 5,
      shipping_from: Decimal.new("4.99"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    # Its terms and pages name no delivery price. A damaged box says so in its
    # title ("Licht Beschadigde Doos", "kleine beschadiging", "Schade"). Its
    # robots.txt names its product feeds and asks automated clients to use them
    # instead of querying the WooCommerce REST API.
    %Shop{
      key: "packbase",
      name: "PackBase",
      host: "packbase.nl",
      source: WooCommerceExport,
      feed_path: "/products.json",
      sealed_paths: ["/shop/pokemonkaarten/"],
      product_path: ~r|\A/shop(?:/[a-z0-9]+(?:-[a-z0-9]+)*){2,5}/\z|,
      excluded_title_phrases: ["beschadigde", "beschadigd", "beschadiging", "schade"],
      currency: "EUR",
      country: "NL",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://welpietoys.nl/informatie/veelgestelde-vragen/ (2026-12-03):
    # "Wat zijn de verzendkosten? Parkstad en omgeving € 2,95 Nederland € 5,95
    # Belgie & Duitsland € 9,50". Its Pokémon category also lists events and
    # tickets, accessories and a smartwatch.
    %Shop{
      key: "welpietoys",
      name: "Welpie Toys",
      host: "welpietoys.nl",
      source: WooCommerce,
      category: "632",
      product_path: ~r|\A/p/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      excluded_title_phrases: [
        "event",
        "ticket",
        "smartwatch",
        "acrylic",
        "flip",
        "alcove",
        "pocketmap"
      ],
      currency: "EUR",
      country: "NL",
      max_pages: 2,
      shipping_from: Decimal.new("5.95"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its single cards through the WooCommerce Store API, allowed in its
    # robots.txt (checked 2026-12-12). The shop sells no sealed Pokémon: its
    # "Pokémon Cards" category holds its loose cards alone, one category per
    # set ("Scarlet & Violet 151 - Losse Kaarten"). The Store API publishes no
    # product attributes (none of 100 products had any, checked 2026-12-12),
    # so there is no language attribute to filter on; the language is stated
    # in each product's description ("Taal: Engels" in every one sampled).
    # https://www.retro-gamingshop.nl/levertijd-verzendkosten/ (2026-12-12):
    # "Voor bestellingen onder €75,- rekenen we een vast verzendtarief van
    # €3,95"; free from €75 to the Netherlands, Belgium and Germany. It has no
    # visit address and takes no pickup.
    %Shop{
      key: "retrogamingshop",
      name: "Retro Gaming Shop",
      host: "www.retro-gamingshop.nl",
      source: WooCommerce,
      singles_categories: ["597"],
      product_path: @root_product,
      currency: "EUR",
      singles_only: true,
      country: "NL",
      max_pages: 1,
      shipping_from: Decimal.new("3.95"),
      free_shipping_from: Decimal.new("75"),
      pickup_city: nil
    },
    # The seller is NL Global Trading, in Gouda
    # (https://www.gadgetpoint.nl/pages/algemene-voorwaarden, 2026-12-30). The
    # shop also sells cases of several boxes, deals of several products,
    # mystery boxes, boxes of a type the buyer cannot choose, blind boxes and
    # accessories, each named so in its title.
    %Shop{
      key: "gadgetpoint",
      name: "Gadgetpoint",
      host: "www.gadgetpoint.nl",
      source: Shopify,
      # Its titles name the language by a flag alone.
      category_languages: %{
        "japans" => "JP",
        "pokémon japans" => "JP",
        "pokémon chinees" => "Chinese"
      },
      excluded_title_phrases: [
        "case",
        "deal",
        "mystery box",
        "willekeurig type",
        "blind box",
        "figure set",
        "vault x",
        "toploaders",
        "acryl",
        "opbergboxen"
      ],
      currency: "EUR",
      country: "NL",
      # 6 pages in December 2026.
      max_pages: 10,
      # https://www.gadgetpoint.nl/pages/levertijden-en-verzendkosten
      # (2026-12-30): "Grote pakketten verzenden wij altijd met Track & Trace",
      # €7.95, not the €3.95 "Express" option, which is for what fits a
      # letterbox; it states no free-delivery threshold.
      shipping_from: Decimal.new("7.95"),
      free_shipping_from: nil,
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "NL"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to the Netherlands of shops abroad, by shop key: the cheapest
  delivery of a small parcel to an Amsterdam address, in the currency the shop
  quoted it, read from the shops' carts or delivery pages, as each entry's
  comment names its source and date (a rate by weight is the one a single
  boxed product reaches). Only Collecthors publishes a free-delivery threshold
  for the Netherlands. Shops abroad without a known price for the Netherlands
  are left out. The Shopify shops whose cart answered Dutch buyers in euro
  charge them prices of their own (`price_currency`): the German and
  Portuguese ones as for Croatia, the Swedish and Polish ones in euro instead of
  their kronor or złoty.
  """
  def deliveries do
    %{
      "cardcosmos" => %{
        shipping_from: Decimal.new("24.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # 3,000 Ft and 21% VAT, as its cart adds the buyer's country's VAT.
      "cardverse" => %{
        shipping_from: Decimal.new("3630"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      "carddojo" => %{
        shipping_from: Decimal.new("80"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://www.collecthors.eu/ banner (2026-11-23): "Verzendkosten (BE/NL)
      # €8,40 | Gratis vanaf €100 (BE) €150 (NL)". Its prices are the same for
      # buyers in the Netherlands.
      "collecthors" => %{
        shipping_from: Decimal.new("8.40"),
        free_shipping_from: Decimal.new("150"),
        currency: "EUR"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("6.90"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "hobbykort" => %{
        shipping_from: Decimal.new("12.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (36,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("44.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://maximus.be/algemene-voorwaarden/ (2026-12-02): "op 13 euro naar
      # Nederland"; it names no free delivery.
      "maximus" => %{
        shipping_from: Decimal.new("13"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # DPD 32.52 zł and 23% VAT, as its cart splits every rate.
      "paladynat" => %{
        shipping_from: Decimal.new("40"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "pokebros" => %{
        shipping_from: Decimal.new("36"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      "pokespot" => %{
        shipping_from: Decimal.new("150"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "poketalk" => %{
        shipping_from: Decimal.new("14.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; free above €35.
      "pressstart" => %{
        shipping_from: Decimal.new("4.49"),
        free_shipping_from: Decimal.new("35"),
        currency: "EUR"
      },
      # Its product pages (2026-12-28): "Shipping to Netherlands: €20 Tracked. You see
      # the final cost at checkout, before you pay."
      "psydeck" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # https://www.queenofgames.be/algemene-voorwaarden/ (2026-12-02): to the
      # Netherlands 10 € to an address and 7.50 € to a pick-up point; above
      # 150 € delivery to a pick-up point is free (to an address it stays 10 €).
      "queenofgames" => %{
        shipping_from: Decimal.new("7.50"),
        free_shipping_from: Decimal.new("150.01"),
        currency: "EUR"
      },
      "rahtech" => %{
        shipping_from: Decimal.new("18.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "rgfk" => %{
        shipping_from: Decimal.new("34"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its list for buyers in the Netherlands is in euro (`?country=NL`, 2026-11-18).
      "samlarhobby" => %{
        shipping_from: Decimal.new("299"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "EUR"
      },
      "skarbieckart" => %{
        shipping_from: Decimal.new("5.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "skladgier" => %{
        shipping_from: Decimal.new("16.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 2 for orders under 7 000 Ft;
      # the rate falls with the order value, and the page names no free delivery (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("5190"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      "tcgwebshop" => %{
        shipping_from: Decimal.new("8000"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      "vanaheim" => %{
        shipping_from: Decimal.new("90"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://chasedex.se/villkor (2026-11-17): a PostNord tracked letter to
      # the EU for 99 SEK, charged in the buyer's currency, free from 799 SEK.
      "chasedex" => %{
        shipping_from: Decimal.new("99"),
        free_shipping_from: Decimal.new("799"),
        currency: "SEK",
        price_currency: "EUR"
      },
      # https://unicorncards.co.uk/international_shipping (2026-11-17): £5.90
      # for any number of singles, free from £100, VAT and duties prepaid
      # (IOSS). It prices singles only; the shop is read for its singles alone.
      "unicorncards" => %{
        shipping_from: Decimal.new("5.90"),
        free_shipping_from: Decimal.new("100"),
        currency: "GBP"
      },
      # https://bangerpack.com/sidor/terms-and-conditions (2026-12-12): the
      # shipping conditions its product pages' JSON-LD carries, by destination
      # and weight, as its shop in Helsingborg sells in euros. The Netherlands:
      # €11.49 up to 0.5 kg, €11.99 up to 2.7 kg, the row a 1 kg parcel falls
      # in, and €12.49 up to 4.7 kg; none comes with free delivery.
      "bangerpack" => %{
        shipping_from: Decimal.new("11.99"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.empik.com/pomoc/cennik-dostaw (2026-12-12): its table for
      # destinations outside Poland, "Przesyłka kurierska Kraj docelowy:
      # kontynentalne kraje UE … 65,00 zł 0,00 zł" – the first figure for the
      # first product, the second for each next; no free delivery is named.
      "empik" => %{
        shipping_from: Decimal.new("65"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://www.fyft.cz/cena-evropskeho-doruceni/ (2026-12-12): GLS courier
      # to an address, prices include VAT, by destination and weight; the
      # "do 5 kg" column, "Nizozemsko 7,90 € …", the row a 1 kg parcel falls
      # in. It names no free delivery for the Netherlands.
      "fyft" => %{
        shipping_from: Decimal.new("7.90"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Netherlands 3-6 11.01 € —", and the 99 €
      # free-delivery threshold it states for Slovenia and Croatia only.
      "tcgpark" => %{
        shipping_from: Decimal.new("11.01"),
        free_shipping_from: nil,
        currency: "EUR"
      }
    }
  end
end
