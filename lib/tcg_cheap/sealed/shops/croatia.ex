defmodule TcgCheap.Sealed.Shops.Croatia do
  @moduledoc """
  Shops in Croatia. Their listings and delivery terms were checked on the
  shops' public pages and anonymous Store API carts to a Zagreb address on
  2026-11-14, prices with VAT; unknown terms stay `nil`.
  """

  alias TcgCheap.Sealed.Shop
  alias TcgCheap.Sealed.ShopFeed.{RajZaIgrace, WooCommerce}

  @product ~r|\A/product/[a-z0-9]+(?:-[a-z0-9]+)*/\z|
  @proizvod ~r|\A/proizvod/[a-z0-9]+(?:-[a-z0-9]+)*/\z|

  @shops [
    %Shop{
      key: "pullz",
      name: "Pullz",
      host: "pullz.shop",
      source: WooCommerce,
      # Its sealed kinds; the German edition has a category of its own,
      # left out, and Japanese, Korean and Chinese products say so in
      # their titles.
      category: "87,88,89,90,93,95,96",
      sealed_categories: [
        "blister",
        "booster-box",
        "booster-pack",
        "collection-box",
        "deck-build-and-battle",
        "elite-trainer-box",
        "tin"
      ],
      product_path: ~r|\A/shop/[a-z0-9]+(?:-[a-z0-9]+)*/\z|,
      currency: "EUR",
      country: "HR",
      max_pages: 5,
      # BOX NOW parcel locker; free from an order between 98.98 € and
      # 99.98 € in the cart.
      shipping_from: Decimal.new("3.00"),
      free_shipping_from: Decimal.new("99"),
      pickup_city: nil
    },
    %Shop{
      key: "pokebros",
      name: "PokéBros",
      host: "pokebros.com.hr",
      source: WooCommerce,
      category: "92",
      product_path: @product,
      currency: "EUR",
      country: "HR",
      max_pages: 5,
      # By weight, quoted only at checkout.
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "dabas",
      name: "Dabas",
      host: "dabas.hr",
      source: WooCommerce,
      category: "372",
      product_path: @product,
      currency: "EUR",
      country: "HR",
      max_pages: 2,
      # Some islands pay extra and get no free delivery.
      shipping_from: Decimal.new("5"),
      free_shipping_from: Decimal.new("70"),
      pickup_city: "Zaprešić"
    },
    # Its Pokémon category (Store API, 2026-11-24). Its pages state no
    # delivery terms.
    %Shop{
      key: "igrackehrvatska",
      name: "Igračke Hrvatska",
      host: "igrackehrvatska.com",
      source: WooCommerce,
      category: "16",
      product_path: @product,
      currency: "EUR",
      country: "HR",
      max_pages: 3,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its Pokémon category (Store API 34, 2026-12-08: 11 products, one in
    # stock; the same products are filed again under 154 for its English
    # pages). Its delivery page states no price ("obračunavaju se prilikom
    # završetka narudžbe"), so it is unknown. Cloudflare fronts the shop.
    %Shop{
      key: "riplay",
      name: "Ri-Play",
      host: "ri-play.com",
      source: WooCommerce,
      category: "34",
      product_path: @proizvod,
      currency: "EUR",
      country: "HR",
      max_pages: 2,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    # Its Pokémon category (Store API 29, 2026-12-08: 33 products, all out of
    # stock; the stocked tiles its category page shows belong to other games).
    # The category also files portfolios and sticker sheets, which no catalogue
    # product matches. DPD 3,50 €, BOX NOW 2,50 €, free over 150 € ("Besplatna
    # dostava za kupovinu iznad 150,00 €"), pickup in its Zagreb shop. Its
    # Store API answers product links under /product/ or /proizvod/ (both
    # were seen within a day), so either is accepted.
    %Shop{
      key: "cartamagica",
      name: "Carta Magica",
      host: "cartamagica.hr",
      source: WooCommerce,
      category: "29",
      product_path: ~r{\A/(?:product|proizvod)/[a-z0-9]+(?:-[a-z0-9]+)*/\z},
      currency: "EUR",
      country: "HR",
      max_pages: 2,
      shipping_from: Decimal.new("2.50"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: "Zagreb"
    },
    # Its Pokémon category (one page of 10 products, 2026-12-09) lists booster
    # packs, a poster collection, an elite trainer box and a bundle next to
    # sleeves, a playmat, binders, albums and a deck box. The reader's own
    # sealed-title test keeps the playmat and the binders out; the sleeves
    # ("Deck Protector ... omoti za kartice"), the albums and the deck box say
    # a sealed word, so they are excluded by phrase. A bundle titled only
    # "Mega Evolucija" is not read, its title naming no kind of product.
    # Its terms https://www.rajzaigracke.hr/poslovni-uvjeti-a3 (2026-12-09)
    # state no delivery price ("Troškove prijevoza robe razlikujemo prema
    # odabranom načinu"); the seller they name is a Slovak company (Raj Toys
    # s.r.o., Senec) running this Croatian storefront. Cloudflare fronts it.
    %Shop{
      key: "rajzaigracke",
      name: "Rajzaigracke.hr",
      host: "www.rajzaigracke.hr",
      source: RajZaIgrace,
      feed_path: "/pokemon-c23238",
      excluded_title_phrases: ["deck protector", "omoti", "album", "deck box"],
      currency: "EUR",
      country: "HR",
      max_pages: 1,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "HR"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Croatia of shops abroad, by shop key: the cheapest rate each
  shop publishes for one sealed product to Croatia, VAT included, either a
  quote of its own anonymous cart for Zagreb or a rate from the delivery table
  its page publishes, as each entry's comment names its source and date.
  Bescards quoted in złoty.
  Shops whose carts offer no delivery to Croatia (TCGbolt, CobraCard, Geek
  Empire, Holo Zone, Myth Games), or whose price for it is unknown (Card
  Empire, RJ Mods), are not here.
  """
  def deliveries do
    %{
      # Its cart for buyers in Croatia (2026-11-16).
      "beamcardshop" => %{
        shipping_from: Decimal.new("29.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "bescards" => %{
        shipping_from: Decimal.new("38"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      "cardcosmos" => %{
        shipping_from: Decimal.new("24.99"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "cardverse" => %{
        shipping_from: Decimal.new("3750"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      "godofcards" => %{
        shipping_from: Decimal.new("11.90"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      "pkmwinkel" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      "pokefamily" => %{
        shipping_from: Decimal.new("12.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25), its table
      # of countries: the rate for orders up to €35; a middle band up to €200
      # costs less and is not recorded, free above €200.
      "pressstart" => %{
        shipping_from: Decimal.new("6.99"),
        free_shipping_from: Decimal.new("200"),
        currency: "EUR"
      },
      "psydeck" => %{
        shipping_from: Decimal.new("20"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
      # Its delivery page's table of countries (2026-11-16): free from €300.
      "rarecards" => %{
        shipping_from: Decimal.new("9.95"),
        free_shipping_from: Decimal.new("300"),
        currency: "EUR"
      },
      # Its delivery page (2026-11-16): free from €100.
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
      "tcgwebshop" => %{
        shipping_from: Decimal.new("10160"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Zagreb (2026-11-17), as the cart totals it.
      "pokemagic" => %{
        shipping_from: Decimal.new("39.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://kartonada.pl/dostawa/ (2026-12-12): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (42,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("47.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Zagreb (2026-11-17): DPD 41.46 zł and 23% VAT.
      "paladynat" => %{
        shipping_from: Decimal.new("51"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://rgfk.pl/content/1-koszty-dostawy: DHL (2026-11-17).
      "rgfk" => %{
        shipping_from: Decimal.new("32"),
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
      # https://bangerpack.com/sidor/terms-and-conditions (2026-12-12): the
      # shipping conditions its product pages' JSON-LD carries, by destination
      # and weight, as its shop in Helsingborg sells in euros. Croatia: €12.49
      # up to 0.5 kg, €13.49 up to 2.7 kg, the row a 1 kg parcel falls in, and
      # €14.49 up to 4.7 kg; none comes with free delivery.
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
      # "do 5 kg" column, "Chorvatsko 8,90 € …", the row a 1 kg parcel falls
      # in. It names no free delivery for Croatia.
      "fyft" => %{
        shipping_from: Decimal.new("8.90"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Croatia 1-3 2.38 € 99€", free from 99 €.
      "tcgpark" => %{
        shipping_from: Decimal.new("2.38"),
        free_shipping_from: Decimal.new("99"),
        currency: "EUR"
      }
    }
  end
end
