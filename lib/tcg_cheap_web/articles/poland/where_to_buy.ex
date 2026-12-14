defmodule TcgCheapWeb.Articles.Poland.WhereToBuy do
  @moduledoc """
  Poland's "Gdzie kupić karty Pokémon w Polsce?": the six places a buyer can buy
  in, the shops the guide reads for the Polish market, which of them have
  Pokémon products in stock today, what they charge for delivery, where single
  cards come from, and which shops abroad deliver to Poland.

  Every figure is today's, from the guide's own reads for the region's market:
  `TcgCheapWeb.Article.Rows.where_to_buy/2` (the shops at home and abroad),
  `TcgCheapWeb.Article.Rows.booster_prices/1` (the newest set's products and
  their price per booster), `TcgCheapWeb.Article.Rows.newest_chase/1` (one card
  and the packs that hold it) and `TcgCheapWeb.Article.Rows.retail_deals/1` (the
  chains' leaflet prices). Nothing comes from a shop's marketing page or a
  price list.

  Polish articles are not listed in the region's menus
  (`TcgCheap.Countries.Poland.region/0`): this one is reachable at its slug, in
  the language notice and in the sitemap, while the home page keeps the three
  guides it always had.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @description "Sklepy z kartami, Allegro, sieci, ligi, Cardmarket i sklepy w UE — co daje " <>
                 "każde z nich, jak sprawdzić sprzedawcę, cenę z dostawą i zwrot w 14 dni."

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "gdzie-kupic-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie kupić karty Pokémon w Polsce? Sklepy, dostawa i zwrot"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{
      today: rows.today,
      region: region,
      rows: rows,
      prices: Rows.booster_prices(region),
      chase: Rows.newest_chase(region),
      retail: Rows.retail_deals(region),
      premiere: premiere(region),
      paths: %{
        cardmarket: Paths.page_path(region, {:article, :cardmarket_guarantee}),
        abroad: Paths.page_path(region, {:article, :buying_abroad}),
        boosters: Paths.page_path(region, {:article, :booster_prices}),
        shops: Paths.page_path(region, :shops)
      }
    }
  end

  # The day the newest priced set comes out, read from its English set: the
  # page dates a pre-order from it. nil when neither the set nor its date is
  # in the catalogue, and the step then says the date is not known.
  defp premiere(region) do
    with %{product: product} <- newest_booster(region),
         id when is_integer(id) <- product.cardmarket_expansion_id,
         [%{released_on: %Date{} = date} | _] <- Cards.list_english_sets_of_expansion!(id) do
      date
    else
      _none -> nil
    end
  end

  defp newest_booster(region) do
    region.market |> BoosterGuide.guide() |> Map.get(:boosters, []) |> List.first()
  end

  @impl true
  def blocks(data) do
    rows = data.rows

    [
      {:intro, %{lead: lead(rows), chips: chips(rows), opening: opening(data.prices)}},
      places_section(data),
      stock_section(rows, data.paths),
      chase_section(data.chase, data.paths, data.prices),
      offer_section(rows),
      unknown_shop_section(),
      return_section(),
      preorder_section(data),
      {:sources, sources(),
       %{summary: "Źródła (#{length(sources())}) · czytane #{sources_read()}"}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer the first screen carries, in the draft's own words, and the four
  # figures under it.
  defp lead(%{cheapest: nil, domestic: 0}) do
    "Dziś nie mamy w ofercie żadnego polskiego sklepu; niżej kanały zakupu " <>
      "i to, co każdy z nich ci daje."
  end

  defp lead(%{cheapest: nil} = rows) do
    "Dziś żaden z #{Format.number(rows.domestic)} polskich sklepów nie ma produktów na " <>
      "stanie; niżej kanały zakupu i to, co każdy z nich ci daje."
  end

  defp lead(_rows) do
    "Wybierz kanał, potem sprawdź sprzedawcę, cenę z dostawą i termin — każde z sześciu " <>
      "miejsc inaczej cię chroni."
  end

  defp chips(rows) do
    [
      stock_chip(rows),
      simple_chip("Dostawa od", rows.delivery_from, "u polskich sklepów z produktami"),
      simple_chip("Darmowa dostawa od", rows.free_from, "najniższy próg sklepów z produktami")
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp stock_chip(%{domestic: 0}), do: nil
  defp stock_chip(%{stocked: 0}), do: nil

  defp stock_chip(rows) do
    %{
      label: "Sklepy z produktami",
      value:
        case rows.domestic do
          1 -> "1"
          _many -> "#{Format.number(rows.stocked)} z #{Format.number(rows.domestic)}"
        end,
      caption: if(rows.domestic == 1, do: "jedyny polski sklep", else: "polskich sklepów"),
      detail: nil
    }
  end

  defp simple_chip(_label, nil, _caption), do: nil

  defp simple_chip(label, %Decimal{} = value, caption) do
    %{label: label, value: Format.price(value), caption: caption, detail: nil}
  end

  defp basis_note(%{basis: :abroad}), do: "z dostawą do Polski"
  defp basis_note(_domestic), do: "bez dostawy"

  # The opening figure: the newest set's products from the cheapest booster to
  # the booster box, with their own packaging photos and today's prices. The
  # draft drew the same table on the site; the page shows the products
  # themselves instead of a screenshot of another page.
  defp opening(%{tiles: []}) do
    [{:p, "Dziś nie mamy w ofercie żadnego produktu najnowszego setu."}]
  end

  defp opening(%{tiles: tiles, newest: newest}) do
    [
      {:products, Enum.map(tiles, &product_tile/1)},
      {:caption,
       "Najniższe ceny produktów najnowszego setu#{if newest, do: " (#{newest})", else: ""} — " <>
         "od boostera po box; cena sklepu z zagranicy zawiera dostawę do Polski."}
    ]
  end

  # The shop whose offer is the cheapest, so a tile says where its price is
  # from; a product no shop sells yet says what its price is instead.
  defp product_tile(tile) do
    Map.merge(tile.photo, %{
      name: tile.name,
      price: Format.price(tile.price),
      note: tile.shop || basis_note(tile),
      path: tile.path
    })
  end

  # 1. The six places as one row each, the protection in bold, then the league
  # they include.
  defp places_section(data) do
    [
      {:h2, "Sześć miejsc, sześć różnych zakupów"},
      {:compare_list, %{rows: place_rows()}},
      {:p,
       "Cardmarket i zakupy za granicą opisujemy osobno: " <>
         ArticleText.link("Cardmarket: co chroni kupującego", data.paths.cardmarket) <>
         " i " <> ArticleText.link("zakupy z zagranicy", data.paths.abroad) <> "."},
      {:p,
       "**Liga.** Turnieje i Prerelease nowego setu znajdziesz w oficjalnym " <>
         ArticleText.link(
           "Event Locatorze",
           "https://events.pokemon.com/EventLocator/?locale=en-us"
         ) <> ": wpisz miasto i zobacz, co jest w pobliżu."},
      league_photo()
    ]
  end

  defp place_rows do
    [
      %{
        icon: :shop,
        name: "Sklep z kartami",
        key: "**14 dni na zwrot**",
        line: "boostery, boxy, ETB · termin wysyłki w regulaminie"
      },
      %{
        icon: :marketplace,
        name: "Allegro",
        key: "**zwrot pieniędzy do 20 000 zł**",
        line: "nowe i używane karty"
      },
      %{
        icon: :chain,
        name: "Sieć i dyskont",
        key: "produkt i cena z gazetki",
        line: "w salonie nie ma zwrotu z ustawy"
      },
      %{
        icon: :league,
        name: "Sklep z ligą",
        key: "stół, turnieje, wymiana",
        line: "sprawdź, czy liga jest blisko ciebie"
      },
      %{
        icon: :auction,
        name: "Cardmarket",
        key: "**pieniądze czekają do potwierdzenia odbioru**",
        line: "pojedyncze karty · stan i język karty"
      },
      %{
        icon: :abroad,
        name: "Sklep w UE",
        key: "**14 dni na zwrot z prawa UE**",
        line: "boostery, boxy, ETB · dostawa do Polski"
      }
    ]
  end

  # A real photograph of a table at a tournament: the league point's picture.
  defp league_photo do
    {:photos,
     %{
       items: [
         %{
           src: "/images/guides/pyrkon-2022.webp",
           alt:
             "Gracze przy stołach z kartami Pokémon na Pyrkonie; na ścianie baner Pokémon " <>
               "Trading Card Game."
         }
       ],
       caption: ["Stół z kartami na Pyrkonie w Poznaniu w 2022 roku: tu karty się wymienia."],
       credit:
         "Zdjęcie: " <>
           ArticleText.link(
             "Klapi, Wikimedia Commons",
             "https://commons.wikimedia.org/wiki/File:Pyrkon_2022_Pokemon_Trading_Card_Game.jpg"
           ) <> ", licencja CC BY-SA 4.0."
     }}
  end

  # 2. What is in stock today: the shops at home, the shops abroad, the singles.
  defp stock_section(rows, paths) do
    [
      {:h2, "Co jest dziś na stanie"},
      stock_lead(rows),
      shop_list(rows, paths),
      {:p, abroad_lead(rows)},
      abroad_list(rows, paths),
      {:note,
       "Sklepy w kolejności liczby produktów na stanie; cena polskiego sklepu bez " <>
         "dostawy, zagranicznego z wysyłką do Polski."},
      singles(rows)
    ]
  end

  # The chip above the section names the shops that have stock, so the sentence
  # only appears when there is none to name.
  defp stock_lead(%{cheapest: nil, domestic: 0}) do
    {:p, "Dziś nie mamy w ofercie żadnego polskiego sklepu."}
  end

  defp stock_lead(%{cheapest: nil}) do
    {:p, "Dziś żaden polski sklep nie ma produktów na stanie."}
  end

  defp stock_lead(_rows), do: nil

  defp abroad_noun(count), do: ArticleText.plural(count, ["sklep", "sklepy", "sklepów"])

  @shown_shops 5

  # The shops with stock as table rows: a few fit a phone, and the rest wait
  # behind one link to the shops page. A row links its name to the shop.
  defp shop_list(rows, paths) do
    shown = Enum.take(rows.shops, @shown_shops)

    [
      {:compare_list,
       %{
         columns: ["Na stanie", "Dostawa"],
         rows:
           Enum.map(shown, fn row ->
             %{
               icon: :shop,
               name: row.name,
               url: row.url,
               line: free_line(row.free_from),
               cells: [stock_cell(row.in_stock), delivery_cell(row.delivery_from)]
             }
           end)
       }},
      more_shops(length(rows.shops) - length(shown), paths)
    ]
  end

  defp abroad_list(rows, paths) do
    shown = Enum.take(rows.abroad_shops, @shown_shops)

    [
      {:compare_list,
       %{
         columns: ["Dostawa do Polski"],
         rows:
           Enum.map(shown, fn row ->
             %{
               icon: :abroad,
               name: row.name,
               url: row.url,
               cells: [delivery_cell(row.delivery)]
             }
           end)
       }},
      more_shops(length(rows.abroad_shops) - length(shown), paths)
    ]
  end

  defp more_shops(0, _paths), do: nil

  defp more_shops(count, paths) do
    {:p,
     "Pozostałe sklepy (#{Format.number(count)}): " <>
       ArticleText.link("wszystkie sklepy z kartami", paths.shops) <> "."}
  end

  defp stock_cell(count) do
    Format.number(count) <>
      " " <> ArticleText.plural(count, ["produkt", "produkty", "produktów"])
  end

  defp delivery_cell(nil), do: "ceny nie znamy"
  defp delivery_cell(%Decimal{} = price), do: "od " <> Format.price(price)

  defp free_line(nil), do: "progu darmowej dostawy nie znamy"
  defp free_line(%Decimal{} = price), do: "darmowa dostawa od " <> Format.price(price)

  defp abroad_lead(%{abroad_total: 0}) do
    "Do Polski nie wysyła dziś żaden sklep z zagranicy z ceną dostawy."
  end

  defp abroad_lead(%{abroad_shops: []} = rows) do
    "Do Polski " <>
      ArticleText.plural(rows.abroad_total, ["wysyła", "wysyłają", "wysyła"]) <>
      " " <>
      Format.number(rows.abroad_total) <>
      " " <>
      abroad_noun(rows.abroad_total) <>
      "; nie znamy cen dostawy albo nie umiemy ich przeliczyć na złote, dlatego nie " <>
      "porównujemy ich cen."
  end

  defp abroad_lead(rows) do
    "Do Polski " <>
      ArticleText.plural(rows.abroad, ["wysyła", "wysyłają", "wysyła"]) <>
      " też " <>
      Format.number(rows.abroad) <>
      " " <>
      abroad_noun(rows.abroad) <>
      "." <> abroad_unpriced(rows.unpriced_abroad)
  end

  defp abroad_unpriced(0), do: ""

  defp abroad_unpriced(1) do
    " U jednego z nich nie znamy ceny dostawy albo nie umiemy jej przeliczyć."
  end

  defp abroad_unpriced(count) do
    " U #{Format.number(count)} z nich nie znamy cen dostawy albo nie umiemy ich przeliczyć."
  end

  # No shop prices a single card today: the used-cards guide carries that
  # empty state and its answer, so this page adds nothing to it.
  defp singles(%{singles_count: 0}), do: nil

  defp singles(%{singles_names: [name]}) do
    {:p,
     "**Pojedyncze karty** ma na stanie tylko " <> name <> "; cenę zobaczysz na stronie karty."}
  end

  defp singles(%{singles_names: names}) do
    {:p,
     "**Pojedyncze karty.** Pojedyncze karty mają na stanie " <>
       Enum.join(names, ", ") <> "; cenę zobaczysz na stronie karty."}
  end

  # 3. One card against the packs that hold it, on the read's own example.
  defp chase_section(nil, paths, prices) do
    [
      {:h2, "Jedna karta czy otwieranie boosterów"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje jej wylosowanie, " <>
         "a ile ona sama.** Dziś nie mamy w odczycie karty ani boostera, żeby tę różnicę " <>
         "policzyć."},
      booster_sentence(prices, paths)
    ]
  end

  defp chase_section(chase, paths, prices) do
    [
      {:h2, "Jedna karta czy otwieranie boosterów"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje jej wylosowanie, " <>
         "a ile ona sama.** Przykład z najnowszego setu: najdroższa karta w nim i booster, " <>
         "w którym można ją trafić."},
      chase_compare(chase),
      {:p, chase_note(chase)},
      booster_sentence(prices, paths)
    ]
  end

  defp chase_compare(%{card: card, booster: booster, packs: nil}) do
    {:compare,
     %{
       columns: ["Karta", "Booster"],
       rows: [
         ["Co kupujesz", card_link(card), booster_link(booster)],
         ["Cena bez dostawy", Format.price(card.price), Format.price(booster.price)]
       ]
     }}
  end

  defp chase_compare(%{card: card, booster: booster, packs: packs, cost: cost}) do
    {:compare,
     %{
       columns: ["Karta", "Booster", "Wylosowanie"],
       rows: [
         ["Co kupujesz", card_link(card), booster_link(booster), packs_sentence(packs)],
         [
           "Cena bez dostawy",
           Format.price(card.price),
           Format.price(booster.price),
           Format.price(cost)
         ]
       ]
     }}
  end

  defp card_link(card) do
    ArticleText.link(card.name <> ", " <> card.number, card.path)
  end

  defp booster_link(booster), do: ArticleText.link(booster.name, booster.path)

  defp packs_sentence(packs) do
    "średnio #{Format.number(packs)} " <>
      ArticleText.plural(packs, ["booster", "boostery", "boosterów"])
  end

  defp chase_note(%{packs: nil}) do
    "**Szansy nie znamy**, więc nie ma czego liczyć: porównaj cenę karty z ceną boostera " <>
      "i nie zakładaj, że trafisz."
  end

  defp chase_note(_known) do
    "Koszt wylosowania wyższy od ceny karty oznacza jedno: kup kartę. Odwrotnie — " <>
      "box ma sens wtedy, gdy otwieranie samo w sobie jest celem."
  end

  # The price per booster of every kind whose contents the catalogue knows, as
  # one sentence under the chase comparison: a section of its own drew bars for
  # numbers the catalogue does not have yet, so the sentence carries them.
  defp booster_sentence(%{tiles: tiles}, paths) do
    priced = Enum.filter(tiles, &(&1.boosters && &1.boosters > 0))

    {:p,
     per_booster_text(priced) <>
       " Rodzaje opakowań opisuje " <>
       ArticleText.link("Ile kosztuje booster Pokémon", paths.boosters) <> "."}
  end

  defp per_booster_text([]) do
    "Dziś nie znamy zawartości żadnego opakowania najnowszego setu, więc ceny za " <>
      "booster nie policzymy."
  end

  defp per_booster_text([%{kind: :booster}]) do
    "Znamy zawartość tylko boostera; ceny reszty opakowań policzymy, gdy poznamy liczbę " <>
      "boosterów w środku."
  end

  defp per_booster_text([tile]) do
    "#{kind_label(tile.kind, tile.name)} za #{Format.price(tile.price)} to " <>
      "#{Format.price(per_booster(tile))} za booster; innych opakowań ze znaną " <>
      "zawartością dziś nie ma."
  end

  defp per_booster_text(tiles) do
    "Cena za jeden booster: " <>
      Enum.map_join(tiles, ", ", fn tile ->
        "#{kind_label(tile.kind, tile.name)} #{Format.price(per_booster(tile))}"
      end) <> "."
  end

  defp per_booster(tile), do: Decimal.div(tile.price, Decimal.new(tile.boosters))

  defp kind_label(kind, name) do
    case kind do
      :booster -> "Booster"
      :booster_bundle -> "Booster Bundle"
      :elite_trainer_box -> "Elite Trainer Box"
      :booster_box -> "Booster Box"
      _other -> name
    end
  end

  # 4. How to compare an offer: four steps and the basket they add up to.
  defp offer_section(rows) do
    [
      {:h2, "Jak porównać ofertę, żeby nie przepłacić na dostawie"},
      {:p, "**Porównuj cenę z dostawą, nie samą cenę.**"},
      {:marks,
       [
         %{
           icon: :price,
           title: "Weź cenę z dostawą",
           text: "Sklep musi podać koszt transportu, zanim zapłacisz."
         },
         %{icon: :truck, title: "Sprawdź próg darmowej dostawy", text: free_step(rows)},
         %{
           icon: :basket,
           title: "Policz oba koszyki",
           text:
             "Dwa sklepy to dwie dostawy, jeden to jedna — nawet gdy produkt jest tam " <>
               "o kilka złotych droższy."
         },
         %{
           icon: :calendar,
           title: "Przedsprzedaż trzymaj osobno",
           text:
             "Cena z dopiskiem „przedsprzedaż” dotyczy towaru, którego jeszcze nie ma — " <>
               "nie porównuj jej z produktem na stanie."
         }
       ]}
    ] ++ basket_blocks(rows)
  end

  # The basket as the sum a reader pays: the cheapest product, its own shop's
  # delivery and the total. A delivery the read does not have stays a named
  # line without a number, and the total then says so instead of guessing.
  defp basket_blocks(%{cheapest: nil}), do: []

  defp basket_blocks(rows) do
    cheapest = rows.cheapest
    shop = Enum.find(rows.shops, &(&1.key == cheapest.shop))
    delivery = shop && shop.delivery_from

    [
      {:basket,
       %{
         rows: [
           %{
             label: "Najtańszy produkt",
             value: Format.price(cheapest.price),
             note: "#{cheapest.product} — #{shop_name(cheapest, shop)}"
           },
           %{label: "Dostawa", value: delivery_value(delivery), note: delivery_note(delivery)}
         ],
         total: %{label: "Razem", value: total_value(cheapest.price, delivery)},
         caption: "Ceny z odczytu #{Format.date(rows.today)}; dostawa z cennika sklepu."
       }}
    ]
  end

  defp shop_name(_cheapest, %{name: name}) when is_binary(name), do: name
  defp shop_name(cheapest, _unknown), do: to_string(cheapest.shop)

  defp delivery_value(%Decimal{} = price), do: Format.price(price)
  defp delivery_value(_unknown), do: "nie znamy"

  defp delivery_note(%Decimal{}), do: "najniższa cena wysyłki w cenniku sklepu"
  defp delivery_note(_unknown), do: "sklep nie podał dziś ceny wysyłki"

  defp total_value(price, %Decimal{} = delivery),
    do: Format.price(Decimal.add(price, delivery))

  defp total_value(_price, _unknown), do: "produkt bez dostawy"

  defp free_step(%{free_from: nil}) do
    "Sklep podaje próg darmowej dostawy w swoim cenniku; dziś nie znamy żadnego."
  end

  defp free_step(%{free_from: %Decimal{} = free}) do
    "Najniższy dziś to #{Format.price(free)}. Jeśli do progu brakuje ci kilku złotych, " <>
      "dorzuć produkt, który i tak kupisz."
  end

  # 5. A shop nobody knows: the four checks before the first transfer.
  defp unknown_shop_section do
    [
      {:h2, "Nieznany sklep: cztery sprawdzenia"},
      {:p, "**Sklep, którego nie znasz, sprawdź przed zapłatą.**"},
      {:marks,
       [
         %{
           icon: :document,
           title: "Firma i rejestr",
           text:
             "Regulamin musi podać firmę i numer rejestrowy — w praktyce NIP albo KRS. " <>
               "Sprawdź go w CEIDG (działalność) albo w KRS (spółka)."
         },
         %{
           icon: :calendar,
           title: "Termin",
           text: "Regulamin musi podać termin realizacji. Szukaj daty, nie słowa „szybko”."
         },
         %{
           icon: :card,
           title: "Płatność",
           text:
             "Płać kartą albo przez platformę, która zwraca pieniądze, gdy sprzedawca " <>
               "zawiedzie; przelew na konto nieznanego sklepu tego nie daje."
         },
         %{
           icon: :parcel,
           title: "Gdy paczka nie przyjdzie",
           text:
             "Sprzedawca ma 30 dni na wydanie rzeczy, chyba że umówiliście się inaczej; " <>
               "potem wyznacz mu dodatkowy termin na piśmie. Reklamację rozpatruje w 14 dni, " <>
               "a za paczkę w drodze odpowiada on, nie kurier."
         }
       ]}
    ]
  end

  # 6. A sealed box and an opened one: the same right, a different amount back.
  defp return_section do
    [
      {:h2, "Zwrot zafoliowanego pudełka"},
      {:p,
       "**Zafoliowane pudełko kupione przez internet odeślesz bez przyczyny w 14 dni, " <>
         "na twój koszt; otwarte też ma 14 dni, ale sklep może obniżyć kwotę zwrotu.**"},
      {:diagram,
       %{
         kind: :sealed_pair,
         numbered: false,
         title: "Zafoliowane pudełko obok otwartego",
         description:
           "Po lewej pudełko w folii z boosterami w środku, po prawej otwarte pudełko " <>
             "z rozłożonymi klapami i wyjętymi boosterami.",
         callouts: [],
         labels: ["zafoliowane", "otwarte"]
       }},
      {:p,
       "**Ustawa nie wyłącza kart.** Wymienia wyłączenia i żadne nie dotyczy kart: " <>
         "zapieczętowane opakowanie liczy się tylko wtedy, gdy po otwarciu nie da się go " <>
         "zwrócić ze względu na zdrowie lub higienę (UOKiK podaje soczewki kontaktowe). " <>
         "Przeczytaj, co sklep pisze o otwartych pudełkach, zanim kupisz. **Informacja:** " <>
         "sklep musi powiedzieć, kiedy zwrot nie przysługuje; jeśli nie podał prawa " <>
         "odstąpienia, nie może potrącić opłaty za korzystanie."}
    ]
  end

  # 7. A pre-order's calendar, then the reprint note and today's leaflets.
  defp preorder_section(data) do
    [
      {:h2, "Przedsprzedaż, dodruki i gazetki"},
      {:p,
       "**W przedsprzedaży ryzykujesz termin: sprawdź premierę, termin realizacji " <>
         "i to, czy zdążysz na swoje granie.**"},
      timeline(%{set: data.prices.newest, premiere: data.premiere}),
      {:p,
       "**Dodruki.** Notatka wydawcy z 26 maja 2026: z powodu bardzo dużego popytu " <>
         "brakuje części produktów, więc dodruki trafią do sprzedawców „tak szybko, jak to " <>
         "możliwe i z maksymalną wydajnością”. To ówczesna zapowiedź, nie gwarancja."},
      retail(data.retail)
    ]
  end

  defp timeline(%{set: set, premiere: premiere}) do
    {:timeline,
     %{
       title: "Przedsprzedaż krok po kroku",
       legend: [
         %{state: :pay, label: "płacisz"},
         %{state: :hold, label: "pieniądze czekają"},
         %{state: :back, label: "możesz zwrócić"}
       ],
       paths: [
         %{
           label: "#{set || "Nowy set"} w przedsprzedaży",
           steps: [
             %{
               when: "Dziś",
               text: "Zamawiasz i płacisz, choć kart jeszcze nie ma w sprzedaży.",
               state: :pay
             },
             %{
               when: premiere_label(premiere),
               text: "Premiera serii: od tego dnia sklep może wysłać zamówienie.",
               state: :hold
             },
             %{
               when: "Wysyłka",
               text: "Sklep realizuje zamówienie w terminie z regulaminu.",
               state: :hold
             },
             %{
               when: "14 dni",
               text: "Od otrzymania paczki masz 14 dni na zwrot.",
               state: :back
             }
           ]
         }
       ]
     }}
  end

  defp premiere_label(%Date{} = date), do: Format.date(date)
  defp premiere_label(_unknown), do: "Premiera"

  defp retail([]) do
    {:p, "**Gazetki sieci.** Dziś nie mamy żadnej aktualnej oferty z gazetki."}
  end

  defp retail(deals) do
    [
      {:p, "**Gazetki sieci.** Ceny z gazetek sieci, dopóki trwają."},
      {:cases,
       %{
         cases:
           Enum.map(deals, fn deal ->
             %{
               title: deal.chain,
               tone: :b,
               lines: [
                 %{label: "Produkt", text: deal.title},
                 %{label: "Cena", text: "**#{Format.price(deal.price)}**"},
                 %{label: "Do kiedy", text: until_sentence(deal)},
                 %{label: "Gazetka", text: ArticleText.link("źródło ceny", deal.source_url)}
               ]
             }
           end)
       }}
    ]
  end

  defp until_sentence(%{starts_on: starts, ends_on: ends}) do
    "od #{Format.date(starts)} do #{Format.date(ends)}"
  end

  # The day every source below was read, so the list names its own date
  # rather than the day the page happens to render.
  defp sources_read, do: "14 grudnia 2026"

  defp sources do
    [
      {"Ustawa o prawach konsumenta, Dz.U. 2026 poz. 1244",
       "https://isap.sejm.gov.pl/isap.nsf/download.xsp/WDU20260001244/T/D20261244L.pdf"},
      {"UOKiK, Prawo odstąpienia od umowy",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/"},
      {"UOKiK, Wyłączenia prawa do odstąpienia",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/wylaczenia-prawa-do-odstapienia/"},
      {"UOKiK, Koszty odstąpienia",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/koszty/"},
      {"UOKiK, Wydanie towaru",
       "https://prawakonsumenta.uokik.gov.pl/prawa-ogolne/wydanie-towaru/"},
      {"UOKiK, Odpowiedzialność za przesyłkę",
       "https://prawakonsumenta.uokik.gov.pl/prawa-ogolne/odpowiedzialnosc-sprzedawcy-za-przesylke/"},
      {"UOKiK, Sprzedaż poza lokalem i na odległość",
       "https://prawakonsumenta.uokik.gov.pl/prawo-do-informacji/sprzedaz-poza-lokalem-i-na-odleglosc/"},
      {"Allegro, Jak działa Allegro Ochrona Kupujących",
       "https://allegro.pl/pomoc/dla-kupujacych/allegro-ochrona-kupujacych/jak-dziala-allegro-ochrona-kupujacych-qzdAg2Klbsl"},
      {"CEIDG, przeglądanie wpisów",
       "https://aplikacja.ceidg.gov.pl/CEIDG/CEIDG.Public.UI/Search.aspx"},
      {"Ministerstwo Sprawiedliwości, Krajowy Rejestr Sądowy",
       "https://www.gov.pl/web/sprawiedliwosc/krajowy-rejestr-sadowy"},
      {"Biznes.gov.pl, wpis do CEIDG czy KRS", "https://www.biznes.gov.pl/pl/portal/00116"},
      {"Play! Pokémon", "https://play.pokemon.com/en-us/"},
      {"Play! Pokémon, lokalne turnieje TCG",
       "https://play.pokemon.com/en-us/local-tournaments/tcg/"},
      {"Your Europe, Zwrot towarów i prawo do odstąpienia od umowy",
       "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_pl.htm"},
      {"Pokémon Support, Update on Pokémon TCG Product Availability",
       "https://support.pokemon.com/hc/en-us/articles/360056644571-Update-on-Pok%C3%A9mon-Trading-Card-Game-Product-Availability"},
      {"Wikimedia Commons, Pyrkon 2022 Pokemon Trading Card Game",
       "https://commons.wikimedia.org/wiki/File:Pyrkon_2022_Pokemon_Trading_Card_Game.jpg"}
    ]
  end
end
