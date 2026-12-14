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

  @shops_more "Pokaż pozostałe sklepy (%{count})"
  @delivery_from "od %{price}"
  @delivery_unknown "ceny dostawy nie znamy"
  @in_stock "%{count} na stanie"
  @free_from " · darmowa dostawa od %{price}"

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
      {:intro, %{lead: lead(rows), chips: chips(rows)}},
      opening(data.prices),
      places_section(data),
      stock_section(rows),
      chase_section(data.chase, data.paths),
      per_booster_section(data.prices),
      offer_section(rows),
      unknown_shop_section(),
      return_section(),
      preorder_section(data),
      {:h2, "Źródła"},
      {:p, "Wszystkie źródła czytane #{sources_read()} roku."},
      {:sources, sources()}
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
    "Wybierz kanał, potem sprawdź sprzedawcę, cenę z dostawą i termin. Sklep z kartami " <>
      "daje 14 dni na zwrot, Allegro zwrot pieniędzy, liga miejsce do grania, " <>
      "a Cardmarket pojedyncze karty."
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

  # 1. The six places, each a card of its own, then the league they include.
  defp places_section(data) do
    [
      {:h2, "Sześć miejsc, sześć różnych zakupów"},
      {:p, "**Kanał wybierz przed ceną — każde miejsce inaczej cię chroni.**"},
      channels_drawing(),
      {:cases,
       %{
         cases: [
           %{
             title: "Sklep z kartami",
             tone: :right,
             lines: [
               %{label: "Co kupisz", text: "boostery, boxy, ETB"},
               %{label: "Co ci to daje", text: "**14 dni na zwrot**"},
               %{label: "O czym pamiętać", text: "termin wysyłki jest w regulaminie"}
             ]
           },
           %{
             title: "Allegro",
             tone: :a,
             lines: [
               %{label: "Co kupisz", text: "nowe i używane karty"},
               %{label: "Co ci to daje", text: "**zwrot pieniędzy do 20 000 zł**"},
               %{label: "O czym pamiętać", text: "rekompensata nie zawsze pokrywa 100% kosztów"}
             ]
           },
           %{
             title: "Sieć i dyskont",
             tone: :warn,
             lines: [
               %{label: "Co kupisz", text: "to, co jest w gazetce"},
               %{label: "Co ci to daje", text: "produkt i cena z gazetki"},
               %{label: "O czym pamiętać", text: "w salonie **nie ma zwrotu z ustawy**"}
             ]
           },
           %{
             title: "Sklep z ligą",
             tone: :neutral,
             lines: [
               %{label: "Co kupisz", text: "karty i granie"},
               %{label: "Co ci to daje", text: "stół, turnieje, wymiana"},
               %{label: "O czym pamiętać", text: "czy liga jest blisko ciebie"}
             ]
           },
           %{
             title: "Cardmarket",
             tone: :a,
             lines: [
               %{label: "Co kupisz", text: "pojedyncze karty"},
               %{label: "Co ci to daje", text: "**pieniądze czekają do potwierdzenia odbioru**"},
               %{label: "O czym pamiętać", text: "stan karty i jej język"}
             ]
           },
           %{
             title: "Sklep w UE",
             tone: :right,
             lines: [
               %{label: "Co kupisz", text: "boostery, boxy, ETB"},
               %{label: "Co ci to daje", text: "**14 dni na zwrot z prawa UE**"},
               %{label: "O czym pamiętać", text: "dostawa do Polski i jej koszt"}
             ]
           }
         ],
         explanation:
           "Cardmarket i zakupy za granicą opisujemy osobno: " <>
             ArticleText.link("Cardmarket: co chroni kupującego", data.paths.cardmarket) <>
             " i " <> ArticleText.link("zakupy z zagranicy", data.paths.abroad) <> "."
       }},
      {:p,
       "**Liga.** Ligi i turnieje znajdziesz w oficjalnym " <>
         ArticleText.link(
           "Event Locatorze",
           "https://events.pokemon.com/EventLocator/?locale=en-us"
         ) <>
         ": wpisz miasto i zobacz, co jest w pobliżu. Na miejscu jest Prerelease nowego " <>
         "setu i pierwsze turnieje z punktami: League Challenge to poziom wejściowy, " <>
         "a League Cup zwykle zbiera więcej osób."},
      league_photo()
    ]
  end

  defp channels_drawing do
    {:diagram,
     %{
       kind: :channels,
       numbered: false,
       labels: ["Sklep", "Allegro", "Gazetka", "Liga", "Cardmarket", "UE"],
       title: "Sześć miejsc, w których kupuje się karty w Polsce",
       description:
         "Sześć kafelków z ikonami: sklep z kartami, marketplace z koszykiem, " <>
           "gazetka sieci, stół ligi, koperta Cardmarketu i paczka ze sklepu w Unii Europejskiej.",
       callouts: []
     }}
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
  defp stock_section(rows) do
    [
      {:h2, "Co jest dziś na stanie"},
      {:p, stock_lead(rows)},
      {:shops, Enum.map(rows.shops, &shop_row/1), %{more: @shops_more}},
      {:caption,
       "Sklepy w kolejności liczby produktów na stanie; kolumna dostawy to najniższa " <>
         "cena wysyłki, jaką podaje sklep. Sklepy bez towaru nie trafiają na listę."},
      {:p, abroad_lead(rows)},
      {:shops, Enum.map(rows.abroad_shops, &abroad_row/1), %{more: @shops_more}},
      singles(rows),
      {:p,
       "**Jak czytamy ceny.** Ceny polskich sklepów pokazujemy bez dostawy, a ceny " <>
         "sklepów z zagranicy z wysyłką do Polski. Do ceny polskiego sklepu dodaj " <>
         "dostawę z kolumny obok."}
    ]
  end

  defp stock_lead(%{cheapest: nil, domestic: 0}) do
    "Dziś nie mamy w ofercie żadnego polskiego sklepu."
  end

  defp stock_lead(%{cheapest: nil}) do
    "Dziś żaden polski sklep nie ma produktów na stanie."
  end

  defp stock_lead(rows) do
    "Dziś produkty " <>
      ArticleText.plural(rows.stocked, ["ma", "mają", "ma"]) <>
      " " <>
      Format.number(rows.stocked) <>
      " z " <>
      Format.number(rows.domestic) <>
      " polskich sklepów" <> abroad_clause(rows.abroad) <> "."
  end

  defp abroad_clause(0), do: ""

  defp abroad_clause(count) do
    ", a z zagranicy " <>
      ArticleText.plural(count, ["wysyła", "wysyłają", "wysyła"]) <>
      " " <> Format.number(count) <> " " <> abroad_noun(count)
  end

  defp abroad_noun(count), do: ArticleText.plural(count, ["sklep", "sklepy", "sklepów"])

  defp shop_row(row) do
    %{
      key: row.key,
      name: row.name,
      url: row.url,
      note: stock_note(row),
      delivery: delivery(row),
      delivery_known?: row.delivery_from != nil
    }
  end

  defp stock_note(row) do
    stock = String.replace(@in_stock, "%{count}", Format.number(row.in_stock))

    case row.free_from do
      nil -> stock
      %Decimal{} = free -> stock <> String.replace(@free_from, "%{price}", Format.price(free))
    end
  end

  defp delivery(%{delivery_from: nil}), do: @delivery_unknown

  defp delivery(%{delivery_from: %Decimal{} = price}) do
    String.replace(@delivery_from, "%{price}", Format.price(price))
  end

  defp abroad_row(row) do
    %{
      key: row.key,
      name: row.name,
      url: row.url,
      note: "wysyła do Polski",
      delivery: row.delivery && Format.price(row.delivery)
    }
  end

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
      "; niżej wszystkie z ceną dostawy do Polski." <> abroad_unpriced(rows.unpriced_abroad)
  end

  defp abroad_unpriced(0), do: ""

  defp abroad_unpriced(1) do
    " U jednego z nich nie znamy ceny dostawy albo nie umiemy jej przeliczyć."
  end

  defp abroad_unpriced(count) do
    " U #{Format.number(count)} z nich nie znamy cen dostawy albo nie umiemy ich przeliczyć."
  end

  defp singles(%{singles_count: 0}) do
    {:p,
     "**Pojedyncze karty.** Pojedynczych kart nie ma na stanie żaden polski sklep; " <>
       "jeśli kartę sprzedaje sklep z zagranicy, strona karty pokaże jego cenę i dostawę."}
  end

  defp singles(%{singles_names: [name]}) do
    {:p,
     "**Pojedyncze karty.** Pojedyncze karty ma na stanie tylko jeden polski sklep, " <>
       name <> "; cenę zobaczysz na stronie karty."}
  end

  defp singles(%{singles_names: names}) do
    {:p,
     "**Pojedyncze karty.** Pojedyncze karty mają na stanie " <>
       Enum.join(names, ", ") <> "; cenę zobaczysz na stronie karty."}
  end

  # 3. One card against the packs that hold it, on the read's own example.
  defp chase_section(nil, _paths) do
    [
      {:h2, "Jedna karta czy otwieranie boosterów"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje jej wylosowanie, " <>
         "a ile ona sama.** Dziś nie mamy w odczycie karty ani boostera, żeby tę różnicę " <>
         "policzyć."}
    ]
  end

  defp chase_section(chase, paths) do
    [
      {:h2, "Jedna karta czy otwieranie boosterów"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje jej wylosowanie, " <>
         "a ile ona sama.** Przykład z najnowszego setu: najdroższa karta w nim i booster, " <>
         "w którym można ją trafić."},
      chase_compare(chase),
      {:p, chase_note(chase)},
      {:p,
       "Pozostałe rodzaje opakowań opisuje " <>
         ArticleText.link("Ile kosztuje booster Pokémon", paths.boosters) <> "."}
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
    "**Szansy nie znamy.** Nie mamy zapisanej szansy na tę kartę, więc nie ma czego " <>
      "liczyć: porównaj tylko cenę karty z ceną boostera i nie zakładaj, że trafisz."
  end

  defp chase_note(_known) do
    "Koszt wylosowania wyższy od ceny karty oznacza jedno: kup kartę. Odwrotnie — " <>
      "box ma sens wtedy, gdy otwieranie samo w sobie jest celem."
  end

  # The price per booster of every kind whose contents the catalogue knows:
  # the bars compare the kinds, the figure at each bar's end is the price of
  # one booster. Fewer than two kinds leave nothing to compare, so the section
  # says what it does know instead of drawing a figure of one row.
  defp per_booster_section(%{newest: set, tiles: all_tiles}) do
    tiles = Enum.filter(all_tiles, &(&1.boosters && &1.boosters > 0))

    [
      {:h2, "Cena za booster w każdym opakowaniu"},
      {:p,
       "**Każdy rodzaj opakowania ma swoją cenę za booster, więc przelicz je wszystkie.** " <>
         contents_lead(tiles, set)},
      pack_photo(all_tiles),
      per_booster_figure(tiles),
      {:p,
       "Liczba boosterów pochodzi z zawartości produktu; gdy zawartości nie znamy, " <>
         "zostaje sama cena."}
    ]
  end

  defp contents_lead([_, _ | _more], set),
    do: "Niżej produkty #{set || "najnowszego setu"} z ceną i liczbą boosterów w środku."

  defp contents_lead(_few, set),
    do: "Z setu #{set || "najnowszego"} znamy dziś zawartość jednego rodzaju opakowania."

  defp per_booster_figure([]) do
    {:p,
     "Dziś nie znamy zawartości żadnego opakowania najnowszego setu, więc nie ma czego przeliczać."}
  end

  defp per_booster_figure([%{kind: :booster} = tile]) do
    {:p,
     "Znamy zawartość tylko boostera: #{Format.price(tile.price)} za jeden booster. " <>
       "Ceny pozostałych opakowań za booster nie policzymy, dopóki nie znamy liczby " <>
       "boosterów w środku."}
  end

  defp per_booster_figure([tile]) do
    {:p,
     "#{kind_label(tile.kind, tile.name)} za #{Format.price(tile.price)} to " <>
       "#{Format.price(per_booster(tile))} za booster; innych opakowań z znaną " <>
       "zawartością dziś nie ma."}
  end

  defp per_booster_figure(tiles) do
    per = Enum.map(tiles, &{&1, per_booster(&1)})
    dearest = per |> Enum.map(&elem(&1, 1)) |> Enum.max(Decimal)

    {:bars,
     Enum.map(per, fn {tile, price} ->
       %{
         label: kind_label(tile.kind, tile.name),
         value: Format.price(price),
         note: bar_note(tile),
         share: Decimal.to_float(Decimal.div(price, dearest)),
         path: tile.path
       }
     end)}
  end

  defp per_booster(tile), do: Decimal.div(tile.price, Decimal.new(tile.boosters))

  # The section's picture: the biggest packaging with its own shop photo, so
  # the reader sees the thing whose price per booster the section compares. A
  # kind without a photo leaves the drawn pack and box instead.
  defp pack_photo(tiles) do
    case Enum.find(tiles, &(&1.kind == :booster_box && &1.photo.image)) ||
           Enum.find(tiles, & &1.photo.image) do
      nil ->
        seed_drawing()

      tile ->
        {:photos,
         %{
           items: [%{src: tile.photo.image, alt: "#{tile.name} — opakowanie z boosterami."}],
           caption: [
             "#{tile.name} za #{Format.price(tile.price)}#{shop_note(tile)}; cena za booster " <>
               "w tym opakowaniu to inna liczba."
           ]
         }}
    end
  end

  defp shop_note(%{shop: nil}), do: ""
  defp shop_note(%{shop: shop}), do: " w sklepie #{shop}"

  defp seed_drawing do
    {:diagram,
     %{
       kind: :sealed,
       numbered: false,
       title: "Najnowszy set: booster i box",
       description:
         "Po lewej booster box z bandą i etykietą, po prawej booster oparty o pudełko.",
       callouts: []
     }}
  end

  defp bar_note(%{boosters: 1, price: price}), do: "jeden booster za #{Format.price(price)}"

  defp bar_note(%{boosters: count, price: price}) do
    "#{Format.price(price)} za " <>
      Format.number(count) <>
      " " <> ArticleText.plural(count, ["booster", "boostery", "boosterów"])
  end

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
      {:p, "**Porównuj cenę z dostawą i nie mieszaj przedsprzedaży z towarem na stanie.**"},
      {:steps,
       [
         %{
           title: "Weź cenę z dostawą",
           text: "Sklep musi podać koszt transportu, zanim zapłacisz."
         },
         %{title: "Sprawdź próg darmowej dostawy", text: free_step(rows)},
         %{
           title: "Policz oba koszyki",
           text:
             "Dwa sklepy to dwie dostawy, jeden sklep to jedna — nawet gdy produkt jest " <>
               "tam o kilka złotych droższy."
         },
         %{
           title: "Przedsprzedaż trzymaj osobno",
           text:
             "Cena z dopiskiem „przedsprzedaż” dotyczy towaru, którego jeszcze nie ma; " <>
               "nie porównuj jej z ceną produktu na stanie."
         }
       ]},
      {:diagram,
       %{
         kind: :basket_sum,
         numbered: false,
         title: "Cena produktu i dostawa, a obok dwa sklepy z dwiema dostawami",
         description:
           "Pierwszy rząd: produkt plus dostawa równa się kwota do zapłaty. Drugi rząd: " <>
             "dwa sklepy z dwiema dostawami obok jednej kwoty.",
         callouts: [],
         labels: ["produkt", "dostawa", "razem", "dwa sklepy", "jedna kwota"]
       }},
      {:caption, "Dwie liczby, które rozstrzygają zakup."}
    ]
  end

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
      {:p,
       "**Zanim zapłacisz w sklepie, którego nie znasz, sprawdź firmę, termin, " <>
         "płatność i to, co zrobisz, gdy paczka nie przyjdzie.**"},
      {:diagram,
       %{
         kind: :shop_checks,
         numbered: true,
         title: "Cztery sprawdzenia przed pierwszym przelewem",
         description:
           "Cztery ponumerowane panele z ikonami: dokument firmy, kalendarz realizacji, " <>
             "karta płatnicza i paczka, która nie przychodzi.",
         labels: ["Firma", "Termin", "Płatność", "Paczka"],
         callouts: []
       }},
      {:steps,
       [
         %{
           title: "Firma i rejestr",
           text:
             "Regulamin musi podać firmę i numer, pod którym jest zarejestrowana — " <>
               "w praktyce NIP albo numer KRS. Sprawdź go w CEIDG, jeśli sprzedawcą jest " <>
               "jednoosobowa działalność, albo w KRS, jeśli spółka."
         },
         %{
           title: "Termin",
           text: "Regulamin musi podać termin realizacji. Szukaj daty, nie słowa „szybko”."
         },
         %{
           title: "Płatność",
           text:
             "Bezpieczniej jest płacić kartą albo przez platformę, która zwraca pieniądze, " <>
               "gdy sprzedawca zawiedzie; przelew na konto nieznanego sklepu tego nie daje."
         },
         %{
           title: "Gdy paczka nie przyjdzie",
           text:
             "Sprzedawca ma 30 dni na wydanie rzeczy, chyba że umówiliście się inaczej. " <>
               "Po tym terminie wyznacz mu dodatkowy termin na piśmie, a gdy nadal nic nie " <>
               "przyjdzie, możesz odstąpić. Reklamację rozpatruje w 14 dni, a za paczkę " <>
               "w drodze odpowiada on, nie kurier."
         }
       ]}
    ]
  end

  # 6. A sealed box and an opened one: the same right, a different amount back.
  defp return_section do
    [
      {:h2, "Zwrot zafoliowanego pudełka"},
      {:p,
       "**Zafoliowane pudełko kupione przez internet możesz odesłać bez podania " <>
         "przyczyny; otwarte opakowanie może zmniejszyć kwotę zwrotu.**"},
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
      {:cases,
       %{
         cases: [
           %{
             title: "Zafoliowane",
             tone: :right,
             lines: [
               %{label: "Termin", text: "**14 dni** od otrzymania paczki"},
               %{label: "Koszt", text: "odesyłasz na własny koszt"}
             ]
           },
           %{
             title: "Otwarte",
             tone: :warn,
             lines: [
               %{label: "Termin", text: "**też 14 dni**, prawo zostaje"},
               %{label: "Koszt", text: "sklep może obniżyć kwotę zwrotu"}
             ]
           }
         ],
         explanation:
           "Sklep może obniżyć kwotę zwrotu o spadek wartości towaru, a odesłanie " <>
             "zafoliowanego pudełka jest na twój koszt, chyba że sklep zgodził się go ponieść."
       }},
      {:p,
       "**Ustawa nie wyłącza kart.** Ustawa wymienia wyłączenia i żadne nie dotyczy kart: " <>
         "zapieczętowane opakowanie liczy się tylko wtedy, gdy po otwarciu nie da się go " <>
         "zwrócić ze względu na zdrowie lub higienę, a UOKiK podaje przykład soczewek " <>
         "kontaktowych. Regulaminy sklepów opisują to po swojemu: przeczytaj, co sklep " <>
         "pisze o otwartych pudełkach, zanim kupisz."},
      {:p,
       "**Informacja.** Sklep musi ci powiedzieć, kiedy zwrot nie przysługuje. Jeśli nie " <>
         "podał prawa odstąpienia, nie może potrącić opłaty za korzystanie."}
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
       "**Dodruki.** W notatce z 26 maja 2026 roku wydawca napisał, że z powodu bardzo " <>
         "dużego popytu brakuje części produktów, dodrukuje je „tak szybko, jak to możliwe " <>
         "i z maksymalną wydajnością” oraz że dodruki mają trafić do sprzedawców najszybciej, " <>
         "jak się da. To była ówczesna zapowiedź, nie gwarancja na dziś."},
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
