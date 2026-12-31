defmodule TcgCheap.Sealed.Shops.Hungary do
  @moduledoc """
  Shops in Hungary. Their listings and delivery terms were checked on the
  shops' public pages and anonymous carts on 2026-11-14; unknown terms stay
  `nil`.
  """

  alias TcgCheap.Sealed.Shop

  alias TcgCheap.Sealed.ShopFeed.{
    JatekMakettCentrum,
    Shopify,
    ShopRenter,
    Shoptet,
    Unas,
    WooCommerce
  }

  @termek ~r|\A/termek/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @bolt ~r|\A/bolt/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @root_product ~r|\A/[a-z0-9]+(?:-[a-z0-9]+)*/\z|

  @shops [
    %Shop{
      key: "cardempire",
      name: "Card Empire",
      host: "www.cardempire.hu",
      source: Shoptet,
      listing_paths: [
        "/pokemon-booster-box/",
        "/pokemon-booster-pack/",
        "/pokemon-elite-trainer-box/",
        "/pokemon-blister/",
        "/pokemon-tin/",
        "/pokemon-premium-box/",
        "/pokemon-booster-bundle/",
        "/pokemon-build-and-battle-box/",
        "/pokemon-build-and-battle-stadium/",
        "/pokemon-sleeved-booster-pack/",
        "/pokemon-sealed-case/"
      ],
      currency: "HUF",
      country: "HU",
      max_pages: 20,
      shipping_from: Decimal.new("1690"),
      free_shipping_from: Decimal.new("80000"),
      pickup_city: nil
    },
    %Shop{
      key: "rjmods",
      name: "RJ Mods",
      host: "www.rjmods.hu",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "HUF",
      country: "HU",
      # Six pages in December 2026; the same headroom as the country's other
      # Shoptet listing.
      max_pages: 20,
      # Foxpost rate in the product's schema.org shippingDetails.
      shipping_from: Decimal.new("1200"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcgbolt",
      name: "TCGbolt",
      host: "tcgbolt.hu",
      source: WooCommerce,
      category: "19",
      product_path: @bolt,
      sealed_categories: [
        "booster-pokemon",
        "booster-display",
        "elite-trainer-box",
        "ex-box",
        "premium-collection",
        "battle-deck",
        "tin"
      ],
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("1400"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "cobracard",
      name: "CobraCard",
      host: "cobracard.hu",
      source: WooCommerce,
      category: "69",
      product_path: @termek,
      mixed_listing: true,
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("1650"),
      free_shipping_from: nil,
      pickup_city: "Halásztelek"
    },
    %Shop{
      key: "tcgwebshop",
      name: "TCG Webshop",
      host: "tcgwebshop.hu",
      source: WooCommerce,
      category: "5564",
      product_path: @termek,
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("1350"),
      free_shipping_from: Decimal.new("30000"),
      pickup_city: nil
    },
    %Shop{
      key: "cardverse",
      name: "Cardverse",
      host: "www.cardverse.hu",
      source: WooCommerce,
      category: "131",
      product_path: @termek,
      mixed_listing: true,
      currency: "HUF",
      country: "HU",
      max_pages: 10,
      # The parcel-point plugin quotes its price only after selecting a point.
      shipping_from: Decimal.new("2000"),
      free_shipping_from: nil,
      pickup_city: "Szombathely"
    },
    %Shop{
      key: "geekempire",
      name: "Geek Empire",
      host: "geekempire.hu",
      source: WooCommerce,
      category: "1512",
      product_path: @termek,
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("1200"),
      free_shipping_from: nil,
      pickup_city: "Nyíregyháza"
    },
    %Shop{
      key: "holozone",
      name: "Holo Zone",
      host: "holozone.hu",
      source: Shopify,
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("2500"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "mythgames",
      name: "Myth Games",
      host: "mythgames.eu",
      source: Shopify,
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("1990"),
      free_shipping_from: nil,
      pickup_city: "Budapest"
    },
    %Shop{
      key: "gamerunner",
      name: "Gamerunner",
      host: "gamerunner.hu",
      source: ShopRenter,
      listing_paths: ["/gyujtogetos-kartyajatekok/pokemon-tcg"],
      currency: "HUF",
      country: "HU",
      max_pages: 15,
      # https://gamerunner.hu/fizetes-szallitas: GLS parcel locker or
      # collection point, gross (2026-11-25).
      shipping_from: Decimal.new("1190"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "gemklub",
      name: "Gémklub",
      host: "www.gemklub.hu",
      source: ShopRenter,
      listing_paths: [
        "/tarsasjatekok-felnotteknek/gyujtogetos-kartyajatekok-1107/pokemon-tcg-1109"
      ],
      currency: "HUF",
      country: "HU",
      max_pages: 4,
      # https://www.gemklub.hu/szallitas: parcel locker up to 20 000 Ft, free
      # above, gross (2026-11-25).
      shipping_from: Decimal.new("990"),
      free_shipping_from: Decimal.new("20000"),
      pickup_city: "Budapest"
    },
    %Shop{
      key: "drawspot",
      name: "DrawSpot",
      host: "www.drawspot.hu",
      source: ShopRenter,
      listing_paths: [
        "/tcg-kartyak/pokemon/pokemon-booster-box",
        "/tcg-kartyak/pokemon/pokemon-booster-pack",
        "/tcg-kartyak/pokemon/pokemon-elite-trainer-box",
        "/tcg-kartyak/pokemon/pokemon-collection-box-tin-blister-es-special-box"
      ],
      currency: "HUF",
      country: "HU",
      max_pages: 4,
      # The shop marks a pre-order in the product's description where its title
      # and stock do not: the Storm Emerald pack reads "Raktáron" in the
      # listing while its description reads "[ELŐRENDELÉS]" and names the
      # delivery a week out.
      preorder_description_phrases: ["előrendelés", "előrendelhető"],
      # https://www.drawspot.hu/fizetes-szallitas-34: Foxpost parcel locker,
      # free to a locker from 20 000 Ft, gross (2026-11-25).
      shipping_from: Decimal.new("1290"),
      free_shipping_from: Decimal.new("20000"),
      pickup_city: nil
    },
    %Shop{
      key: "revoshop",
      name: "Revo Shop",
      host: "revoshop.hu",
      source: ShopRenter,
      listing_paths: [
        "/pokemon-tcg/japan-269/pokemon-japan-booster-box",
        "/pokemon-tcg/kinai-275/booster-pack-437",
        "/pokemon-tcg/kinai-275/egyeb",
        "/pokemon-tcg/kinai-275/pokemon-kinai-booster-box",
        "/pokemon-tcg/koreai-272/pokemon-koreai-booster-box",
        "/pokemon-tcg/koreai-272/pokemon-koreai-booster-pack"
      ],
      # "[Kína]" (without the "i") marks Chinese products the matcher would read
      # as the Japanese set of the same name; a "FAT" box is six boxes and a
      # "LIVE" pack one opened on a stream; plush toys are no cards.
      excluded_title_phrases: ["Kína", "FAT", "LIVE", "Plush"],
      currency: "HUF",
      country: "HU",
      max_pages: 4,
      # https://revoshop.hu/szallitasi-informaciok: Foxpost parcel locker,
      # per parcel (2026-11-25).
      shipping_from: Decimal.new("1240"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "reflexshop",
      name: "Reflexshop",
      host: "reflexshop.hu",
      source: Unas,
      listing_paths: ["/Tarsasjatekok/Gyujtoi-kartyak/Pokemon"],
      currency: "HUF",
      country: "HU",
      max_pages: 8,
      # https://reflexshop.hu/szallitasi-informaciok: GLS parcel locker or
      # collection point under 15 000 Ft, free from 30 000 Ft, gross; pickup
      # in its Budapest stores is free (2026-11-26).
      shipping_from: Decimal.new("1299"),
      free_shipping_from: Decimal.new("30000"),
      pickup_city: "Budapest"
    },
    %Shop{
      key: "sportkartyabolt",
      name: "Sportkártyabolt",
      host: "sportkartyabolt.hu",
      source: Unas,
      listing_paths: ["/Pokemon-Kartya"],
      currency: "HUF",
      country: "HU",
      max_pages: 4,
      # https://sportkartyabolt.hu/shop_contact.php?tab=shipping: MPL
      # PostaPont parcel locker, free from 30 000 Ft, gross (2026-11-26). Pickup
      # in Veszprém is only by prior arrangement, so none is recorded.
      shipping_from: Decimal.new("1190"),
      free_shipping_from: Decimal.new("30000"),
      pickup_city: nil
    },
    # https://tcgcenter.hu/szallitas/ (2026-12-03): "Házhozszállítás: MPL vagy
    # GLS Futárszolgálattal: 1800 Ft Csomagpontra szállítás: GLS CsomagPont:
    # 1800 Ft FoxPost CsomagPont: 1800 Ft"; it names no free delivery. Its
    # packages ("Csomag") sell several products together, and "olasz" is the
    # Italian edition.
    %Shop{
      key: "tcgcenter",
      name: "TCG Center",
      host: "tcgcenter.hu",
      source: WooCommerce,
      category: "28",
      product_path: @termek,
      excluded_title_phrases: ["csomag", "csomagajanlat", "olasz", "half booster"],
      currency: "HUF",
      country: "HU",
      max_pages: 2,
      shipping_from: Decimal.new("1800"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "geekstore",
      name: "Geekstore",
      host: "www.geekstore.hu",
      source: ShopRenter,
      listing_paths: ["/tarsasjatekok/pokemon-tcg"],
      # "Delta Reign (3 db booster)" and its 6- and 9-booster siblings sell
      # that many boosters, which a single booster's price does not answer.
      excluded_title_phrases: ["db booster"],
      currency: "HUF",
      country: "HU",
      max_pages: 3,
      # https://www.geekstore.hu/fizetes-szallitas-34 (2026-12-11): "Házhozszállítás
      # GLS futárszolgálattal ... Szállítási díj: bruttó 1690 Ft" and "GLS
      # Csomagpont ... Szállítási díj: bruttó 1490 Ft". Its product pages show
      # "Szállítási díj: 1.390 Ft", a rate the delivery page does not list (a
      # parcel locker or pickup point, most likely), so the cheapest method it
      # publishes is recorded. The page names no free delivery, and "Személyes
      # átvételre az üzletünkben van lehetőség" at 1067 Budapest, Teréz krt. 9.,
      # with no fee stated.
      shipping_from: Decimal.new("1490"),
      free_shipping_from: nil,
      pickup_city: "Budapest"
    },
    # Its Pokémon TCG category also lists Ultra Pro accessories. A "többféle"
    # (assorted) mini tin comes in a random design, so it is no one product.
    # https://jatekmakettcentrum.hu/Szallitas (2026-12-28), gross: "Csomagpont,
    # automata 1290 Ft"; the GLS courier costs 1990 to 2190 Ft by the order's
    # value. The page names no free delivery, and its store is closed:
    # "személyes vásárlásra és átvételre már nincs lehetőség".
    %Shop{
      key: "jatekmakettcentrum",
      name: "Játék Makett Centrum",
      host: "jatekmakettcentrum.hu",
      source: JatekMakettCentrum,
      feed_path: "/Termekek/Jatekok.Pokemon-TCG-kartyak/c",
      excluded_title_phrases: ["többféle", "ultra pro"],
      currency: "HUF",
      country: "HU",
      max_pages: 1,
      shipping_from: Decimal.new("1290"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://www.tcgverse.hu/shop_contact.php?tab=shipping (2026-12-28), one
    # price for every order: "ExpressOne futárszolgálat … 2 190 Ft",
    # "ExpressOne csomagpont … 2 090 Ft". It names no free delivery and no
    # pickup.
    %Shop{
      key: "tcgverse",
      name: "TCGVerse",
      host: "www.tcgverse.hu",
      source: Unas,
      listing_paths: [
        "/Booster-pakkok",
        "/Elite-Trainer-Boxok-ETB",
        "/Booster-Boxok-Display",
        "/Collection-Boxok-Szettek"
      ],
      currency: "HUF",
      country: "HU",
      max_pages: 5,
      shipping_from: Decimal.new("2090"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # It sells the Japanese and the English edition, and only a product's
    # category says which. Its cart (2026-12-29), gross: "Foxpost" parcel
    # locker 1490 Ft, home delivery from 2189 Ft; no free delivery is named.
    # Pickup in Győr is only by prior arrangement, so none is recorded.
    %Shop{
      key: "tcgbros",
      name: "TCG Bros",
      host: "tcgbros.hu",
      source: WooCommerce,
      category: "33",
      category_languages: %{"japan-termekek" => "JP"},
      product_path: @root_product,
      currency: "HUF",
      country: "HU",
      # 49 products in December 2026.
      max_pages: 3,
      shipping_from: Decimal.new("1490"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its titles give a card's number, name and print ("021 Charmeleon poke ball
    # rev holo"); the set is the listing's name. It states no language or
    # condition for them, shows scans of the English cards, and names another
    # language where a card has one ("Pokemon Japanese"): those are its graded
    # cards, a category apart that is not read. A set's cards are in up to three
    # listings, and the listing above them holds none.
    %Shop{
      key: "prismacards",
      name: "Prismacards",
      host: "www.prismacards.hu",
      source: ShopRenter,
      singles_categories: [
        "/singles/30c-388/30c-bulk-391",
        "/singles/30c-388/30c-ex-kartyak-394",
        "/singles/ascended-heroes-271/ascended-heroes-bulk-319",
        "/singles/ascended-heroes-271/ascended-heroes-ex-kartyak-268",
        "/singles/ascended-heroes-271/ascended-heroes-hitek-286",
        "/singles/chaos-rising-322/chaos-rising-bulk-325",
        "/singles/chaos-rising-322/chaos-rising-ex-kartyak-340",
        "/singles/chaos-rising-322/chaos-rising-hitek-295",
        "/singles/destined-rivals-304/destined-rivals-bulk-352",
        "/singles/destined-rivals-304/destined-rivals-ex-kartyak-307",
        "/singles/destined-rivals-304/destined-rivals-hitek-301",
        "/singles/journey-together-310/journey-together-bulk-364",
        "/singles/mega-evolution-280/mega-evolution-bulk-328",
        "/singles/mega-evolution-280/mega-evolution-ex-kartyak-283",
        "/singles/mega-evolution-280/mega-evolution-hitek-292",
        "/singles/perfect-order-334/perfect-order-bulk-361",
        "/singles/perfect-order-334/perfect-order-ex-kartyak-343",
        "/singles/perfect-order-334/perfect-order-hitek-298",
        "/singles/phantasmal-flames-274/phantasmal-flames-bulk-331",
        "/singles/phantasmal-flames-274/phantasmal-flames-ex-kartyak-277",
        "/singles/phantasmal-flames-274/phantasmal-flames-htek-289",
        "/singles/pitch-black-377/pitch-black-bulk-380",
        "/singles/pitch-black-377/pitch-black-ex-kartyak-383",
        "/singles/prismatic-evolutions-355/prismatic-evolutions-bulk-358",
        "/singles/surging-sparks-373/surging-sparks-bulk-376",
        "/singles/white-flare-367/white-flare-bulk-370",
        "/singles/promo-kartyak-265"
      ],
      singles_only: true,
      currency: "HUF",
      country: "HU",
      # No sealed listing is read; singles have their own page limit.
      max_pages: 1,
      # https://www.prismacards.hu/fizetes-szallitas-34 (2026-12-31): "Foxpost
      # csomagautomata ... A csomagautomatába küldés díja 1.699 Ft, de legalább
      # 100.000 Ft értékű vásárlás esetén ingyenes!". Pickup in Budapest is
      # only by prior arrangement, so none is recorded.
      shipping_from: Decimal.new("1699"),
      free_shipping_from: Decimal.new("100000"),
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "HU"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Hungary of shops abroad, by shop key (`TcgCheap.Sealed.Shops`),
  each in the currency the shop quotes the delivery in: its own, forints where
  its cart quotes buyers in Hungary in them, or the currency of a delivery
  table it publishes, which need not be the shop's item currency.
  """
  def deliveries do
    %{
      # Its cart for buyers in Hungary, in their currency (2026-11-16).
      "beamcardshop" => %{
        shipping_from: Decimal.new("11200"),
        free_shipping_from: nil,
        currency: "HUF",
        price_currency: "HUF"
      },
      # Its cart for buyers in Hungary, in their currency (2026-11-16).
      "bescards" => %{
        shipping_from: Decimal.new("3200"),
        free_shipping_from: nil,
        currency: "HUF",
        price_currency: "HUF"
      },
      "bulbazard" => %{
        shipping_from: Decimal.new("149"),
        free_shipping_from: nil,
        currency: "CZK"
      },
      "cardcosmos" => %{
        shipping_from: Decimal.new("24.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "HUF"
      },
      "chasedex" => %{
        shipping_from: Decimal.new("99"),
        free_shipping_from: Decimal.new("799"),
        currency: "SEK",
        price_currency: "EUR"
      },
      "gemipulls" => %{
        shipping_from: Decimal.new("229"),
        free_shipping_from: nil,
        currency: "DKK",
        price_currency: "HUF"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("11.45"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "HUF"
      },
      # Its cart for buyers in Hungary, in their currency (2026-11-16).
      "pkmwinkel" => %{
        shipping_from: Decimal.new("7500"),
        free_shipping_from: nil,
        currency: "HUF",
        price_currency: "HUF"
      },
      # Its cart for buyers in Hungary, in their currency (2026-11-16).
      "pokefamily" => %{
        shipping_from: Decimal.new("4900"),
        free_shipping_from: nil,
        currency: "HUF",
        price_currency: "HUF"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; free above €35.
      "pressstart" => %{
        shipping_from: Decimal.new("4.49"),
        free_shipping_from: Decimal.new("35"),
        currency: "EUR"
      },
      # Its product pages name no delivery price for Hungary; they say €20 for
      # each of the three countries they name one for (2026-12-29).
      "psydeck" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "HUF"
      },
      "rarecards" => %{
        shipping_from: Decimal.new("8.95"),
        free_shipping_from: Decimal.new("300"),
        currency: "EUR"
      },
      # Its delivery page: free from €100 to every country it lists (2026-11-16).
      "tcgking" => %{
        shipping_from: Decimal.new("10.95"),
        free_shipping_from: Decimal.new("100"),
        currency: "EUR"
      },
      "unicorncards" => %{
        shipping_from: Decimal.new("5.90"),
        free_shipping_from: Decimal.new("100"),
        currency: "GBP"
      },
      # Its cart to Budapest (2026-11-17): GLS to an address, €10 and 25% VAT.
      "pullz" => %{
        shipping_from: Decimal.new("12.50"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # Its cart to Budapest (2026-11-17), as the cart totals it.
      "pokebros" => %{
        shipping_from: Decimal.new("28"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (24,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("29.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Budapest (2026-11-17): DPD 38.21 zł and 23% VAT.
      "paladynat" => %{
        shipping_from: Decimal.new("47"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://rgfk.pl/content/1-koszty-dostawy: DHL (2026-11-17).
      "rgfk" => %{
        shipping_from: Decimal.new("23"),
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
      # Gamebrand s.r.o. (Kadaň) sells to Hungary at varazslatosjatekok.hu;
      # https://www.varazslatosjatekok.hu/szallitasi_ar/ (2026-12-11):
      # "Csomagküldő 1490 Ft DPD 2690 Ft A megadott összegek 49000 Ft-ig
      # terjedő megrendelésekre vonatkoznak. A 74900 Ft feletti megrendelések
      # ingyenes kiszállításra vonatkoznak." The page states no price for
      # orders between 49 000 and 74 900 Ft; the cheapest rate is taken for
      # them. It prices in forints, so the delivery needs no price_currency.
      "varazslatosjatekok" => %{
        shipping_from: Decimal.new("1490"),
        free_shipping_from: Decimal.new("74900"),
        currency: "HUF"
      },
      # https://www.xzone.hu/info.php (2026-12-29): "Átvételi pont … Packeta 2–4
      # nap 1 300 Ft", the cheapest of its rates; it names no free delivery. It
      # prices in forints, so the delivery needs no price_currency.
      "xzone" => %{
        shipping_from: Decimal.new("1300"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # https://bangerpack.com/sidor/terms-and-conditions (2026-12-12): the
      # shipping conditions its product pages' JSON-LD carries, by destination
      # and weight, as its shop in Helsingborg sells in euros. Hungary: €12.49
      # up to 0.5 kg and €13.49 up to 4.7 kg, the row a 1 kg parcel falls in;
      # neither comes with free delivery.
      "bangerpack" => %{
        shipping_from: Decimal.new("13.49"),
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
      # "do 5 kg" column, "Maďarsko 7,90 € …", the row a 1 kg parcel falls in.
      # It names no free delivery for Hungary.
      "fyft" => %{
        shipping_from: Decimal.new("7.90"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.planetaher.cz/vse-o-nakupu/ (2026-12-12): one row for
      # "Polsko, Německo, Rakousko, Maďarsko, Slovinsko … GLS kurýr 260 Kč",
      # cash on delivery not possible; it names no free delivery for them.
      "planetaher" => %{
        shipping_from: Decimal.new("260"),
        free_shipping_from: nil,
        currency: "CZK"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Hungary 3-5 15.06 € —", and the 99 €
      # free-delivery threshold it states for Slovenia and Croatia only.
      "tcgpark" => %{
        shipping_from: Decimal.new("15.06"),
        free_shipping_from: nil,
        currency: "EUR"
      }
    }
  end
end
