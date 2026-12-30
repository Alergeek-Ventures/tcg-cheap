defmodule TcgCheap.Sealed.Shops.Poland do
  @moduledoc """
  Shops in Poland. Delivery prices, free-delivery thresholds and pickup
  cities were checked on the shops' own pages on 2026-10-31; Card Gallery's and
  PokeCoffee's delivery pages on 2026-11-03, Smyk's and Empik's on 2026-11-10.
  Card Gallery publishes pickup in Kraków; PokeCoffee publishes no pickup or
  free threshold. Both chains also deliver to their own stores for free, which
  a single pickup city cannot show, so their delivery facts are the cheapest
  delivery to a parcel point. Pickup store coordinates were geocoded from the
  store addresses with OpenStreetMap Nominatim on 2026-11-01.
  """

  alias TcgCheap.Sealed.Shop

  alias TcgCheap.Sealed.ShopFeed.{
    Am76,
    CeneoFeed,
    Collectify,
    Empik,
    GildiaGrodzisk,
    GoogleFeed,
    Guildmage,
    IdoSell,
    MagicznyRynek,
    Pasaz24,
    Planszomania,
    Pokemonki,
    PrestaShop,
    Sellaio,
    Selly,
    ShoperListing,
    ShopGold,
    Shopify,
    SkyShop,
    Smajk,
    Smyk,
    Sote,
    StajniaGier,
    WooCommerce,
    WooCommerceListing
  }

  @produkt ~r|\A/produkt/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @produkt_no_slash ~r|\A/produkt/[a-z0-9]+(?:-[a-z0-9]+)*\z|
  @product ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @sklep ~r|\A/sklep/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @sklep_nested ~r|\A/sklep/(?:[a-z0-9]+(?:-[a-z0-9]+)*/){1,5}\z|
  @tcg_nested ~r|\A/tcg/(?:[a-z0-9]+(?:-[a-z0-9]+)*/){1,5}\z|

  # Shoper's whole-shop exports; a shop enables one or the other integration.
  @shoper_google "/console/integration/execute/name/GoogleProductSearch"
  @shoper_ceneo "/console/integration/execute/name/CeneoV2"

  @shops [
    # robots.txt forbids the Store API query; ordinary category listings are allowed.
    %Shop{
      key: "pokekarty",
      name: "PokeKarty",
      host: "www.pokekarty.pl",
      source: WooCommerceListing,
      listing_paths: [
        "/boostery-pokemon",
        "/blistry-pokemon",
        "/booster-boxy",
        "/boxy-pokemon",
        "/pokemon-elite-trainer-boxy",
        "/puszki-pokemon"
      ],
      # Flag emoji in a slug are percent-encoded.
      product_path: ~r"\A/product/(?:[a-z0-9-]|%[0-9a-f]{2})+\z",
      max_pages: 10,
      singles_categories: nil,
      shipping_from: nil,
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Warszawa"
    },
    %Shop{
      key: "cardgallery",
      name: "Card Gallery",
      host: "cardgallery.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      singles_categories: ["Single Angielskie", "Karty ocenione (PSA/CGC)"],
      shipping_from: Decimal.new("13.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Kraków"
    },
    %Shop{
      key: "pokecoffee",
      name: "PokeCoffee",
      host: "pokecoffee.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      singles_categories: ["Pojedyncze Karty > Pojedyncze Karty Pokemon"],
      shipping_from: Decimal.new("11.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "alpakagra",
      singles_categories: [
        "Artykuły kolekcjonerskie > Pojedyncze karty kolekcjonerskie > Karty Single Pokemon"
      ],
      name: "AlpakaGra",
      host: "alpakagra.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "atneles",
      name: "Atneles",
      host: "atneles.pl",
      source: WooCommerce,
      category: "22",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: Decimal.new("12"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "boosterland",
      name: "Boosterland",
      host: "boosterland.pl",
      source: WooCommerce,
      category: "40",
      sealed_categories: ["pokemon"],
      product_path: @sklep_nested,
      max_pages: 3,
      shipping_from: Decimal.new("12.99"),
      free_shipping_from: nil,
      pickup_city: "Żukowo",
      pickup_location: {54.3424, 18.3645}
    },
    %Shop{
      key: "boostermania",
      name: "Boostermania",
      host: "boostermania.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("16"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "boosterpoint",
      name: "BoosterPoint",
      host: "boosterpoint.pl",
      source: WooCommerce,
      category: "61",
      sealed_categories: [
        "boostery",
        "booster-box",
        "blistry",
        "boostery-i-blistry",
        "puszki-tins",
        "boxy-vmax-vstar-ex",
        "gotowe-talie-deck",
        "puszki-decki-box-tcg",
        "elite-trainer-boxy",
        "zestawy-kolekcjonerskie"
      ],
      product_path: @produkt,
      max_pages: 10,
      shipping_from: Decimal.new("13.95"),
      free_shipping_from: Decimal.new("499"),
      pickup_city: nil
    },
    %Shop{
      key: "carddojo",
      name: "Card Dojo",
      host: "carddojo.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("19.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "cardfan",
      singles_categories: ["Gry Karciane > Pokemon > Single"],
      name: "CardFan",
      host: "www.cardfan.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("16.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "cardwolf",
      name: "Cardwolf",
      host: "cardwolf.pl",
      source: WooCommerce,
      category: "20,28,38,39",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "cardzhouse",
      name: "CardzHouse",
      host: "cardzhouse.pl",
      source: WooCommerce,
      category: "742",
      sealed_categories: [
        "boostery",
        "3-packi-blistry",
        "booster-bundle",
        "booster-boxy",
        "elite-trainer-boxy",
        "kolekcjonerskie",
        "premium-boxy",
        "puszki",
        "theme-decki"
      ],
      product_path: @product,
      max_pages: 10,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: "Gdynia",
      pickup_location: {54.5200, 18.5332}
    },
    %Shop{
      key: "colligere",
      name: "Colligere",
      host: "colligere.pl",
      source: WooCommerce,
      category: "23",
      sealed_categories: ["pokemon-tcg"],
      product_path: @sklep,
      max_pages: 3,
      shipping_from: Decimal.new("10.99"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "diablestcg",
      name: "Diables TCG",
      host: "diablestcg.pl",
      source: WooCommerce,
      category: "202",
      product_path: @produkt,
      max_pages: 3,
      # Product page: InPost Paczkomat 16,99 zł, free from 400 zł (2026-11-25).
      shipping_from: Decimal.new("16.99"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "epiccard",
      name: "EpicCard",
      host: "epiccard.pl",
      source: IdoSell,
      feed_path: "/search.php?text=pokemon",
      max_pages: 15,
      shipping_from: Decimal.new("15.26"),
      free_shipping_from: Decimal.new("450"),
      pickup_city: "Żory",
      pickup_location: {50.0434, 18.6860}
    },
    %Shop{
      key: "flamberg",
      name: "Flamberg",
      host: "flamberg.com.pl",
      source: IdoSell,
      feed_path: "/pl/menu/pokemon-687",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("400"),
      pickup_city: "Katowice",
      pickup_location: {50.2605, 19.0208}
    },
    %Shop{
      key: "gnom",
      name: "Gnom",
      host: "gnom-sklep.pl",
      source: IdoSell,
      feed_path: "/pl/menu/pokemon-tcg-449",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("450"),
      pickup_city: nil
    },
    %Shop{
      key: "graal",
      name: "Graal",
      host: "sklep-graal.pl",
      source: CeneoFeed,
      feed_path: @shoper_ceneo,
      max_pages: 1,
      shipping_from: Decimal.new("19"),
      free_shipping_from: nil,
      pickup_city: "Warszawa",
      pickup_location: {52.2129, 20.9558}
    },
    %Shop{
      key: "gralnia",
      name: "Gralnia",
      host: "gralnia.org",
      source: WooCommerce,
      category: "229",
      product_path: @produkt,
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # robots.txt forbids the Store API; ordinary category listings are allowed.
    %Shop{
      key: "grovetcg",
      name: "Grove TCG",
      host: "grovetcg.pl",
      source: WooCommerceListing,
      listing_paths: ["/kategoria-produktu/pokemon/"],
      mixed_listing: false,
      product_path: @produkt,
      # Nine pages in December 2026.
      max_pages: 20,
      shipping_from: Decimal.new("13.99"),
      free_shipping_from: Decimal.new("499"),
      pickup_city: "Tarnowskie Góry",
      pickup_location: {50.4489, 18.8627}
    },
    %Shop{
      key: "grybezpradu",
      name: "Gry Bez Prądu",
      host: "grybezpradu.eu",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("14.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: "Poznań",
      pickup_location: {52.4137, 16.8951}
    },
    %Shop{
      key: "gryujanusza",
      name: "Gry u Janusza",
      host: "gryujanusza.pl",
      source: Shopify,
      max_pages: 6,
      shipping_from: Decimal.new("18"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "hejmistrzu",
      name: "Hej Mistrzu",
      host: "hejmistrzu.pl",
      source: WooCommerce,
      category: "25",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Rumia",
      pickup_location: {54.5565, 18.4092}
    },
    %Shop{
      key: "jigglypack",
      name: "Jigglypack",
      host: "www.jigglypack.pl",
      source: WooCommerce,
      category: "191",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "kantodrop",
      singles_categories: ["KARTY SV", "KARTY ME", "KARTY SWSH"],
      name: "KantoDrop",
      host: "kantodrop.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("14.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "karciarz",
      name: "Karciarz",
      host: "karciarz.com",
      source: WooCommerce,
      category: "15",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: Decimal.new("16"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "kartomaniak",
      singles_categories: ["Karty - Single > Pokémon"],
      name: "Kartomaniak",
      host: "kartomaniak.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "kartonada",
      name: "Kartonada",
      host: "kartonada.pl",
      source: WooCommerce,
      category: "16",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: Decimal.new("14.99"),
      free_shipping_from: Decimal.new("399"),
      pickup_city: "Suwałki",
      pickup_location: {54.0991, 22.9304}
    },
    %Shop{
      key: "kartoteka",
      name: "Kartoteka",
      host: "sklepkartoteka.pl",
      source: WooCommerce,
      category: "78,80",
      # English singles only; Japanese, Korean and Chinese ones have their own.
      singles_categories: ["79"],
      product_path: @produkt,
      max_pages: 3,
      shipping_from: Decimal.new("16.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "kartsy",
      name: "Kartsy",
      host: "kartsy.pl",
      source: IdoSell,
      feed_path: "/search.php?text=pokemon",
      max_pages: 3,
      shipping_from: Decimal.new("9.9"),
      free_shipping_from: nil,
      pickup_city: "Kraków",
      pickup_location: {50.0177, 19.9060}
    },
    %Shop{
      key: "kegami",
      name: "Kegami",
      host: "kegami.pl",
      source: Sellaio,
      listing_paths: [
        "/karty-pokemon-tcg/boostery-pokemon",
        "/karty-pokemon-tcg/zestawy-pokemon-tcg"
      ],
      # Keychain-case bundles ("Mystery Box – etui na kartę (brelok) + booster").
      excluded_title_phrases: ["etui"],
      max_pages: 2,
      # Product page (it has no delivery page): Pocztex locker 10 zł, free from
      # 300 zł (2026-11-25).
      shipping_from: Decimal.new("10"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "krainagoblinow",
      name: "Kraina Goblinów",
      host: "krainagoblinow.pl",
      source: WooCommerce,
      category: "92",
      product_path: @produkt,
      # "Produkt dostępny tylko stacjonarnie!": the Store API still calls it
      # purchasable, and its page hides the cart button. Some products carry
      # the message only in their short description, without the attribute.
      store_only_term: {"pa_uwagi", "noonlinesell"},
      store_only_description_phrases: ["Produkt dostępny tylko stacjonarnie"],
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "krajen",
      name: "Krajen",
      host: "krajen.pl",
      source: WooCommerce,
      category: "113",
      product_path: @tcg_nested,
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "kupteraz",
      name: "Kup Teraz",
      host: "kupteraz.com.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("18"),
      free_shipping_from: Decimal.new("499"),
      pickup_city: nil
    },
    %Shop{
      key: "lootquest",
      name: "LootQuest",
      host: "lootquest.pl",
      source: WooCommerce,
      # Its photos carry the shop's address as a watermark.
      images: false,
      category: "55",
      sealed_categories: [
        "pokemon-boostery",
        "pokemon-blistry",
        "pokemon-zestawy",
        "pokemon-talie"
      ],
      product_path: @produkt,
      max_pages: 10,
      shipping_from: Decimal.new("14"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "luznepaczki",
      singles_categories: ["Single > Pokemon"],
      name: "Luźne Paczki",
      host: "luznepaczki.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "magiccafe",
      name: "Magic Cafe",
      host: "magiccafe.eu",
      source: WooCommerce,
      category: "257",
      product_path: @product,
      max_pages: 10,
      shipping_from: Decimal.new("12.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "mepel",
      name: "Mepel",
      host: "mepel.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("7"),
      free_shipping_from: Decimal.new("70"),
      pickup_city: "Katowice",
      # The store address is unpublished: the company's registered address.
      pickup_location: {50.2320, 18.9633}
    },
    %Shop{
      key: "mrpuggy",
      singles_categories: ["Karty Kolekcjonerskie > Karty Pokemon > Single Pokemon"],
      name: "Mr. Puggy",
      host: "mrpuggy.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      # Its sold-out products, a 5 000 zł card too, are at 1 zł (2026-12-25).
      sold_out_price: Decimal.new(1),
      max_pages: 1,
      # Product page: GLS Automat Paczkowy 9,99 zł, free from 300 zł (2026-11-25).
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Kraków",
      pickup_location: {50.0208, 20.0498}
    },
    %Shop{
      key: "nearmint",
      name: "Nearmint",
      host: "nearmint.pl",
      source: WooCommerce,
      category: "32",
      product_path: @produkt_no_slash,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "oscg",
      name: "OSCG",
      host: "oscg.pl",
      source: WooCommerce,
      category: "44",
      # The description of a damaged copy opens with "Produkt z Kategorii
      # Outlet" and names its flaw ("Wada produktu – delikatnie naderwana folia").
      excluded_description_phrases: ["produkt z kategorii outlet", "wada produktu"],
      product_path: @produkt,
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "paladynat",
      name: "Paladynat",
      host: "paladynat.pl",
      source: WooCommerce,
      category: "4500",
      product_path: @sklep_nested,
      max_pages: 3,
      shipping_from: Decimal.new("13.5"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "panmysza",
      name: "Pan Mysza",
      host: "panmysza.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("600"),
      pickup_city: nil
    },
    %Shop{
      key: "pika",
      name: "pi-ka.space",
      host: "pi-ka.space",
      source: WooCommerce,
      category: "587",
      singles_categories: ["123"],
      product_path: @product,
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pikatube",
      singles_categories: ["Single/Slaby/Akcesoria"],
      name: "PikaTube",
      host: "pikatube.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "planszolek",
      name: "Planszołek",
      host: "www.planszolek.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("11.99"),
      free_shipping_from: Decimal.new("450"),
      pickup_city: "Brzesko",
      pickup_location: {49.9670, 20.6073}
    },
    %Shop{
      key: "pokebeast",
      name: "PokeBeast",
      host: "pokebeast.pl",
      source: WooCommerce,
      category: "16,17",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: Decimal.new("11.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "pokecollect",
      name: "PokeCollect",
      host: "pokecollect.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("12.9"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: "Lublin",
      pickup_location: {51.2516, 22.5437}
    },
    %Shop{
      key: "pokegemcollector",
      singles_categories: ["Single TCG > Pokemon TCG > Angielskie"],
      name: "PokeGemCollector",
      host: "www.pokegemcollector.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("16.95"),
      free_shipping_from: Decimal.new("600"),
      pickup_city: nil
    },
    %Shop{
      key: "pokelab",
      name: "Poke-Lab",
      host: "poke-lab.pl",
      source: Shopify,
      singles_categories: ["pojedyncze-karty"],
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "pokemaniak",
      name: "Pokemaniak",
      host: "pokemaniak.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "pokenest",
      name: "PokeNest",
      host: "pokenest.pl",
      source: WooCommerce,
      category: "70,76,77,90,91,92",
      singles_categories: ["99"],
      product_path: @produkt,
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("299"),
      pickup_city: nil
    },
    %Shop{
      key: "pokespot",
      name: "PokeSpot",
      host: "pokespot.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("13.49"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Luboń",
      # The street is unpublished: the centre of Luboń.
      pickup_location: {52.3367, 16.8718}
    },
    %Shop{
      key: "pokeverse",
      name: "PokeVerse",
      host: "www.pokeverse.pl",
      source: WooCommerce,
      category: "71",
      product_path: @produkt,
      max_pages: 5,
      shipping_from: Decimal.new("10.97"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "razorcards",
      name: "Razor Cards",
      host: "razorcards.pl",
      source: WooCommerce,
      category: "16",
      product_path: @produkt,
      max_pages: 12,
      shipping_from: nil,
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "redraft",
      name: "Redraft",
      host: "redraft.pl",
      source: IdoSell,
      feed_path: "/pl/menu/pokemon-tcg-176.html",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("400"),
      pickup_city: "Katowice",
      pickup_location: {50.2572, 19.0122}
    },
    %Shop{
      key: "skarbieckart",
      name: "SkarbiecKart",
      host: "skarbieckart.pl",
      source: Shopify,
      max_pages: 3,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "skladgier",
      name: "Skład Gier",
      host: "skladgier.pl",
      source: Shopify,
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "straganogra",
      name: "Stragan Ogra",
      host: "straganogra.pl",
      source: WooCommerce,
      category: "30",
      product_path: @produkt,
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Chrzanów",
      pickup_location: {50.1423, 19.4082}
    },
    %Shop{
      key: "strefakart",
      name: "Strefa Kart",
      host: "strefakart.pl",
      source: WooCommerce,
      category: "17",
      singles_categories: ["51"],
      product_path: @product,
      max_pages: 8,
      shipping_from: Decimal.new("10"),
      free_shipping_from: Decimal.new("299"),
      pickup_city: nil
    },
    %Shop{
      key: "strefamarzen",
      name: "Strefa Marzeń",
      host: "strefamarzen.pl",
      source: IdoSell,
      feed_path: "/search.php?text=pokemon+tcg",
      max_pages: 12,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: Decimal.new("350"),
      pickup_city: "Bielsko-Biała",
      pickup_location: {49.8283, 19.0479}
    },
    %Shop{
      key: "strefatcg",
      singles_categories: ["Pokemon TCG > single"],
      name: "Strefa TCG",
      host: "strefa-tcg.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("12"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "swiatkart",
      # The feed files every single under plain "Single", other games too.
      singles_categories: ["Single"],
      name: "Świat Kart",
      host: "swiatkart.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: Decimal.new("599"),
      pickup_city: nil
    },
    %Shop{
      key: "tcghobby",
      name: "TCGHobby",
      host: "tcghobby.pl",
      source: WooCommerce,
      category: "199",
      product_path: @produkt,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "tcghub",
      name: "TCG Hub",
      host: "tcghub.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("12"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcglove",
      name: "TCGLove",
      host: "www.tcglove.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      sold_out_price: Decimal.new(1),
      max_pages: 1,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgtrener",
      name: "TCG Trener",
      host: "tcgtrener.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("18"),
      free_shipping_from: Decimal.new("600"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgzielona",
      name: "TCG Zielona",
      host: "tcg-zielona.pl",
      source: WooCommerce,
      category: "122",
      product_path: @product,
      max_pages: 3,
      shipping_from: Decimal.new("16.99"),
      free_shipping_from: Decimal.new("800"),
      pickup_city: nil
    },
    %Shop{
      key: "time4magic",
      name: "Time4Magic",
      host: "time4magic.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("12.99"),
      free_shipping_from: Decimal.new("349"),
      pickup_city: "Wrocław",
      pickup_location: {51.1223, 16.9932}
    },
    %Shop{
      key: "tubacards",
      name: "TubaCards",
      host: "tubacards.pl",
      source: WooCommerce,
      category: "26",
      product_path: @sklep_nested,
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "zagrajnik",
      name: "Zagrajnik",
      host: "zagrajnik.shop",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("349"),
      pickup_city: "Izabelin C",
      pickup_location: {52.2944, 20.8131}
    },
    %Shop{
      key: "zarc",
      name: "Zarc",
      host: "zarc.pl",
      source: GoogleFeed,
      feed_path: @shoper_google,
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: Decimal.new("600"),
      pickup_city: "Jaworzno",
      pickup_location: {50.2022, 19.2741}
    },
    %Shop{
      key: "zgrani",
      name: "Zgrani",
      host: "zgrani.pl",
      source: IdoSell,
      feed_path: "/pl/menu/pokemon-208",
      max_pages: 5,
      shipping_from: Decimal.new("11.99"),
      free_shipping_from: Decimal.new("199"),
      pickup_city: nil
    },
    %Shop{
      key: "3trolle",
      name: "Trzy Trolle",
      host: "3trolle.pl",
      source: PrestaShop,
      listing_paths: ["/833-pokemon"],
      max_pages: 12,
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "arenasklep",
      singles_categories: ["/13-pokemon-tcg-single"],
      name: "Arena Centrum Gier",
      host: "arena-sklep.pl",
      source: PrestaShop,
      listing_paths: ["/15-pokemon-tcg"],
      max_pages: 3,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: Decimal.new("199"),
      pickup_city: nil
    },
    %Shop{
      key: "grymel",
      name: "Grymel",
      host: "grymel.pl",
      source: PrestaShop,
      listing_paths: ["/204-karty-pokemon-trading-card-game"],
      max_pages: 2,
      shipping_from: Decimal.new("13.9"),
      free_shipping_from: Decimal.new("149.9"),
      pickup_city: nil
    },
    %Shop{
      key: "heartspub",
      name: "Hearts Pub",
      host: "hearts.pub",
      source: CeneoFeed,
      feed_path: "/sklep/feed/stany.xml",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Gliwice",
      pickup_location: {50.2882, 18.6713}
    },
    %Shop{
      key: "hobbity",
      name: "Hobbity",
      host: "hobbity.pl",
      source: PrestaShop,
      listing_paths: ["/gry-karciane-kolekcjonerskie/pokemon-tcg"],
      max_pages: 12,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("289"),
      pickup_city: "Nowy Sącz",
      pickup_location: {49.6188, 20.6944}
    },
    %Shop{
      key: "monsteriada",
      name: "Monsteriada",
      host: "monsteriada.pl",
      source: PrestaShop,
      listing_paths: ["/93-pokemon-tcg-karty-kolekjonerskie"],
      max_pages: 8,
      shipping_from: Decimal.new("12"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "pegazgry",
      name: "Centrum Gier Pegaz",
      host: "pegaz-gry.pl",
      source: PrestaShop,
      listing_paths: ["/22-pokemon-tcg-gra-karciana-sklep-bydgoszcz"],
      max_pages: 10,
      shipping_from: Decimal.new("10"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: "Bydgoszcz",
      pickup_location: {53.1209, 17.9978}
    },
    %Shop{
      key: "basanti",
      name: "Basanti Pokemon",
      host: "poke.basanti.pl",
      source: PrestaShop,
      listing_paths: ["/71-rodzaje"],
      max_pages: 8,
      shipping_from: Decimal.new("17.9"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "poketeka",
      name: "Poketeka",
      host: "www.poketeka.pl",
      source: PrestaShop,
      listing_paths: ["/56-pokemon-tcg"],
      max_pages: 10,
      shipping_from: Decimal.new("10"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "rgfk",
      name: "RGFK",
      host: "rgfk.pl",
      source: PrestaShop,
      listing_paths: ["/k/51874/pokemon-tcg"],
      excluded_title_phrases: ["outlet"],
      max_pages: 12,
      shipping_from: Decimal.new("10"),
      free_shipping_from: Decimal.new("200"),
      pickup_city: nil
    },
    %Shop{
      key: "stajniagier",
      name: "Stajnia Gier",
      host: "stajnia-gier.pl",
      source: StajniaGier,
      feed_path: "/kategoria/pokemon-tcg",
      max_pages: 4,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("350"),
      pickup_city: nil
    },
    %Shop{
      key: "strefamtg",
      name: "Strefa MTG",
      host: "strefamtg.pl",
      source: PrestaShop,
      listing_paths: ["/2837-boostery-i-boxy-pokemon", "/2838-talie-i-zestawy-kart-pokemon"],
      max_pages: 6,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "vanaheim",
      name: "Vanaheim",
      host: "vanaheim.pl",
      source: PrestaShop,
      listing_paths: ["/pl/2095-pokemon-tcg"],
      max_pages: 3,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: "Kraków",
      pickup_location: {50.0655, 19.9527}
    },
    %Shop{
      key: "wgre",
      name: "wGRE",
      host: "wgre.pl",
      source: PrestaShop,
      listing_paths: ["/257-tcg"],
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "planszomania",
      name: "Planszomania",
      host: "www.planszomania.pl",
      source: Planszomania,
      feed_path: "/szukaj/pokemon",
      max_pages: 1,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("350"),
      pickup_city: "Warszawa",
      pickup_location: {52.2603, 20.9208}
    },
    %Shop{
      key: "merfolk",
      name: "Merfolk",
      host: "sklep.merfolk.pl",
      source: Pasaz24,
      feed_path: "/category/POKEMON-TCG-345476",
      max_pages: 12,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Pruszków",
      pickup_location: {52.1669, 20.8029}
    },
    %Shop{
      key: "sidequest",
      name: "Side Quest",
      host: "www.sklep.sidequest.pl",
      source: Pasaz24,
      feed_path: "/category/Pokemon-TCG-445952",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Gdańsk",
      pickup_location: {54.3782, 18.6041}
    },
    %Shop{
      key: "am76",
      name: "AM76",
      host: "am76.pl",
      source: Am76,
      feed_path: "/pokemon",
      max_pages: 6,
      shipping_from: Decimal.new("12.99"),
      free_shipping_from: Decimal.new("390"),
      pickup_city: "Warszawa",
      pickup_location: {52.1407, 21.0596}
    },
    %Shop{
      key: "gildiagrodzisk",
      name: "Gildia Grodzisk",
      host: "gildiagrodzisk.pl",
      source: GildiaGrodzisk,
      feed_path: "/category/pokemon-tcg",
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Grodzisk Mazowiecki",
      pickup_location: {52.1084, 20.6226}
    },
    %Shop{
      key: "magicznyrynek",
      name: "Magiczny Rynek",
      host: "magicznyrynek.pl",
      source: MagicznyRynek,
      feed_path: "/collections/pokemon/",
      max_pages: 10,
      shipping_from: Decimal.new("16"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "guildmage",
      name: "Guildmage",
      host: "guildmage.pl",
      source: Guildmage,
      feed_path: "/search?game=pokemon",
      max_pages: 4,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "collectify",
      name: "Collectify",
      host: "collectify.pl",
      source: Collectify,
      feed_path: "/sealed-products",
      max_pages: 5,
      shipping_from: Decimal.new("18.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "smajk",
      name: "Smajk",
      host: "smajk.pl",
      source: Smajk,
      feed_path: "/c/pokemon-tcg",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "smyk",
      name: "Smyk",
      host: "www.smyk.com",
      source: Smyk,
      feed_path: "/pl/pl/zabawki-gry/pokemon-tcg.html",
      max_pages: 1,
      shipping_from: Decimal.new("8.99"),
      free_shipping_from: Decimal.new("199"),
      pickup_city: nil
    },
    %Shop{
      key: "empik",
      name: "Empik",
      host: "www.empik.com",
      source: Empik,
      feed_path: "/zabawki/karty-kolekcjonerskie,3777,s",
      listing_paths: [
        "/zabawki/karty-kolekcjonerskie/zestawy-kart,377703,s",
        "/zabawki/karty-kolekcjonerskie/saszetki-z-kartami,377701,s",
        "/zabawki/karty-kolekcjonerskie/puszki-kart,377702,s"
      ],
      max_pages: 10,
      shipping_from: Decimal.new("10.99"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: nil
    },
    %Shop{
      key: "elfiagrota",
      name: "Elfia Grota",
      host: "elfiagrota.pl",
      source: ShopGold,
      listing_paths: ["/pokmon-c-43.html"],
      max_pages: 12,
      # Product pages: InPost Paczkomaty and ORLEN Paczka 20 zł; no free-delivery
      # threshold published (2026-11-25).
      shipping_from: Decimal.new("20"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "karcianybunkier",
      name: "Karciany Bunkier",
      host: "karcianybunkier.pl",
      source: ShopGold,
      listing_paths: ["/httpspokevcrpl-c-16.html"],
      max_pages: 12,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "lochyikoty",
      name: "Lochy i Koty",
      host: "www.lochyikoty.pl",
      source: ShopGold,
      listing_paths: ["/pokemon-produkty-c-10.html"],
      max_pages: 12,
      shipping_from: Decimal.new("10"),
      free_shipping_from: Decimal.new("1000"),
      pickup_city: nil
    },
    %Shop{
      key: "moriongames",
      name: "Morion Games",
      host: "www.moriongames.pl",
      source: ShopGold,
      listing_paths: ["/httpswwwmoriongamesplpokemon-c-6-13-131html-c-6_13_131.html"],
      max_pages: 30,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("600"),
      pickup_city: "Warszawa",
      pickup_location: {52.2744, 20.9378}
    },
    %Shop{
      key: "pokapoke",
      name: "PokaPoke",
      host: "pokapoke.pl",
      source: ShopGold,
      listing_paths: ["/pokemon-tcg-c-1.html"],
      max_pages: 6,
      shipping_from: Decimal.new("14.99"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "poketrader",
      name: "PokeTrader",
      host: "poketrader.eu",
      source: ShopGold,
      listing_paths: [
        "/booster-c-1.html",
        "/booster-box-c-3.html",
        "/elite-trainer-box-etb-c-4.html",
        "/blistry-checklane-c-5.html",
        "/boxy-upc-c-6.html",
        "/puszki-c-7.html",
        "/decki-produkty-dla-graczy-c-9.html",
        "/3-pack-tech-sticker-c-192.html",
        "/japonskie-karty-pokemon-c-130.html",
        "/chinskie-karty-pokemon-c-196.html"
      ],
      max_pages: 5,
      # Product page: ORLEN Paczka 11,99 zł is the cheapest of its methods
      # (2026-11-25); a few products carry their own free-delivery badge.
      shipping_from: Decimal.new("11.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "truecollector",
      name: "True Collector",
      host: "www.truecollector.pl",
      source: ShopGold,
      listing_paths: ["/pokmon-tcg-c-1.html"],
      max_pages: 12,
      # Product pages: DPD Kurier 21,99 zł; no free-delivery threshold published
      # (2026-11-25).
      shipping_from: Decimal.new("21.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "twojekarty",
      name: "TwojeKarty.pl",
      host: "twojekarty.pl",
      source: ShopGold,
      listing_paths: [
        "/boostery-c-59.html",
        "/booster-boxy-c-60.html",
        "/elite-trainer-boxy-c-61.html",
        "/blistry-3-packi-mini-albumy-c-62.html",
        "/puszki-boxy-c-63.html",
        "/decki-i-produkty-dla-graczy-c-65.html",
        "/japonskie-karty-pokemon-c-112.html",
        "/chinskie-karty-pokemon-c-146.html",
        "/koreanskie-karty-pokemon-c-140.html"
      ],
      max_pages: 20,
      shipping_from: Decimal.new("13"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "plastiq",
      name: "Plastiq",
      host: "plastiq.pl",
      source: Selly,
      listing_paths: ["/karty-pokemon,c127.html"],
      max_pages: 8,
      shipping_from: Decimal.new("18"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: "Warszawa",
      pickup_location: {52.1677, 21.0048}
    },
    %Shop{
      key: "wilczek",
      name: "Wilczek Poznań",
      host: "wilczek.poznan.pl",
      source: Sote,
      listing_paths: ["/category/pokemon"],
      max_pages: 12,
      shipping_from: Decimal.new("17"),
      free_shipping_from: nil,
      pickup_city: "Poznań",
      pickup_location: {52.4082, 16.9385}
    },
    %Shop{
      key: "bastiontcg",
      name: "Bastion TCG",
      host: "bastiontcg.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon/38",
      max_pages: 4,
      shipping_from: Decimal.new("17"),
      free_shipping_from: Decimal.new("999"),
      pickup_city: nil
    },
    %Shop{
      key: "dragonus",
      name: "Dragonus",
      host: "dragonus.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon/315",
      mixed_listing: true,
      max_pages: 8,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Kraków",
      pickup_location: {50.0669, 19.9566}
    },
    %Shop{
      key: "kartexpol",
      singles_categories: ["/pl/c/Angielskie/216"],
      name: "Kartexpol",
      host: "www.kartexpol.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon-TCG/38",
      max_pages: 8,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "lukillo",
      name: "Lukillo",
      host: "lukillo.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon-TCG/46",
      max_pages: 4,
      shipping_from: Decimal.new("12.99"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    },
    %Shop{
      key: "magplanszowy",
      name: "Mag Planszowy",
      host: "magplanszowy.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon-TCG/52",
      max_pages: 6,
      shipping_from: Decimal.new("15.99"),
      free_shipping_from: nil,
      pickup_city: "Wrocław",
      pickup_location: {51.1120, 17.0356}
    },
    %Shop{
      key: "mycards",
      singles_categories: ["/pl/c/Single-Angielskie/26"],
      name: "MyCards.pl",
      host: "mycards.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon-TCG/1",
      max_pages: 6,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokesmart",
      singles_categories: [
        "/pl/c/Era-Mega-Evolution/273",
        "/pl/c/Era-Scarlet-Violet/79",
        "/pl/c/Era-Sword-Shield/78",
        "/pl/c/Karty-Promo/261"
      ],
      name: "PokeSmart",
      host: "pokesmart.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Produkty-Pokemon/232",
      preorder_path: "/pl/c/Produkty-Pokemon/232/1/default/1/f_collection_21/1",
      max_pages: 3,
      shipping_from: Decimal.new("11.95"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    %Shop{
      key: "raventcg",
      singles_categories: ["/pl/collection/Karty-Single/13"],
      name: "RavenTCG",
      host: "raventcg.pl",
      source: ShoperListing,
      feed_path: "/pokemon-tcg",
      max_pages: 3,
      shipping_from: Decimal.new("14.99"),
      free_shipping_from: Decimal.new("299"),
      pickup_city: nil
    },
    %Shop{
      key: "tcgheaven",
      name: "TCG Heaven",
      host: "tcgheaven.eu",
      source: ShoperListing,
      feed_path: "/pokemon-tcg",
      max_pages: 6,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("350"),
      pickup_city: nil
    },
    %Shop{
      key: "canislupus",
      name: "Canis Lupus",
      host: "www.canislupus.com.pl",
      source: SkyShop,
      feed_path: "/Pokemon-c713",
      max_pages: 14,
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: "Poznań",
      pickup_location: {52.3735, 16.9807}
    },
    %Shop{
      key: "chaosgames",
      name: "Chaos Games",
      host: "chaos-games.pl",
      source: SkyShop,
      feed_path: "/gry-karciane-kolekcjonerskie-tcg-pokemon",
      max_pages: 4,
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: Decimal.new("450"),
      pickup_city: "Piła",
      pickup_location: {53.1498, 16.7350}
    },
    %Shop{
      key: "japancollectibles",
      name: "Japan Collectibles",
      host: "japancollectibles.shop",
      source: SkyShop,
      feed_path: "/Karty-Pokemon",
      max_pages: 25,
      # Product page of a 190 zł item: InPost Paczkomat size A 14 zł. A 2 750 zł item
      # shows free delivery; the threshold between them is not published
      # (2026-11-25).
      shipping_from: Decimal.new("14"),
      free_shipping_from: nil,
      pickup_city: "Elbląg",
      pickup_location: {54.1590, 19.3949}
    },
    %Shop{
      key: "jaskiniatrolla",
      name: "Jaskinia Trolla",
      host: "jaskiniatrolla.pl",
      source: SkyShop,
      feed_path: "/Pokemon-c564",
      max_pages: 4,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("600"),
      pickup_city: nil
    },
    %Shop{
      key: "krakenshop",
      name: "KrakenShop",
      host: "krakenshop.pl",
      source: SkyShop,
      feed_path: "/karty-pokemon",
      max_pages: 2,
      shipping_from: Decimal.new("9.99"),
      free_shipping_from: Decimal.new("299"),
      pickup_city: nil
    },
    %Shop{
      key: "loficards",
      name: "LofiCards",
      host: "loficards.pl",
      source: SkyShop,
      feed_path: "/pokemon",
      max_pages: 16,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("399"),
      pickup_city: "Poznań",
      pickup_location: {52.3918, 16.8958}
    },
    %Shop{
      key: "planszon",
      name: "Planszon",
      host: "planszon.pl",
      source: SkyShop,
      feed_path: "/Pokemon-TCG-c32",
      max_pages: 5,
      shipping_from: Decimal.new("10.99"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: "Warszawa",
      pickup_location: {52.2606, 21.0426}
    },
    %Shop{
      key: "pokecentrum",
      # The shop's own notice: "PokeCentrum.pl to teraz DYBO.games!" The old
      # host refuses HTTPS and redirects plain HTTP to the new one.
      name: "DYBO.games",
      host: "dybo.games",
      source: SkyShop,
      feed_path: "/Angielskie-c30",
      max_pages: 4,
      shipping_from: Decimal.new("15"),
      free_shipping_from: Decimal.new("499"),
      pickup_city: nil
    },
    %Shop{
      key: "pokemoon",
      singles_categories: ["Single angielskie"],
      name: "PokeMoon",
      host: "pokemoon.pl",
      source: CeneoFeed,
      feed_path: @shoper_ceneo,
      max_pages: 1,
      shipping_from: Decimal.new("13.90"),
      free_shipping_from: Decimal.new("290"),
      pickup_city: "Warszawa"
    },
    %Shop{
      key: "letsgotry",
      name: "LetsGoTry",
      host: "letsgotry.pl",
      source: PrestaShop,
      listing_paths: ["/pl/37-angielskie", "/pl/33-japonskie"],
      # English singles only; "/pl/850-pokemon-tcg" lists Japanese ones too.
      singles_categories: ["/pl/777-pojedyncze-single"],
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    %Shop{
      key: "pokemonki",
      name: "Pokémonki",
      host: "pokemonki.pl",
      source: Pokemonki,
      # Not read (the set index decides); nil would disable singles.
      singles_categories: ["all"],
      max_pages: 40,
      shipping_from: Decimal.new("13.99"),
      free_shipping_from: Decimal.new("300"),
      pickup_city: nil
    },
    # Stragan Ogra's singles shop.
    %Shop{
      key: "kolekcjonerkart",
      name: "Kolekcjoner Kart",
      host: "kolekcjonerkart.pl",
      source: WooCommerce,
      singles_categories: ["19"],
      product_path: @produkt,
      # No sealed category; singles have their own page limit.
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Chrzanów",
      pickup_location: {50.1423, 19.4082}
    },
    # https://boosterbreak.pl/content/1-wysylka-i-zwroty (2026-12-03): "16 zł
    # Paczkomat InPost 24/7 0 zł przy zamówieniu od 500 zł". Listings of its
    # Pokémon categories (boosters, booster boxes, Elite Trainer Boxes,
    # collections, Japanese cards); `?page=N` is not in its robots.txt.
    %Shop{
      key: "boosterbreak",
      name: "BoosterBreak",
      host: "boosterbreak.pl",
      source: PrestaShop,
      listing_paths: [
        "/4-boostery-pokemon-tcg",
        "/5-booster-boxy-pokemon-tcg",
        "/10-elite-trainer-boxy-pokemon-tcg",
        "/11-zestawy-kolekcjonerskie-pokemon-tcg",
        "/215-japonskie-karty-pokemon"
      ],
      max_pages: 14,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("500"),
      pickup_city: nil
    },
    # https://skarbiec-krasnala.pl/pl/i/Czas-i-koszty-dostawy/4 (2026-12-03):
    # "Inpost Paczkomat® 16,00 zł ... Powyżej 400 zł dostawa do paczkomatu jest
    # gratis!". Its Pokémon category also lists another game's products
    # (Cyberpunk TCG) and "OUTLET" boxes.
    %Shop{
      key: "skarbieckrasnala",
      name: "Skarbiec Krasnala",
      host: "skarbiec-krasnala.pl",
      source: ShoperListing,
      feed_path: "/pl/c/Pokemon-TCG/40",
      mixed_listing: true,
      excluded_title_phrases: ["outlet"],
      max_pages: 4,
      shipping_from: Decimal.new("16"),
      free_shipping_from: Decimal.new("400"),
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "PL"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Poland of shops abroad, by shop key (`TcgCheap.Sealed.Shops`):
  in PLN, as the Polish pages show them in złoty: what the shop's cart asks
  in złoty where it quotes buyers in Poland in them, else converted at the NBP
  rate of the day its entry names (defaults, 6 November 2026: EUR 4.39, GBP
  5.26, SEK 0.40, CZK 0.18, DKK 0.59).
  """
  def deliveries do
    %{
      "bangerpack" => %{
        # To Poland €11.99, the dearest of its three rates by weight (a parcel
        # up to 4.7 kg; €10.49 up to 0.5 kg, €11.49 up to 2.7 kg), as the
        # shipping details of its product pages state (2026-12-09): the rates
        # lie €1.50 apart, so the dearest covers every single product.
        # Converted at that day's 4.4382 and rounded up; its FAQ names no free
        # delivery.
        shipping_from: Decimal.new("53.22"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart for buyers in Poland, in złoty (2026-11-16).
      "beamcardshop" => %{
        shipping_from: Decimal.new("135"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      # Its cart for buyers in Poland, in złoty (2026-11-16).
      "bescards" => %{
        shipping_from: Decimal.new("38"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      "bulbazard" => %{
        # Zásilkovna (Packeta) to Poland 149 Kč.
        shipping_from: Decimal.new("26.89"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "cardcosmos" => %{
        # €24.99, converted to PLN and rounded up.
        shipping_from: Decimal.new("110.14"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      "cardverse" => %{
        # 3 690 Ft in its cart to Warsaw, VAT included (2026-11-16), at the NBP
        # rate of 13 November 2026 (HUF 0.012053), rounded up.
        shipping_from: Decimal.new("44.48"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "chasedex" => %{
        # 99 SEK tracked letter to the EU, free from 799 SEK (319.60 zł, rounded
        # up so no order is shown with free delivery it does not get).
        shipping_from: Decimal.new("39.40"),
        free_shipping_from: Decimal.new("320"),
        currency: "PLN",
        price_currency: "EUR"
      },
      # Its cart for buyers in Poland, in złoty, for a single card (2026-11-16).
      "gemipulls" => %{
        shipping_from: Decimal.new("42"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      "godofcards" => %{
        # €8.38, converted to PLN and rounded up.
        shipping_from: Decimal.new("36.94"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      # Its cart for buyers in Poland, in złoty (2026-11-16).
      "pkmwinkel" => %{
        shipping_from: Decimal.new("90"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      # Its cart for buyers in Poland, in złoty (2026-11-16).
      "pokefamily" => %{
        shipping_from: Decimal.new("59"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      # https://pokelio.cz/moznosti-dopravy/ (2026-12-02): "Polsko (Packeta)
      # výdejní místo – 99 Kč" (169 Kč to an address), converted at the NBP
      # rate of 2026-12-01 (0.1829 zł per Kč). It states its free delivery for
      # Czechia only.
      "pokelio" => %{
        shipping_from: Decimal.new("18.11"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "pokemagic" => %{
        # €13.95 to Poland, also for an order of €270.
        shipping_from: Decimal.new("61.28"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "psydeck" => %{
        # €20, converted to PLN and rounded up. Its product pages name no
        # delivery price for Poland; they say €20 for each of the three
        # countries they name one for (2026-12-29).
        shipping_from: Decimal.new("88.53"),
        free_shipping_from: nil,
        currency: "PLN",
        price_currency: "PLN"
      },
      "rarecards" => %{
        # €7.95, free from €250.
        shipping_from: Decimal.new("34.92"),
        free_shipping_from: Decimal.new("1098"),
        currency: "PLN"
      },
      "tcgking" => %{
        # €10.95, free from €100. It charges euros in every country
        # (2026-12-23).
        shipping_from: Decimal.new("48.10"),
        free_shipping_from: Decimal.new("439"),
        currency: "PLN"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 2 (5 190 Ft) for orders
      # under 7 000 Ft, at the NBP rate of 25 November 2026 (HUF 0.011999), rounded up (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("62.28"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "tcgwebshop" => %{
        # 10 160 Ft in its cart to Warsaw, VAT included (2026-11-16), at the
        # NBP rate of 13 November 2026 (HUF 0.012053), rounded up.
        shipping_from: Decimal.new("122.46"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "unicorncards" => %{
        # £5.90 for any number of singles, duties paid (IOSS), free from £100.
        shipping_from: Decimal.new("31.05"),
        free_shipping_from: Decimal.new("526.30"),
        currency: "PLN"
      },
      # Its cart to Warsaw (2026-11-17): €34, converted at the NBP rate of 16
      # November 2026 (4.4048) and rounded up.
      "pokebros" => %{
        shipping_from: Decimal.new("149.77"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its delivery page (2026-11-25): €3.99 to Poland, free from €35
      # (153.65 zł, rounded up so no order is shown with free delivery it does
      # not get).
      "pressstart" => %{
        shipping_from: Decimal.new("17.52"),
        free_shipping_from: Decimal.new("154"),
        currency: "PLN"
      },
      # https://zycards.nl/verzending/ (2026-12-03): "Overige landen: € 15,-
      # (… Polen …)", converted at the NBP rate of 2026-12-02 (EUR 4.432); it
      # states no free delivery for Poland.
      "zycards" => %{
        shipping_from: Decimal.new("66.48"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://www.fyft.cz/cena-evropskeho-doruceni/ (2026-12-12): GLS courier
      # to an address, prices include VAT, by destination and weight; the
      # "do 5 kg" column, "Polsko 6,90 € …", the row a 1 kg parcel falls in. It
      # names no free delivery for Poland. Converted at the NBP rate of
      # 2026-12-11 (EUR 4.4788) and rounded up.
      "fyft" => %{
        shipping_from: Decimal.new("30.91"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://www.planetaher.cz/vse-o-nakupu/ (2026-12-12): one row for
      # "Polsko, Německo, Rakousko, Maďarsko, Slovinsko … GLS kurýr 260 Kč",
      # cash on delivery not possible; it names no free delivery for them.
      # Converted at the NBP rate of 2026-12-11 (CZK 0.1829) and rounded up.
      "planetaher" => %{
        shipping_from: Decimal.new("47.56"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Poland 3-6 15.06 € —", and the 99 €
      # free-delivery threshold it states for Slovenia and Croatia only.
      # Converted at the NBP rate of 2026-12-11 (EUR 4.4788) and rounded up.
      "tcgpark" => %{
        shipping_from: Decimal.new("67.46"),
        free_shipping_from: nil,
        currency: "PLN"
      }
    }
  end
end
