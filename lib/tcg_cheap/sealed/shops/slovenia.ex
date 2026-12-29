defmodule TcgCheap.Sealed.Shops.Slovenia do
  @moduledoc """
  Shops in Slovenia. Their public listings and published delivery terms were
  checked on 2026-11-15; unknown terms stay `nil`. The Shopify shops' whole
  public product lists were checked on 2026-11-19. Igabiba answers signed
  requests with 500 and its catalogue holds over 20,000 products, so it is not read.
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.{Igraj, RajZaIgrace, Shopify, TcgPark, WooCommerce, ZberiVse}

  @shops [
    %Shop{
      key: "zberivse",
      name: "Zberi vse",
      host: "www.zberivse.si",
      source: ZberiVse,
      currency: "EUR",
      country: "SI",
      max_pages: 1,
      # Tracked delivery by product weight, published in the shop's settings.
      shipping_from: Decimal.new("3.90"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcgpark",
      name: "TCG Park",
      host: "www.tcgpark.com",
      source: TcgPark,
      feed_path: "/si/kategorija/pokemon-karte",
      currency: "EUR",
      country: "SI",
      max_pages: 60,
      shipping_from: Decimal.new("2.38"),
      free_shipping_from: Decimal.new("99"),
      pickup_city: "Ljubljana"
    },
    %Shop{
      key: "rajzaigrace",
      name: "Raj za igrače",
      host: "www.rajzaigrace.si",
      source: RajZaIgrace,
      feed_path: "/pokemon-c23238",
      currency: "EUR",
      country: "SI",
      max_pages: 1,
      # Parcel point or locker; home delivery is €5.99.
      shipping_from: Decimal.new("4.99"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "okamicards",
      name: "Okami Cards",
      host: "okami-cards.com",
      source: WooCommerce,
      category: "75",
      product_path: ~r/\A\/products\/[a-z0-9]+(?:-[a-z0-9]+)*\/\z/,
      currency: "EUR",
      country: "SI",
      max_pages: 2,
      # GLS or its parcel locker, €4 and 22% VAT as its cart totals it
      # (2026-12-24); its terms name free delivery over €350.
      shipping_from: Decimal.new("4.88"),
      free_shipping_from: Decimal.new("350"),
      pickup_city: "Maribor"
    },
    %Shop{
      key: "pokybox",
      name: "Poky Box",
      host: "pokybox.com",
      source: Shopify,
      path_prefix: "/en-si",
      # Its English products also list other editions, mystery boxes and accessories.
      excluded_phrases: ["italian", "japanese", "chinese", "mystery box", "ultra pro"],
      currency: "EUR",
      country: "SI",
      max_pages: 7,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokepower",
      name: "PokePower",
      host: "poke-power.eu",
      source: Shopify,
      excluded_phrases: ["acrylic", "ultra pro"],
      currency: "EUR",
      country: "SI",
      max_pages: 3,
      shipping_from: nil,
      # The shop's banner offers free delivery on orders over €100.
      free_shipping_from: Decimal.new("100"),
      pickup_city: nil
    },
    %Shop{
      key: "pokecarta",
      name: "PokéCARTA",
      host: "pokecarta.com",
      source: Shopify,
      # The whole list also carries other editions, cases and stationery.
      excluded_phrases: [
        "chinese",
        "japanese",
        "korean",
        "german",
        "cn",
        "jp",
        "kn",
        "de",
        "acryl case",
        "ultra pro"
      ],
      currency: "EUR",
      country: "SI",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "tcgstar",
      name: "TCG STAR",
      host: "tcgstar.eu",
      source: Shopify,
      currency: "EUR",
      country: "SI",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://www.igraj.si/pages/pogoji-poslovanja (2026-12-28): "Stroški dostave
    # preko paketne službe znašajo 4,90 € in so enotni za celo Slovenijo.
    # POŠTNINA JE BREZPLAČNA PRI NAROČILIH NAD 100€"; it names no price for a
    # delivery abroad. Orders are picked up at its warehouse in Škofljica.
    %Shop{
      key: "igraj",
      name: "igraj.si",
      host: "www.igraj.si",
      source: Igraj,
      feed_path: "/t/kategorije/zbirateljske-karte/pokemon",
      # Several products sold together: the four World Championship decks, the
      # five Lumiose City tins, and a blister's two artworks ("DOUBLE PACK": "2 X
      # SCARLET AND VIOLET 3-PACK BLISTER"; "3 pack DUAL Blister").
      excluded_title_phrases: ["set of", "mini tin set", "double pack", "dual blister"],
      currency: "EUR",
      country: "SI",
      max_pages: 8,
      shipping_from: Decimal.new("4.90"),
      free_shipping_from: Decimal.new("100"),
      pickup_city: "Škofljica"
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "SI"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Slovenia of shops abroad, by shop key: the cheapest rate each
  shop's own anonymous cart quoted for one sealed product to a Ljubljana
  postcode on 2026-11-16, VAT included (a WooCommerce cart's shipping tax
  added), or what its delivery page says. Beamcardshop's cart offers no
  delivery to Slovenia.
  """
  def deliveries do
    %{
      # https://dabas.hr/placanje-dostava/ and its cart: a fixed €9; the €70
      # free-delivery threshold applies only within Croatia.
      "dabas" => %{shipping_from: Decimal.new("9"), free_shipping_from: nil, currency: "EUR"},
      "bescards" => %{
        shipping_from: Decimal.new("8.38"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      "cardcosmos" => %{
        shipping_from: Decimal.new("24.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # 3,000 Ft and 22% VAT.
      "cardverse" => %{
        shipping_from: Decimal.new("3660"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart for buyers in Slovenia (2026-11-16), in kroner.
      "gemipulls" => %{
        shipping_from: Decimal.new("229"),
        free_shipping_from: nil,
        currency: "DKK",
        price_currency: "EUR"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("10.90"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "pkmwinkel" => %{shipping_from: Decimal.new("20"), free_shipping_from: nil, currency: "EUR"},
      # Quoted by weight; €18 for a Build & Battle Box, the lightest product in stock.
      "pokebros" => %{shipping_from: Decimal.new("18"), free_shipping_from: nil, currency: "EUR"},
      "pokefamily" => %{
        shipping_from: Decimal.new("12.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; a middle band up to €200
      # costs less and is not recorded, free above €200.
      "pressstart" => %{
        shipping_from: Decimal.new("7.99"),
        free_shipping_from: Decimal.new("200"),
        currency: "EUR"
      },
      # Its product pages (2026-12-27): "Shipping to Slovenia: €20 Tracked. You see
      # the final cost at checkout, before you pay."
      "psydeck" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # GLS to an address: €6.80 and 25% VAT.
      "pullz" => %{shipping_from: Decimal.new("8.50"), free_shipping_from: nil, currency: "EUR"},
      # Its delivery page's table of countries.
      "rarecards" => %{
        shipping_from: Decimal.new("9.95"),
        free_shipping_from: Decimal.new("300"),
        currency: "EUR"
      },
      # Its delivery page: a flat €10.95, free from €100 to every destination it lists.
      "tcgking" => %{
        shipping_from: Decimal.new("10.95"),
        free_shipping_from: Decimal.new("100"),
        currency: "EUR"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 1 for orders under 7 000 Ft;
      # the rate falls with the order value, and the page names no free delivery (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("4090"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # 8,000 Ft and 27% VAT.
      "tcgwebshop" => %{
        shipping_from: Decimal.new("10160"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Ljubljana (2026-11-17), as the cart totals it.
      "pokemagic" => %{
        shipping_from: Decimal.new("29.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (34,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("42.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Ljubljana (2026-11-17): DPD 41.46 zł and 23% VAT.
      "paladynat" => %{
        shipping_from: Decimal.new("51"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://rgfk.pl/content/1-koszty-dostawy: DHL (2026-11-17).
      "rgfk" => %{
        shipping_from: Decimal.new("35"),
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
      # and weight, as its shop in Helsingborg sells in euros. Slovenia: €14.49
      # up to 0.5 kg, €14.99 up to 2.7 kg, the row a 1 kg parcel falls in, and
      # €15.49 up to 4.7 kg; none comes with free delivery.
      "bangerpack" => %{
        shipping_from: Decimal.new("14.99"),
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
      # "do 5 kg" column, "Slovinsko 8,90 € …", the row a 1 kg parcel falls in.
      # It names no free delivery for Slovenia.
      "fyft" => %{
        shipping_from: Decimal.new("8.90"),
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
      }
    }
  end
end
