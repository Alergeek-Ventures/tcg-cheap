defmodule TcgCheap.Sealed.Shops.Sweden do
  @moduledoc """
  Shops in Sweden, and the deliveries to Sweden of shops abroad
  (`TcgCheap.Sealed.Shops`), in the shops' own currencies.

  The Shopify shops' Pokémon collections were read from their public
  `/collections.json` on 2026-11-14; a shop without a collection that holds
  all its Pokémon products is read whole (its titles must say Pokémon).
  Their singles are not read. Single cards come from Chasedex, which sells
  them alone and whose own index decides what is read, and from PokeStasch,
  whose English singles have a category of their own.

  Delivery within Sweden and to Sweden from abroad: the shops' delivery
  pages, or their anonymous cart's shipping estimate (Shopify), on
  2026-11-14; nil where neither states a price. Unknown terms stay nil.
  """

  alias TcgCheap.Sealed.Shop

  alias TcgCheap.Sealed.ShopFeed.{
    BangerpackSe,
    Chasedex,
    GoogleFeed,
    Quickbutik,
    Shopify,
    Starweb,
    Storeborn,
    WooCommerce
  }

  @shops [
    # Bangerpack (White Tree AB, Helsingborg) runs two shops. bangerpack.com
    # sells abroad in euros and does not ship to Sweden (its FAQ sends Swedish
    # buyers to bangerpack.se), so it is outside the Swedish market. It
    # publishes a Google Shopping export per language on its CDN, sealed
    # products only; the Polish one links to its Polish pages.
    %Shop{
      key: "bangerpack",
      name: "Bangerpack",
      host: "bangerpack.com",
      source: GoogleFeed,
      feed_host: "cdn.bangerpack.com",
      feed_path: "/shopping-pl.xml",
      currency: "EUR",
      country: "SE",
      home_market: false,
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # bangerpack.se sells in Sweden in kronor, at its own prices. Its FAQ
    # (2026-11-16): 29 kr as a letter to the mailbox, 59 kr as a parcel to a
    # pickup point, no free delivery and no pickup at the warehouse.
    # Its listing states no condition; the product page's JSON-LD description
    # ends with the shop's specification list, whose "Skick" line reads
    # "Förseglad" on a sealed copy and "B-vara, skadad förpackning" on one it
    # sells as B-stock with a damaged box (the only values its pages stated in
    # December 2026). "skadad" alone is also the damage counters of a box's
    # contents list, hence the whole phrase.
    %Shop{
      key: "bangerpackse",
      name: "Bangerpack",
      host: "bangerpack.se",
      source: BangerpackSe,
      feed_path: "/pokemon",
      excluded_description_phrases: ["b-vara", "skadad förpackning"],
      currency: "SEK",
      country: "SE",
      max_pages: 1,
      shipping_from: Decimal.new("29"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "chasedex",
      name: "Chasedex",
      host: "chasedex.se",
      source: Chasedex,
      # Not read (the sitemaps decide); nil would disable singles.
      singles_categories: ["all"],
      currency: "SEK",
      singles_only: true,
      country: "SE",
      max_pages: 80,
      shipping_from: Decimal.new("29"),
      free_shipping_from: Decimal.new("499"),
      pickup_city: nil
    },
    %Shop{
      key: "hobbykort",
      name: "Hobbykort",
      host: "hobbykort.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      max_pages: 5,
      shipping_from: Decimal.new("69"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgstore",
      name: "TCGstore",
      host: "tcgstore.se",
      source: Shopify,
      # Its vendor for discontinued products.
      excluded_markers: ["Utgått ur sortiment"],
      currency: "SEK",
      country: "SE",
      # 13 pages in November 2026.
      max_pages: 16,
      shipping_from: Decimal.new("39"),
      free_shipping_from: Decimal.new("2999"),
      pickup_city: nil
    },
    %Shop{
      key: "samlarhobby",
      name: "Samlarhobby",
      host: "www.samlarhobby.se",
      source: Shopify,
      # A damaged copy is titled so ("… Elite Trainer Box (Damaged)") and its
      # description adds "obs damaged plastic wrap".
      excluded_title_phrases: ["damaged"],
      currency: "SEK",
      country: "SE",
      # 6 pages in November 2026.
      max_pages: 8,
      shipping_from: Decimal.new("89"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: nil
    },
    %Shop{
      key: "poketalk",
      name: "PokeTalk",
      host: "www.poketalk.se",
      source: Shopify,
      # Its RareFinds singles are tagged by format.
      excluded_markers: ["format:raw", "format:graded"],
      currency: "SEK",
      country: "SE",
      # 3 pages in November 2026.
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "speltrollet",
      name: "Speltrollet",
      host: "speltrollet.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      max_pages: 25,
      shipping_from: Decimal.new("59"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: nil
    },
    %Shop{
      key: "dragonslair",
      name: "Dragon's Lair",
      host: "dragonslair.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      # 38 pages in November 2026: the shop sells many board games.
      max_pages: 45,
      shipping_from: Decimal.new("49"),
      free_shipping_from: nil,
      pickup_city: "Stockholm"
    },
    %Shop{
      key: "kortarkivet",
      name: "Kortarkivet",
      host: "kortarkivet.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      # 3 pages in November 2026.
      max_pages: 5,
      shipping_from: Decimal.new("59"),
      free_shipping_from: Decimal.new("1500"),
      pickup_city: nil
    },
    %Shop{
      key: "auroradex",
      name: "Auroradex",
      host: "auroradex.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      # 3 pages in November 2026.
      max_pages: 5,
      shipping_from: Decimal.new("59"),
      free_shipping_from: Decimal.new("2499"),
      pickup_city: nil
    },
    %Shop{
      key: "kantovault",
      name: "Kantovault",
      host: "kantovault.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      max_pages: 3,
      shipping_from: Decimal.new("49"),
      free_shipping_from: Decimal.new("2999"),
      pickup_city: nil
    },
    %Shop{
      key: "rahtech",
      name: "Rahtech",
      host: "rahtech.se",
      source: Shopify,
      # It sells only Pokémon: its titles seldom say so.
      mixed_listing: false,
      excluded_markers: ["format:raw", "format:graded"],
      currency: "SEK",
      country: "SE",
      # 1 page in November 2026.
      max_pages: 3,
      shipping_from: Decimal.new("69"),
      free_shipping_from: nil,
      pickup_city: "Malmö"
    },
    %Shop{
      key: "cardshopsweden",
      name: "Cardshop Sweden",
      host: "cardshopsweden.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      # 1 page in November 2026.
      max_pages: 3,
      shipping_from: Decimal.new("65"),
      free_shipping_from: Decimal.new("2999"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgvault",
      name: "TCGVAULT",
      host: "tcgvault.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      max_pages: 2,
      shipping_from: Decimal.new("49"),
      free_shipping_from: Decimal.new("1500"),
      pickup_city: nil
    },
    %Shop{
      key: "cardvalley",
      name: "CardValley",
      host: "www.cardvalley.se",
      source: Storeborn,
      # A Storeborn storefront since 2026-11-26 (it left Shopify). Its parent
      # category "pokemon-sealed-produkter" lacked three products that its
      # collection category lists, so the subcategories are read instead; the
      # sleeved packs are in two of them, and the boxes and vintage ones are
      # empty today. It also sells One Piece and Lorcana (other categories),
      # and packs opened live on stream (marked "öppnas live" in the title or
      # the slug) that are not shipped sealed.
      listing_paths: [
        "/kategorier/collection-boxar",
        "/kategorier/pokemon-booster-box",
        "/kategorier/pokemon-booster-bundle",
        "/kategorier/pokemon-elite-trainer-box-etb",
        "/kategorier/pokemon-blister-packs",
        "/kategorier/pokemon-tins",
        "/kategorier/sleeved-booster-packs",
        "/kategorier/engelska-pokemon-booster-packs",
        "/kategorier/vintage-pokemon"
      ],
      excluded_title_phrases: [
        "one piece",
        "lorcana",
        "match attax",
        "oppnas live",
        "live oppning",
        "liveoppning",
        "mystery box"
      ],
      currency: "SEK",
      country: "SE",
      max_pages: 3,
      # Its shipping policy (updated 2026-09-25) delivers within Sweden only
      # and gives free delivery over 2 500 kr. Its storefront's cart prices
      # tracked PostNord at 55,20 kr before VAT, so 69 kr with the 25% rate.
      shipping_from: Decimal.new("69"),
      free_shipping_from: Decimal.new("2500"),
      pickup_city: nil
    },
    %Shop{
      key: "cardclub",
      name: "Card Club",
      host: "cardclub.se",
      source: Shopify,
      currency: "SEK",
      country: "SE",
      # 6 pages in November 2026.
      max_pages: 8,
      shipping_from: Decimal.new("89"),
      free_shipping_from: Decimal.new("3000"),
      pickup_city: nil
    },
    # Its Pokémon category (WooCommerce Store API, allowed in its robots.txt,
    # checked 2026-11-24); the title decides what is sealed. Delivery:
    # https://theswedishfish.se/shipping/ (2026-11-24), a flat 99 kr by
    # PostNord, free from 3 000 kr.
    %Shop{
      key: "theswedishfish",
      name: "The Swedish Fish",
      host: "theswedishfish.se",
      source: WooCommerce,
      category: "83",
      product_path: ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "SEK",
      country: "SE",
      max_pages: 3,
      shipping_from: Decimal.new("99"),
      free_shipping_from: Decimal.new("3000"),
      pickup_city: nil
    },
    # Its Pokémon category is a Starweb gallery listing that also holds plush
    # toys, collector albums and other games; the title decides what is sealed.
    # "ENDAST FIGURER" marks an advent calendar of figures, not cards.
    # Delivery: https://www.coolcard.se/page/fraktalternativ (2026-12-06): DHL
    # to a service point within Sweden, free from 3 000 kr; the price is shown
    # at checkout and is not published.
    %Shop{
      key: "coolcard",
      name: "Coolcard",
      host: "www.coolcard.se",
      source: Starweb,
      feed_path: "/category/pokmon",
      excluded_title_phrases: ["endast figurer"],
      currency: "SEK",
      country: "SE",
      # 4 pages of 154 products in December 2026.
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: Decimal.new("3000"),
      pickup_city: nil
    },
    # Its Pokémon category through the WooCommerce Store API, allowed in its
    # robots.txt (checked 2026-12-07); the category holds its sealed products
    # only, of several language editions named in their titles, so the title
    # decides what is sealed. Delivery: its cart and terms (2026-12-07) state
    # free shipping within Sweden from 2 999 kr, otherwise a cost shown at
    # checkout; it ships from Gothenburg and has no pickup. A pre-order is
    # marked only in the product description ("Pre-order information: …
    # scheduled for release in Japan on …"), whose `preorder_description_phrases`
    # mark it as one; the Store API reports such products in stock.
    %Shop{
      key: "pokemastersvault",
      name: "Pokemasters Vault",
      host: "pokemastersvault.com",
      source: WooCommerce,
      category: "469",
      product_path: ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      preorder_description_phrases: ["pre order information"],
      currency: "SEK",
      country: "SE",
      # 26 products in one page in December 2026.
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("2999"),
      pickup_city: nil
    },
    # A Quickbutik storefront read from its "Sealed produkter" category (one
    # page of 11 products in December 2026), which holds sealed products only.
    # The title still decides what is sealed: its first-partner illustration
    # series names no sealed product and is left out. A Swedish B-stock copy is
    # marked "B-vara" (also written "bvara"), which the matcher's damaged stems
    # do not know, so the shop keeps both spellings out by phrase. Delivery: its
    # terms https://packsonpacks.se/sidor/terms-and-conditions (2026-12-09)
    # state 1-5 working days with Postnord, no price and no free-delivery
    # threshold.
    %Shop{
      key: "packsonpacks",
      name: "PacksOnPacks",
      host: "packsonpacks.se",
      source: Quickbutik,
      feed_path: "/sealed-produkter",
      excluded_title_phrases: ["b vara", "bvara"],
      currency: "SEK",
      country: "SE",
      max_pages: 4,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its "alla produkter" listing of the Pokémon category (4 pages of 323
    # products in December 2026) mixes sealed products with single and graded
    # cards, sleeves and binders; the title decides what is sealed, and a
    # surprise box (one title says "Endast Box") is no product of one design.
    # Its deck boxes (also the Ultra Pro "Alcove Flip" ones and the one the 151
    # Ultra Premium Collection ships with) and its jumbo coin are storage, not
    # sealed products, and are kept out by phrase, as is a B-stock copy
    # ("B-vara", also "bvara"). Its "… Paradigm Trigger Box (Japansk)" wording
    # is kept out too: the matcher reads it as a Mystery Box, the shop's title
    # cannot say which of the two products it is, and a wrong match prices one
    # product with another's listings.
    # Delivery: its terms https://www.shinycards.se/sidor/allmana-kopevillkor
    # (2026-12-09) give free delivery over 3 499 kr, state no price below it
    # ("Avgifter för frakt anges separat") and free pickup at its Helsingborg
    # store.
    %Shop{
      key: "shinycards",
      name: "Shinycards",
      host: "www.shinycards.se",
      source: Quickbutik,
      feed_path: "/pokemon/82-alla-produkter",
      excluded_title_phrases: [
        "suprise box",
        "endast box",
        "psa",
        "graded",
        "deck box",
        "jumbo mynt",
        "b vara",
        "bvara",
        "paradigm trigger box"
      ],
      currency: "SEK",
      country: "SE",
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: Decimal.new("3499"),
      pickup_city: "Helsingborg"
    },
    # Its /pokemon category (4 pages of 191 products in December 2026) mixes
    # sealed products with plush toys, playmats, deck boxes, binders, graded
    # singles and other games, and sells acrylic display cases for boxes and
    # bundles. The title decides what is sealed; the acrylic cases, deck boxes,
    # portfolios, Topps football cards and One Piece products are excluded by
    # phrase, as are the 30th Celebration "slumpmässigt" (random) collection,
    # which says so only in its slug, and its mystery boxes, which are no product
    # of one design. Its battle figures, battle spinners, playsets, clip-on
    # bandoliers and play-and-display and carry cases are toys, not sealed
    # products, and are kept out by phrase; the eraser sold with two booster
    # packs is a sealed 2-pack blister and stays. A B-stock copy ("B-vara", also
    # "bvara") is kept out by phrase. The shop's "Lucario Ex League Battle Deck"
    # wording is kept out as well: it leaves out "Mega", so it cannot be told
    # from the Mega deck, and the matcher's choice would price one product with
    # the other's listings. Its listing names no currency; its product pages
    # state SEK (`<meta itemprop="priceCurrency" content="SEK">` and the cart
    # script's `currency: 'SEK'`), and every tile's shown price must name kronor.
    # Delivery: its terms
    # https://www.swepoke.se/sidor/terms-and-conditions (2026-12-09) state
    # 2-5 days with Postnord, no price and no free-delivery threshold.
    %Shop{
      key: "swepoke",
      name: "Swepoke",
      host: "www.swepoke.se",
      source: Quickbutik,
      feed_path: "/pokemon",
      excluded_title_phrases: [
        "clear acrylic",
        "med akryl",
        "deck box",
        "deck crafter",
        "portfolio",
        "topps",
        "one piece",
        "slumpmassigt",
        "mystery",
        "lucario ex league battle deck",
        "battle figure",
        "battle spinner",
        "playset",
        "clip n go",
        "play n display",
        "carry case",
        "b vara",
        "bvara"
      ],
      currency: "SEK",
      country: "SE",
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its English singles through the WooCommerce Store API, allowed in its
    # robots.txt (checked 2026-12-12). The shop files its cards by language,
    # each a category of its own: "Engelska Löskort", "Japanska Löskort" and
    # "Övriga", so the English category is read and the others are not.
    # Delivery: its front page states "fri frakt över 1499 kr" and its terms
    # (https://pokestasch.se/kopvillkor/, 2026-12-12) leave the rate below it
    # to the checkout ("Frakt och rabatter beräknas i kassan").
    %Shop{
      key: "pokestasch",
      name: "PokeStasch",
      host: "pokestasch.se",
      source: WooCommerce,
      singles_categories: ["20"],
      product_path: ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "SEK",
      singles_only: true,
      country: "SE",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: Decimal.new("1499"),
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "SE"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Sweden of shops abroad, by shop key; one with no published
  price is only listed.
  """
  def deliveries do
    %{
      # Its cart for buyers in Sweden, in their currency (2026-11-16).
      "beamcardshop" => %{
        shipping_from: Decimal.new("340"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "SEK"
      },
      # Its cart for buyers in Sweden, in their currency (2026-11-16).
      "bescards" => %{
        shipping_from: Decimal.new("95"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "SEK"
      },
      # Its cart to Stockholm, VAT included (2026-11-16).
      "cardverse" => %{
        shipping_from: Decimal.new("3750"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its delivery page says €19.99 to Sweden; the cart asked €29.99.
      "cardcosmos" => %{
        shipping_from: Decimal.new("29.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "SEK"
      },
      # Delivers to Sweden; the price is shown only in the checkout.
      "gemipulls" => %{
        shipping_from: nil,
        free_shipping_from: nil,
        currency: "DKK",
        price_currency: "SEK"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("8.55"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "SEK"
      },
      # Its cart for buyers in Sweden, in their currency (2026-11-16).
      "pkmwinkel" => %{
        shipping_from: Decimal.new("227"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "SEK"
      },
      # Its cart for buyers in Sweden, in their currency (2026-11-16).
      "pokefamily" => %{
        shipping_from: Decimal.new("147"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "SEK"
      },
      # Its cart to Stockholm (2026-11-16).
      "pokemagic" => %{
        shipping_from: Decimal.new("29.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; free above €35.
      "pressstart" => %{
        shipping_from: Decimal.new("4.49"),
        free_shipping_from: Decimal.new("35"),
        currency: "EUR"
      },
      "psydeck" => %{
        shipping_from: Decimal.new("15"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "SEK"
      },
      "rarecards" => %{
        shipping_from: Decimal.new("11.95"),
        free_shipping_from: Decimal.new("350"),
        currency: "EUR"
      },
      "tcgking" => %{
        shipping_from: Decimal.new("10.95"),
        free_shipping_from: Decimal.new("100"),
        currency: "EUR",
        price_currency: "SEK"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 4 for orders under 7 000 Ft;
      # the rate falls with the order value, and the page names no free delivery (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("7190"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Stockholm, VAT included (2026-11-16).
      "tcgwebshop" => %{
        shipping_from: Decimal.new("10160"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # https://unicorncards.co.uk/international_shipping (2026-11-17): £5.90
      # for any number of singles, free from £100, VAT and duties prepaid
      # (IOSS). It prices singles only; the shop is read for its singles alone.
      "unicorncards" => %{
        shipping_from: Decimal.new("5.90"),
        free_shipping_from: Decimal.new("100"),
        currency: "GBP"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (69,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("77.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Stockholm (2026-11-17): DPD 78.06 zł and 23% VAT.
      "paladynat" => %{
        shipping_from: Decimal.new("96.01"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://rgfk.pl/content/1-koszty-dostawy: DHL (2026-11-17).
      "rgfk" => %{
        shipping_from: Decimal.new("54"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://pokespot.pl/pl/i/Czas-i-koszty-dostawy/1: one rate to the EU
      # (2026-11-17).
      "pokespot" => %{
        shipping_from: Decimal.new("150"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://carddojo.pl/pl/i/Czas-i-koszty-dostawy/4: InPost courier to the EU
      # (2026-11-17).
      "carddojo" => %{
        shipping_from: Decimal.new("80"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://zycards.nl/verzending/ (2026-12-03): "Overige landen: € 15,-
      # (Denemarken, Frankrijk, Italië, Luxemburg, Noorwegen, Oostenrijk, Polen,
      # Slovenië, Slowakije, Spanje, Tsjechië en Zweden)"; no free delivery
      # for them. Hungary, Croatia and Portugal are not named.
      "zycards" => %{
        shipping_from: Decimal.new("15"),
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
      # "do 5 kg" column, "Švédsko 11,90 € …", the row a 1 kg parcel falls in.
      # It names no free delivery for Sweden.
      "fyft" => %{
        shipping_from: Decimal.new("11.90"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Sweden 3-6 19.35 € —", and the 99 €
      # free-delivery threshold it states for Slovenia and Croatia only.
      "tcgpark" => %{
        shipping_from: Decimal.new("19.35"),
        free_shipping_from: nil,
        currency: "EUR"
      }
    }
  end
end
