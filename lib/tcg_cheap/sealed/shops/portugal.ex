defmodule TcgCheap.Sealed.Shops.Portugal do
  @moduledoc """
  Shops in Portugal. Their public listings, robots.txt and published delivery
  terms were checked on 2026-11-15 and 2026-11-16. Delivery is for mainland
  Portugal where a shop says so; an unknown price stays `nil`.
  """

  alias TcgCheap.Sealed.Shop

  alias TcgCheap.Sealed.ShopFeed.{
    Jumpseller,
    Masterpacks,
    PrestaShop,
    Shopify,
    TriplaceCards,
    WooCommerce
  }

  @product ~r/\A\/produto\/[a-z0-9]+(?:-[a-z0-9]+)*\/\z/

  @shops [
    %Shop{
      key: "lotusvalley",
      name: "Lotus Valley",
      host: "lotusvalley.pt",
      source: WooCommerce,
      # The Pokémon category also contains a few miscatalogued products of
      # other games; those cannot match the Pokémon catalogue.
      category: "59",
      product_path: @product,
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      # GLS, free to mainland Portugal from this order value.
      shipping_from: Decimal.new("5"),
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    %Shop{
      key: "mercadiagames",
      name: "Mercadia Games",
      host: "mercadiagames.pt",
      source: WooCommerce,
      category: "69",
      product_path: @product,
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("150"),
      pickup_city: "Lisboa"
    },
    %Shop{
      key: "tcghaven",
      name: "TCG Haven",
      host: "www.tcghaven.pt",
      source: Jumpseller,
      # Only the English-edition listings; JP, KR and CH have their own.
      listing_paths: [
        "/pokemon-en/por-categoria/booster-boxes",
        "/pokemon-en/por-categoria/booster-packs",
        "/pokemon-en/por-categoria/boxes-sets",
        "/pokemon-en/por-categoria/elite-trainer-boxes"
      ],
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("100"),
      pickup_city: nil
    },
    %Shop{
      key: "playerspot",
      name: "Playerspot",
      host: "www.playerspot.pt",
      source: Jumpseller,
      listing_paths: ["/trading-card-games/pokemon-tcg"],
      mixed_listing: true,
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Barreiro"
    },
    %Shop{
      key: "triplacegames",
      name: "Triplace Games",
      host: "www.triplacegames.com",
      source: Jumpseller,
      listing_paths: ["/pokemon"],
      mixed_listing: true,
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: "Setúbal"
    },
    %Shop{
      key: "mytcgacademia",
      name: "MyTCG Academia",
      host: "www.mytcgacademia.com",
      source: Jumpseller,
      listing_paths: [
        "/tcg/pokemon/boosters",
        "/tcg/pokemon/boxs",
        "/tcg/pokemon/binder-collection"
      ],
      mixed_listing: true,
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    # Its three listings hold only Pokémon products; the Japanese boosters have
    # a listing of their own.
    # https://www.rorizlair.com/metodos-e-despesas-de-envios (2026-12-02): "Envio
    # gratuito para Portugal Continental em compras superiores a 150€"; the
    # cost under it "será calculado na finalização da compra".
    %Shop{
      key: "rorizlair",
      name: "Roriz Lair",
      host: "www.rorizlair.com",
      source: Jumpseller,
      listing_paths: ["/booster-boxes", "/booster", "/booster-japoneses"],
      currency: "EUR",
      country: "PT",
      max_pages: 5,
      shipping_from: nil,
      free_shipping_from: Decimal.new("150"),
      pickup_city: nil
    },
    # https://diver.pt/pt/content/1-entregas-e-envios (2026-12-02): "Portugal
    # Continental Envio Expresso — 4,50€". Its Pokémon category also lists
    # portfolios, deck boxes and protection, which carry no sealed title.
    %Shop{
      key: "diver",
      name: "Diver",
      host: "diver.pt",
      source: PrestaShop,
      listing_paths: ["/pt/17-pokemon"],
      excluded_title_phrases: ["protection", "deck box", "portfolio", "flip box"],
      currency: "EUR",
      country: "PT",
      max_pages: 4,
      shipping_from: Decimal.new("4.50"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    # https://papelinho.pt/pagina/portes-de-envio (2026-12-02): "Portes fixos de
    # 4,95 € (IVA incluído) para Portugal continental. PORTES GRÁTIS em
    # encomendas de valor igual ou superior a 40,00 €"; abroad "sob consulta".
    # Its Pokémon brand page also lists card albums. A product with variants
    # links to its default one with a fragment, which an earlier read rejected:
    # the figure collection was then its only sealed product in stock.
    %Shop{
      key: "papelinho",
      name: "Papelinho",
      host: "papelinho.pt",
      source: PrestaShop,
      listing_paths: ["/marca/pokemon-tcg"],
      excluded_title_phrases: ["album", "portefolio"],
      currency: "EUR",
      country: "PT",
      max_pages: 3,
      shipping_from: Decimal.new("4.95"),
      free_shipping_from: Decimal.new("40"),
      pickup_city: nil
    },
    %Shop{
      key: "ptmerch",
      name: "PTMERCH",
      host: "ptmerch.com",
      source: PrestaShop,
      # The Pokémon categories by kind of product, and its pre-orders; the
      # parent category "Pokémon" lists nothing itself.
      listing_paths: [
        "/pt/3628-pokemon-preorder",
        "/pt/3398-tins-pokemon-",
        "/pt/3399-box-sets-pokemon-",
        "/pt/3400-decks-pokemon-",
        "/pt/3905-blisters-pokemon-",
        "/pt/3906-elite-trainer-boxes-pokemon",
        "/pt/3907-booster-boxes-pokemon",
        "/pt/3908-boosters-pokemon",
        "/pt/3806-special-edition-pokemon"
      ],
      currency: "EUR",
      country: "PT",
      max_pages: 3,
      # Its terms (2026-11-24): CTT and NACEX, a price by weight shown only at
      # checkout.
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pressstart",
      name: "Press Start",
      host: "www.pressstart.pt",
      source: PrestaShop,
      listing_paths: ["/pt/pokemon-tcg/"],
      currency: "EUR",
      country: "PT",
      # 6 listing pages in November 2026.
      max_pages: 8,
      # https://www.pressstart.pt/pt/content/entregas.html (2026-11-25): €3 below
      # €20, free from €20 for Portugal and Spain.
      shipping_from: Decimal.new("3"),
      free_shipping_from: Decimal.new("20"),
      pickup_city: nil
    },
    %Shop{
      key: "duocollectibles",
      name: "Duo Collectibles",
      host: "duocollectibles.com",
      source: Shopify,
      mixed_listing: false,
      excluded_markers: [
        "LEGO",
        "funko",
        "Lorcana",
        "One Piece",
        "One Piece Inglês",
        "One Piece Japonês",
        "MTG",
        "Magic The Gathering",
        "Dragon Ball",
        "Dragon Ball Inglês",
        "riftbound",
        "riftbound inglês",
        "riftbound chinês",
        "Radiance riftbound",
        "acessórios",
        "proteção",
        "proteções",
        "singles"
      ],
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "templarsarena",
      name: "Templars Arena",
      host: "templarsarena.com",
      source: Shopify,
      excluded_markers: [
        "Funko",
        "Ultra PRO",
        "Ultra Pro",
        "Sleeves",
        "Playmat",
        "Vinyl Figure",
        "Plush",
        "Plush Blindbox",
        "Acrylic Display Case",
        "The Acrylic Box",
        "Jazwares",
        "Ravensburger"
      ],
      currency: "EUR",
      country: "PT",
      max_pages: 15,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "pokelotas",
      name: "Pokelotas",
      host: "pokelotas.com",
      source: Shopify,
      excluded_markers: [
        "Singles",
        "Slab",
        "Acessórios",
        "Funko",
        "One Piece",
        "Magic",
        "Lorcana",
        "Sleeves",
        "TopLoaders",
        "Palworld",
        "gundam",
        "naruto",
        "merch",
        "Suporte"
      ],
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      shipping_from: Decimal.new("6"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "brokards",
      name: "Brokards",
      host: "brokards.com",
      source: Shopify,
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      shipping_from: Decimal.new("3.50"),
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "geekhaven",
      name: "Geek Haven",
      host: "geekhaven.pt",
      source: Shopify,
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      shipping_from: nil,
      free_shipping_from: nil,
      pickup_city: nil
    },
    %Shop{
      key: "psydeck",
      name: "Psydeck",
      host: "psydeck.com",
      source: Shopify,
      # PSA is the vendor of its graded cards; "danificado" marks damaged products.
      excluded_markers: ["PSA", "danificado"],
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      # CTT and DPD pick-up points; free from the shop's banner threshold.
      shipping_from: Decimal.new("3.99"),
      free_shipping_from: Decimal.new("120"),
      pickup_city: nil
    },
    # Its Pokémon category is read from its own listing, which holds only
    # Pokémon products, of several editions named in their titles. The path
    # asks for name order; since the December 2026 redesign the shop answers
    # newest first.
    # https://masterpacks.pt/pagina.php?slug=envios&lang=pt and the product
    # pages' JSON-LD (2026-12-07): CTT and DPD to mainland Portugal, 3.90 €
    # ("Portugal Continental - portes normais", orders up to 249.99 €), free
    # from 250 € as its banner says. It also takes pickups at its store in
    # Forte da Casa (Rua 25 de Abril nr38, 2625-487 Forte da Casa); the place
    # is the street's (OpenStreetMap, 2026-12-07).
    %Shop{
      key: "masterpacks",
      name: "Masterpacks",
      host: "masterpacks.pt",
      source: Masterpacks,
      feed_path: "/pt/categoria/trading-card-games/pokemon-tcg?ordem=nome",
      currency: "EUR",
      country: "PT",
      # 177 products, 32 a page (6 pages), in December 2026.
      max_pages: 12,
      shipping_from: Decimal.new("3.90"),
      free_shipping_from: Decimal.new("250"),
      pickup_city: "Forte da Casa",
      pickup_location: {38.8736, -9.0576}
    },
    # A toy shop: its Pokémon page lists figures, plush and stationery beside
    # the cards, so the title must name a sealed product and none of the toys
    # whose names share its words ("Battle Figure Set", "Sticker Kit").
    # https://cubosluminosos.pt/metodos-de-envio (2026-12-28): "CTT Correio
    # Registado … Portugal Continental 6,99 €", the same to the Azores and
    # Madeira, free from 49,99 € to mainland Portugal, Porto Santo and the
    # Azores; "Click & Collect Grátis" at its two stores in Funchal.
    %Shop{
      key: "cubosluminosos",
      name: "Cubos Luminosos",
      host: "cubosluminosos.pt",
      source: Jumpseller,
      listing_paths: ["/personagens/pokemon"],
      mixed_listing: true,
      excluded_title_phrases: [
        "battle figure",
        "pokemon select",
        "clip n go",
        "carry case",
        "crayola",
        "color & sticker"
      ],
      currency: "EUR",
      country: "PT",
      # 5 listing pages in December 2026.
      max_pages: 10,
      shipping_from: Decimal.new("6.99"),
      free_shipping_from: Decimal.new("49.99"),
      pickup_city: "Funchal"
    },
    # Plush toys, bags and stationery carry no sealed title. Its "Duelo de
    # Boosters" and "Pack de 30 Boosters" are lots of mixed packs, its "Par de
    # Decks" two decks taken out of their box, and "Pequeno dano" marks a
    # damaged box.
    # https://madeofcards.com (2026-12-28): "Portugal Continental: portes de
    # 4,90 € em encomendas inferiores a 20 €; 3,90 € de 20 € a 119,99 €; 2,49 €
    # de 120 € a 239,99 €; envio gratuito a partir de 240 €"; the rate of the
    # smallest order is recorded. It delivers to no other country and has no
    # store.
    %Shop{
      key: "madeofcards",
      name: "Made of Cards",
      host: "madeofcards.com",
      source: Shopify,
      excluded_markers: ["Singles Pokémon", "Mystery Boxes"],
      excluded_title_phrases: ["duelo de boosters", "pack de", "par de decks", "pequeno dano"],
      currency: "EUR",
      country: "PT",
      max_pages: 10,
      shipping_from: Decimal.new("4.90"),
      free_shipping_from: Decimal.new("240"),
      pickup_city: nil
    },
    # The site for single cards of Triplace Games, a store in Setúbal.
    # https://triplacecards.com/envios-e-devolucoes (2026-12-31): "Correio Azul
    # até 25.00 € 1.30 €", a tracked parcel from 4,40 € up to 125 €; no free
    # delivery is named; "Recolha em loja Sem custo".
    %Shop{
      key: "triplacecards",
      name: "Triplace Cards",
      host: "triplacecards.com",
      source: TriplaceCards,
      singles_categories: ["/pokemon"],
      singles_only: true,
      currency: "EUR",
      country: "PT",
      # For each print's listing: 36 pages without foil and 12 with, in
      # December 2026.
      max_pages: 60,
      shipping_from: Decimal.new("1.30"),
      free_shipping_from: nil,
      pickup_city: "Setúbal"
    }
  ]

  @doc "The ISO code of the country these shops are in."
  def country, do: "PT"

  @doc "The shops, in the order they are fetched and listed."
  @spec all() :: [Shop.t()]
  def all, do: @shops

  @doc """
  Deliveries to Portugal of shops abroad, by shop key: the cheapest rate each
  shop publishes for one sealed product to Portugal, VAT included, either a
  quote of its own anonymous cart for a Lisbon address with the Portugal market
  selected or a rate from the delivery table its page publishes, in that
  delivery's currency (Empik prices Portugal in złoty), as each entry's comment
  names its source and date. A shop whose cart offers no delivery to Portugal
  is not here.
  """
  def deliveries do
    %{
      "beamcardshop" => %{
        shipping_from: Decimal.new("29.95"),
        free_shipping_from: nil,
        currency: "EUR",
        price_currency: "EUR"
      },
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
      "rarecards" => %{
        shipping_from: Decimal.new("9.95"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      "tcgking" => %{
        shipping_from: Decimal.new("10.95"),
        free_shipping_from: Decimal.new("100"),
        currency: "EUR"
      },
      # https://reflexshop.hu/szallitasi-informaciok: GLS home delivery, zone 4 for orders under 7 000 Ft;
      # the rate falls with the order value, and the page names no free delivery (2026-11-26).
      "reflexshop" => %{
        shipping_from: Decimal.new("7190"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Lisbon (2026-11-17): 8,000 Ft and 27% VAT.
      "tcgwebshop" => %{
        shipping_from: Decimal.new("10160"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # Its cart to Lisbon (2026-11-17): 3,000 Ft and 23% VAT.
      "cardverse" => %{
        shipping_from: Decimal.new("3690"),
        free_shipping_from: nil,
        currency: "HUF"
      },
      # https://kartonada.pl/dostawa/ (2026-12-09): DPD Classic by weight, gross;
      # the 1–3 kg rate, which a single boxed product falls in (47,99 zł up to
      # 1 kg; the next rate starts at 3 kg).
      "kartonada" => %{
        shipping_from: Decimal.new("52.99"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # Its cart to Lisbon (2026-11-17): InPost International parcel locker 36.59
      # zł and 23% VAT; DPD to an address is 49.50 zł.
      "paladynat" => %{
        shipping_from: Decimal.new("45.01"),
        free_shipping_from: nil,
        currency: "PLN"
      },
      # https://rgfk.pl/content/1-koszty-dostawy: DHL (2026-11-17).
      "rgfk" => %{
        shipping_from: Decimal.new("36"),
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
      # and weight, as its shop in Helsingborg sells in euros. Portugal: €13.49
      # up to 0.5 kg, €13.99 up to 2.7 kg, the row a 1 kg parcel falls in, and
      # €15.99 up to 4.7 kg; none comes with free delivery.
      "bangerpack" => %{
        shipping_from: Decimal.new("13.99"),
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
      # "do 5 kg" column, "Portugalsko 11,90 € …", the row a 1 kg parcel falls
      # in. It names no free delivery for Portugal.
      "fyft" => %{
        shipping_from: Decimal.new("11.90"),
        free_shipping_from: nil,
        currency: "EUR"
      },
      # https://www.tcgpark.com/delivery-information (2026-12-12): a flat rate
      # per country, taxes included; "Portugal 3-5 24.00 € —", and the 99 €
      # free-delivery threshold it states for Slovenia and Croatia only.
      "tcgpark" => %{
        shipping_from: Decimal.new("24.00"),
        free_shipping_from: nil,
        currency: "EUR"
      }
    }
  end
end
