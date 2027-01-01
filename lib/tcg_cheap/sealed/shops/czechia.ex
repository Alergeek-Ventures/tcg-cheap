defmodule TcgCheap.Sealed.Shops.Czechia do
  @moduledoc """
  Shops in Czechia, the guide's region `/cz/` in koruna, and the deliveries to
  Czechia of shops abroad (`TcgCheap.Sealed.Shops`). Kouzelné hry's Hungarian
  shop sells to Hungary alone, outside the Czech market. The Shoptet and
  WooCommerce shops and TCG4You are read from their public Pokémon listings
  (TLAMA games, whose robots.txt forbids listing pagination, from its Zboží
  feed and product pages). Delivery within Czechia is each shop's cheapest
  standard parcel and its free-delivery threshold as the shop states them in
  November 2026; nil where it states none.
  Bulbazard's single cards and Cardstore's English ones (its Japanese cards are
  another category) are read from a category of their own. Other Czech shops
  selling singles (Gengar, Zardo Cards, Kartamanie, Pokémoní máma, ShadowBall)
  are not read.
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.{Shoptet, Tcg4you, WooCommerce, ZboziFeed}

  @shops [
    %Shop{
      key: "azgarra",
      name: "Azgarra",
      host: "www.azgarra.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-produkty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.chaotit.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "chaotit",
      name: "Chaotit",
      host: "www.chaotit.cz",
      source: Shoptet,
      listing_paths: [
        "/pokemon-boostery/",
        "/pokemon-hotove-balicky/",
        "/pokemon-specialni-sety/",
        "/elite-trainer-box/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("79"),
      free_shipping_from: Decimal.new("2500"),
      pickup_city: "České Budějovice"
    },
    %Shop{
      key: "alola",
      name: "Alola",
      host: "www.alola.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.blacklotus.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "blacklotus",
      name: "BlackLotus",
      host: "www.blacklotus.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-produkty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("89"),
      free_shipping_from: Decimal.new("3000"),
      pickup_city: "Ostrava"
    },
    %Shop{
      key: "pokeone",
      name: "Pokeone",
      host: "www.pokeone.cz",
      source: Shoptet,
      listing_paths: [
        "/boostery-pokemon/",
        "/booster-boxy-pokemon/",
        "/booster-bundle/",
        "/elite-trainer-boxy/",
        "/pokemon-plechovky-tin/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokesov",
      name: "Pokešov",
      host: "www.pokesov.cz",
      source: Shoptet,
      listing_paths: ["/elite-trainer-boxy/", "/boostery-2/", "/blistery/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.bulbazard.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "bulbazard",
      name: "Bulbazard",
      host: "www.bulbazard.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-sealed-produkty/"],
      singles_categories: ["/kusove-karty-pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("64"),
      free_shipping_from: Decimal.new("3799"),
      pickup_city: nil
    },
    # Delivery terms: https://www.professoronyx.com/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "professoronyx",
      name: "Professor Onyx",
      host: "www.professoronyx.com",
      source: Shoptet,
      listing_paths: ["/pokemon-produkty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("99"),
      free_shipping_from: nil,
      pickup_city: "Praha"
    },
    # Its English single cards are a category of their own (35 pages in
    # December 2026); the Japanese ones are another category and stay unread.
    %Shop{
      key: "cardstore",
      name: "Cardstore",
      host: "www.cardstore.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-produkty/"],
      singles_categories: ["/anglicke-karty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokefun",
      name: "PokéFun",
      host: "www.pokefun.cz",
      source: Shoptet,
      listing_paths: [
        "/category-sealed-pokemon-boxy-/",
        "/booster-balicky/",
        "/japonske-korejske-boostery/",
        "/japonske-korejske-booster-boxy/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.kouzelnehry.cz/ceny_dopravy/ (checked 2026-11-15).
    %Shop{
      key: "kouzelnehry",
      name: "Kouzelné hry",
      host: "www.kouzelnehry.cz",
      source: Shoptet,
      listing_paths: [
        "/pokemon-booster-boxy/",
        "/pokemon-booster-balicky/",
        "/pokemon-specialni-produkty/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("89"),
      free_shipping_from: Decimal.new("3900"),
      pickup_city: "Kadaň"
    },
    # Gamebrand s.r.o. (Kadaň), which runs Kouzelné hry above, sells to Hungary
    # at varazslatosjatekok.hu in forints. Its terms
    # (https://www.varazslatosjatekok.hu/uzleti-feltetelek/, 2026-12-11): "Az
    # eladó Gamebrand s.r.o., cégjegyzékszám: 21691509, adószám:CZ21691509,
    # székhely Chomutovská 1361 Kadaň, 432 01, Cseh Köztársaság", and "Az eladó
    # csak a Cseh Köztársaság, a Szlovák Köztársaság és Magyarország területén
    # szállítja az árut." Czech buyers have kouzelnehry.cz, so the shop is
    # outside the Czech market; it takes part in the Hungarian one with its
    # delivery to Hungary (`TcgCheap.Sealed.Shops.Hungary.deliveries/0`).
    %Shop{
      key: "varazslatosjatekok",
      name: "Varázslatos Játékok",
      host: "www.varazslatosjatekok.hu",
      source: Shoptet,
      listing_paths: [
        "/pokemon-boosterek/",
        "/pokemon-booster-boxok/",
        "/pokemon-elite-trainer-boxok/",
        "/pokemon-jatek-csomagok/",
        "/pokemon-specialis-termekek/",
        "/pokemon-ajandek-v-boxok/",
        # Its gifts listing carries the Lumiose City mini tins, which the
        # sealed categories above do not.
        "/pokemon-kis-ajandekok/"
      ],
      # "MEGSÉRÜLT FÓLIA", "ENYHÉN MEGSÉRÜLT FÓLIA", "MEGSÉRÜLT TERMÉK" and
      # "SÉRÜLT CSOMAGOLÁS": the same product with damaged shrink wrap or box,
      # sold under its own product id. Phrases match whole words, so "sérült"
      # does not cover "megsérült". Its titles ending in "Booster csomag"
      # (Hungarian for booster pack) are six-pack bundles, as their product
      # pages state, which a single booster's price does not answer; its single
      # packs say "Booster" or "kiegészítő csomag". "Iron Thorns" names the
      # Temporal Forces Elite Trainer Box the catalogue does not list beside
      # the Iron Leaves one, and "Puzzle" is the Ravensburger 3D puzzle ball
      # its gifts listing sells, whose "ball" reads as a sealed word.
      excluded_title_phrases: [
        "megsérült",
        "sérült",
        "booster csomag",
        "iron thorns",
        "puzzle"
      ],
      currency: "HUF",
      country: "CZ",
      home_market: false,
      max_pages: 20,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "realmerch",
      name: "RealMerch",
      host: "www.realmerch.store",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.pokemall.cz/clanky/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "pokemall",
      name: "Pokemall",
      host: "www.pokemall.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      # It sells a box in two conditions, "TOP stav (sběratelský)" and the
      # cheaper "Běžný stav", whose packaging, its page says, may have small
      # cosmetic flaws.
      excluded_title_phrases: ["běžný stav"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("79"),
      free_shipping_from: Decimal.new("3999"),
      pickup_city: "Braškov",
      # A village of fewer than 1,000 inhabitants: not in the towns list.
      pickup_location: {50.0986, 14.0896}
    },
    # Delivery terms: https://www.pokemagic.cz/dopravaplatba/ (checked 2026-11-15).
    %Shop{
      key: "pokemagiccz",
      name: "PokeMagic",
      host: "www.pokemagic.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("79"),
      free_shipping_from: Decimal.new("3500"),
      pickup_city: nil
    },
    %Shop{
      key: "chytjevsechnypoke",
      name: "Chyť je všechny!",
      host: "www.chytjevsechny-poke.cz",
      source: Shoptet,
      listing_paths: [
        "/boostery/",
        "/booster-boxy/",
        "/japonske-booster-boxy/",
        "/ostatni-pokemon-produkty/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "bubuobchod",
      name: "Bubuobchod",
      host: "www.bubuobchod.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-produkty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.mysidoupe.eu/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "mysidoupe",
      name: "Myší doupě",
      host: "www.mysidoupe.eu",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg-booster/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("69"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: "Praha"
    },
    %Shop{
      key: "pokeshop",
      name: "Pokéshop",
      host: "www.pokeshop.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "sragicards",
      name: "SragiCards",
      host: "www.sragicards.cz",
      source: Shoptet,
      listing_paths: ["/boxy/", "/boostery/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "planetaher",
      name: "Planeta Her",
      host: "www.planetaher.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.pokemon4u.cz/doprava-a-platby/ (checked 2026-11-15).
    %Shop{
      key: "pokemon4u",
      name: "Pokemon4U",
      host: "www.pokemon4u.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-karticky/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("70"),
      free_shipping_from: nil,
      pickup_city: "Mladá Boleslav"
    },
    %Shop{
      key: "cardcave",
      name: "CardCave",
      host: "www.cardcave.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "meowtcg",
      name: "Meow TCG",
      host: "www.meowtcg.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "svetkaret",
      name: "Světkaret",
      host: "www.svetkaret.eu",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "herocomics",
      name: "HERO Comics",
      host: "www.herocomics.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokepop",
      name: "Poképop",
      host: "www.pokepop.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Delivery terms: https://www.cdmc.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "cdmc",
      name: "CDMC",
      host: "www.cdmc.cz",
      source: Shoptet,
      listing_paths: ["/pokemon-karty/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("69"),
      free_shipping_from: nil,
      pickup_city: "Ústí nad Labem"
    },
    # Delivery terms: https://www.fyft.cz/doprava/ (checked 2026-11-15).
    %Shop{
      key: "fyft",
      name: "FYFT",
      host: "www.fyft.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("69"),
      free_shipping_from: nil,
      pickup_city: "Praha"
    },
    # Delivery terms: https://www.konzoliste.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "konzoliste",
      name: "Konzoliště",
      host: "www.konzoliste.cz",
      source: Shoptet,
      listing_paths: [
        "/pokemon-boostery/",
        "/pokemon-booster-boxy/",
        "/pokemon-tin-plechovky/",
        "/pokemon-elite-trainer-boxy/"
      ],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("58"),
      free_shipping_from: Decimal.new("2500"),
      pickup_city: "Brno"
    },
    # Delivery terms: https://www.hras.cz/jak-nakupovat/ (checked 2026-11-15).
    %Shop{
      key: "hras",
      name: "HRAS",
      host: "www.hras.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("49"),
      free_shipping_from: nil,
      pickup_city: "Praha"
    },
    # Delivery terms: https://www.magule.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "magule",
      name: "Magule",
      host: "www.magule.cz",
      source: Shoptet,
      listing_paths: ["/sberatelske-karty-tcg-pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("75"),
      free_shipping_from: Decimal.new("1500"),
      pickup_city: "Hrušovany u Brna"
    },
    %Shop{
      key: "spellbound",
      name: "Spellbound",
      host: "www.spellbound.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "wombatgamesshop",
      name: "Wombat Games",
      host: "www.wombatgames-shop.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "obchodjotunheim",
      name: "Jotunheim",
      host: "www.obchodjotunheim.cz",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Read from its Zboží feed and product pages: its robots.txt forbids the
    # listing pagination the Shoptet reader needs.
    # Delivery terms: https://www.tlamagames.com/doprava_platba/ (checked 2026-11-15).
    %Shop{
      key: "tlamagames",
      name: "TLAMA games",
      host: "www.tlamagames.com",
      source: ZboziFeed,
      feed_path: "/zbozi.xml",
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("54"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: "Praha"
    },
    # Delivery terms: https://www.toredo.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "toredo",
      name: "Toredo",
      host: "www.toredo.cz",
      source: Shoptet,
      listing_paths: ["/boostery/", "/booster-boxy/", "/elite-trainer-boxy/"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: Decimal.new("69"),
      free_shipping_from: Decimal.new("2000"),
      pickup_city: nil
    },
    %Shop{
      key: "pokemonkarty",
      name: "Pokémon-karty.cz",
      host: "pokemon-karty.cz",
      source: WooCommerce,
      category: "151,150,160,153,159,158,148,180",
      product_path: ~r|\A/produkt/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "CZK",
      country: "CZ",
      max_pages: 15,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "geekhall",
      name: "GeekHall",
      host: "geekhall.cz",
      source: WooCommerce,
      category: "26",
      product_path: ~r|\A/produkt/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "CZK",
      country: "CZ",
      max_pages: 15,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Store API prices are in haléře (9900 = 99 Kč).
    # https://pokelio.cz/moznosti-dopravy/ (2026-12-02): "Česko ✔ výdejní místo
    # – 89 Kč ✔ doručení na adresu – 139 Kč"; "Pokud objednáš nad 3000 Kč, máš od
    # nás dopravu ZDARMA" (its banner: "doprava po ČR ZDARMA").
    %Shop{
      key: "pokelio",
      name: "Pokélio",
      host: "pokelio.cz",
      source: WooCommerce,
      category: "136,114,116,115,113,118,208",
      product_path: ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      # Its boxes come in variants named for their condition ("Běžný stav" =
      # normal, "Normální", beside a dented or scratched one), and the Store
      # API gives the product one variant's price and stock; the booster
      # packs vary by artwork and are read. "Art Set" is four boosters, one of
      # each artwork, sold as one product; no title uses a Czech word for a
      # multi-pack ("sada", "balení").
      normal_variant_terms: ["Běžný stav", "Normální"],
      excluded_title_phrases: ["art set"],
      currency: "CZK",
      country: "CZ",
      max_pages: 4,
      shipping_from: Decimal.new("89"),
      free_shipping_from: Decimal.new("3000"),
      pickup_city: nil
    },
    # Delivery terms: https://epicdecks.cz/doprava-a-reklamace/ (checked 2026-11-15).
    %Shop{
      key: "epicdecks",
      name: "Epic Decks",
      host: "epicdecks.cz",
      source: WooCommerce,
      category: "34",
      product_path: ~r|\A/produkt/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "CZK",
      country: "CZ",
      max_pages: 15,
      shipping_from: Decimal.new("69"),
      free_shipping_from: Decimal.new("5000"),
      pickup_city: "Praha"
    },
    # Delivery terms: https://bhakti.cz/doprava-a-platba/ (checked 2026-11-15).
    %Shop{
      key: "bhakti",
      name: "BHAKTI.CZ",
      host: "bhakti.cz",
      source: WooCommerce,
      category: "228",
      product_path: ~r|\A/obchod/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "CZK",
      country: "CZ",
      max_pages: 15,
      shipping_from: Decimal.new("89"),
      free_shipping_from: nil,
      pickup_city: "Uherské Hradiště"
    },
    # https://www.pokebreak.eu/doprava-a-platba/ (2026-12-03): "Allegro One
    # Point / One Box – od 65 Kč", "Balíkovna – výdejní místo / box – od 79 Kč";
    # it names no free delivery. Only its Pokémon-only categories are read: the
    # others also list Yu-Gi-Oh!, Star Wars and Lorcana.
    %Shop{
      key: "pokebreak",
      name: "Pokébreak",
      host: "www.pokebreak.eu",
      source: Shoptet,
      listing_paths: [
        "/boostery/",
        "/booster-boxy/",
        "/etb/",
        "/blistery-2/",
        "/collection-a-boxy/"
      ],
      # Rip-and-ship packs are opened for the buyer, and one booster box is
      # sold with damaged foil.
      excluded_title_phrases: ["rip n ship", "poskozena folie"],
      currency: "CZK",
      country: "CZ",
      max_pages: 12,
      shipping_from: Decimal.new("65"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its Pokémon listing holds every sealed Pokémon product; the booster and
    # bundle categories are subsets of it (checked 2026-12-04). One Elite
    # Trainer Box is sold with damaged foil, and one item is the shop's own lot
    # of random cards, so both are left out by title. Delivery is within
    # Czechia only and its price is stated only in the order form
    # (https://www.gordon.games/obchodni-podminky/, 2026-12-04), so none is
    # published; there is pickup at the company's seat in České Budějovice
    # ("Osobní odběr na adrese sídla firmy uvedené v patičce našeho webu").
    %Shop{
      key: "gordon",
      name: "GORDON-TCC",
      host: "www.gordon.games",
      source: Shoptet,
      listing_paths: ["/pokemon/"],
      excluded_title_phrases: ["poskozena folie", "gordiho mystery pack"],
      currency: "CZK",
      country: "CZ",
      max_pages: 40,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "České Budějovice"
    },
    # Delivery terms: https://www.plasticwargaming.com/doprava/
    # (2026-12-16): Balíkovna and Zásilkovna pick-up points 59 Kč, home
    # delivery 79 Kč, personal pickup in Brno free, and free delivery in
    # Czechia from 1 899 Kč. Its Pokémon UP accessories (sleeves, binders,
    # deck boxes, playmats) share the listing and are left out by title.
    %Shop{
      key: "plasticwargaming",
      name: "Plasticwargaming",
      host: "www.plasticwargaming.com",
      source: Shoptet,
      listing_paths: ["/pokemon-tcg/"],
      excluded_title_phrases: ["pokemon up"],
      currency: "CZK",
      country: "CZ",
      max_pages: 10,
      shipping_from: Decimal.new("59"),
      free_shipping_from: Decimal.new("1899"),
      pickup_city: "Brno"
    },
    # Delivery terms: https://www.tcg4you.cz/obchodni-podminky
    # (2027-01-01): it delivers within Czechia only and shows the current
    # delivery prices in the cart, so no price is published. A copy in a
    # crushed box is listed beside the sound ones and left out by title.
    %Shop{
      key: "tcg4you",
      name: "TCG4You",
      host: "www.tcg4you.cz",
      source: Tcg4you,
      feed_path: "/produkty?skupina=Pok%C3%A9mon%20TCG",
      excluded_title_phrases: ["pomackany obal"],
      currency: "CZK",
      country: "CZ",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Seller (terms, 2026-12-17): Successful Plan s.r.o., Ostrava.
    # Delivery terms: https://www.pokeriders.cz/obchodni-podminky/
    # (2026-12-17): delivery by Česká pošta or Zásilkovna within Czechia,
    # Slovakia and Hungary, with the delivery price shown in the cart, so
    # no price is published. The bare-theme reader also reads a card's
    # short description, where this shop states wear, damage or a
    # release date; a card with any of them is not stored as in stock.
    %Shop{
      key: "pokeriders",
      name: "PokeRiders",
      host: "www.pokeriders.cz",
      source: Shoptet,
      listing_paths: [
        "/kategorie/pokemon-box-sety/",
        "/kategorie/balicky-karet--booster/",
        "/kategorie/booster-boxy/",
        "/kategorie/premium-kolekce/",
        "/kategorie/pokemon-plechovky--tin/",
        "/kategorie/tin--velka-krabicka/",
        "/kategorie/mini-tin/"
      ],
      excluded_title_phrases: ["mystery", "30th Celebration 2-Pack Blister"],
      currency: "CZK",
      country: "CZ",
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "CZ"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Czechia of shops abroad, by shop key: the cheapest rate each
  shop publishes for one sealed product to Czechia, VAT included, in the
  currency it quotes it in: its own anonymous cart's quote for a Prague address
  with Czechia chosen in the country selector, a delivery table its page
  publishes, or its structured shipping data, as each entry's comment names its
  source and date. A shop with a `price_currency` charges Czech buyers prices of
  its own in koruna. A shop whose cart quoted no delivery to Czechia is not
  here.
  """
  def deliveries do
    %{
      "beamcardshop" => %{
        shipping_from: Decimal.new("747"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      "bescards" => %{
        shipping_from: Decimal.new("209"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      "cardcosmos" => %{
        shipping_from: Decimal.new("24.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "CZK"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("11.68"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "CZK"
      },
      "hobbykort" => %{
        shipping_from: Decimal.new("139"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "CZK"
      },
      "pkmwinkel" => %{
        shipping_from: Decimal.new("499"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      "pokefamily" => %{
        shipping_from: Decimal.new("323"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      "poketalk" => %{
        shipping_from: Decimal.new("358"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; free above €35.
      "pressstart" => %{
        shipping_from: Decimal.new("4.49"),
        free_shipping_from: Decimal.new("35"),
        currency: "EUR"
      },
      # Its product pages name no delivery price for Czechia; they say €20 for
      # each of the three countries they name one for (2026-12-29).
      "psydeck" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "CZK"
      },
      "rahtech" => %{
        shipping_from: Decimal.new("447"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      "samlarhobby" => %{
        shipping_from: Decimal.new("299"),
        free_shipping_from: nil,
        currency: "SEK",
        price_currency: "CZK"
      },
      "skarbieckart" => %{
        shipping_from: Decimal.new("142"),
        free_shipping_from: nil,
        currency: "CZK",
        price_currency: "CZK"
      },
      # Its list for buyers in Czechia is in euro (`?country=CZ`, 2026-11-18).
      "skladgier" => %{
        shipping_from: Decimal.new("11.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 1 for orders under 7 000 Ft;
      # the rate falls with the order value, and the page names no free delivery (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("4090"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Prague (2026-11-17): 8,000 Ft and 27% VAT.
      "tcgwebshop" => %{
        shipping_from: Decimal.new("10160"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Prague (2026-11-17): 3,000 Ft and 21% VAT.
      "cardverse" => %{
        shipping_from: Decimal.new("3630"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Prague (2026-11-17), as the cart totals it.
      "pokemagic" => %{
        shipping_from: Decimal.new("29.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # Its cart to Prague (2026-11-17), as the cart totals it.
      "pokebros" => %{
        shipping_from: Decimal.new("28"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (26,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("32.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Prague (2026-11-17): DPD 39.02 zł and 23% VAT.
      "paladynat" => %{
        shipping_from: Decimal.new("47.99"),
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
      # https://zycards.nl/verzending/ (2026-12-03): "Overige landen: € 15,-
      # (Denemarken, Frankrijk, Italië, Luxemburg, Noorwegen, Oostenrijk, Polen,
      # Slovenië, Slowakije, Spanje, Tsjechië en Zweden)"; no free delivery
      # for them. Hungary, Croatia and Portugal are not named.
      "zycards" => %{
        shipping_from: Decimal.new("15"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://bangerpack.com/sidor/terms-and-conditions (2026-12-12): the
      # shipping conditions its product pages' JSON-LD carries, by destination
      # and weight, as its shop in Helsingborg sells in euros. Czechia: €12.49
      # up to 0.5 kg, €12.99 up to 2.7 kg, the row a 1 kg parcel falls in, and
      # €13.49 up to 4.7 kg; none comes with free delivery.
      "bangerpack" => %{
        shipping_from: Decimal.new("12.99"),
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
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Czech Republic 3-5 15.06 € —", and the
      # 99 € free-delivery threshold it states for Slovenia and Croatia only.
      "tcgpark" => %{
        shipping_from: Decimal.new("15.06"),
        free_shipping_from: nil,
        currency: "EUR"
      }
    }
  end
end
