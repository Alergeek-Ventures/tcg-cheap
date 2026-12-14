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
  alias TcgCheap.Cards.Rarities
  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @description "Sklepy z kartami, Allegro, sieci, ligi, Cardmarket i sklepy za granicą: " <>
                 "co daje każde z nich i jak sprawdzić sprzedawcę, cenę z dostawą i zwrot."

  # The countries whose parcels reach Poland without customs or import VAT: a
  # shop outside them is an import, and the list says so at its row.
  @eu_countries ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE)

  @events_locator "https://events.pokemon.com/EventLocator/"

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
        cards: Paths.page_path(region, :cards),
        shops: Paths.page_path(region, :shops)
      }
    }
  end

  # The day the newest priced set comes out, read from its English set. The
  # page dates a pre-order from it, so a date already behind us gives nil and
  # the calendar is not drawn at all: "today" before a past premiere is the
  # timeline of an order nobody can place.
  defp premiere(region) do
    with %{product: product} <- newest_booster(region),
         id when is_integer(id) <- product.cardmarket_expansion_id,
         [%{released_on: %Date{} = date} | _] <- Cards.list_english_sets_of_expansion!(id),
         :gt <- Date.compare(date, Date.utc_today()) do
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
      league_section(),
      stock_section(rows, data.paths),
      chase_section(data.chase, data.paths, data.prices),
      offer_section(rows),
      unknown_shop_section(),
      return_section(),
      preorder_section(data),
      {:h2, "Źródła"},
      {:sources, sources(),
       %{summary: "Źródła (#{length(sources())}) · sprawdzone #{sources_read()}"}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer the first screen carries, in the draft's own words, and the four
  # figures under it.
  defp lead(%{cheapest: nil, domestic: 0}) do
    "Dziś nie mamy w ofercie żadnego polskiego sklepu. Niżej opisujemy kanały zakupu " <>
      "i to, co każdy z nich ci daje."
  end

  defp lead(%{cheapest: nil}) do
    "Dziś żaden polski sklep nie ma produktów na stanie. Niżej kanały zakupu i to, " <>
      "co każdy z nich ci daje."
  end

  defp lead(_rows) do
    "Wybierz miejsce po tym, co chcesz kupić. Potem sprawdź sprzedawcę, cenę z dostawą " <>
      "i termin wysyłki."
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

  # The chip counts today's stock alone. "7 z 131" read as a verdict on the
  # other 124 shops, none of which this page has checked, so the total of
  # configured shops is gone from it.
  defp stock_chip(rows) do
    count = rows.stocked

    %{
      label: "Sklepy z produktami",
      value: Format.number(count),
      caption:
        ArticleText.plural(count, [
          "polski sklep ma dziś produkty z najnowszego zestawu",
          "polskie sklepy mają dziś produkty z najnowszego zestawu",
          "polskich sklepów ma dziś produkty z najnowszego zestawu"
        ]),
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

  # 1. The six places as one card each: what the place is for, when it is the
  # wrong choice, and the figure its read gives today.
  defp places_section(data) do
    [
      {:h2, "Sześć miejsc, sześć różnych zakupów"},
      {:compare_list, %{rows: place_rows(data.rows, data.retail, data.paths)}}
    ]
  end

  # The league the list leads into: a section of its own, so the paragraph and
  # the photograph never appear without a title that announces them.
  defp league_section do
    [
      {:h2, "Liga: stół, turnieje i wymiana"},
      {:p,
       "Na **prerelease nowego zestawu** i na pierwszy turniej idź do sklepu, który prowadzi " <>
         "ligę. Wpisz miasto w oficjalny " <>
         ArticleText.link("Event Locator", @events_locator) <>
         " i zobacz, co jest w pobliżu."},
      league_photo()
    ]
  end

  # Each row answers four things: what you buy there, why you go there rather
  # than anywhere else, when it is the wrong place, and the one figure the read
  # gives today. The reason never rests on a right every online shop owes you.
  defp place_rows(rows, retail, paths) do
    [
      %{
        icon: :shop,
        name: "Sklep z kartami",
        key: "**Boostery, boxy i ETB od ręki, z dostawą w Polsce**",
        line: "Zły wybór, gdy szukasz jednej karty — sklep sprzedaje głównie opakowania.",
        fact: shops_fact(rows, paths)
      },
      %{
        icon: :marketplace,
        name: "Allegro",
        key: "**Pojedyncze karty i używane, od wielu sprzedawców naraz**",
        line: "Zły wybór, gdy sprzedawcy nie sprawdzisz — opis bywa zdjęciem katalogowym.",
        fact:
          "Ochrona Kupujących zwraca **do 20 000 zł**, gdy sprzedający nie rozwiąże " <>
            "problemu, i **nie zawsze całość** ceny."
      },
      %{
        icon: :chain,
        name: "Sieć i dyskont",
        key: "**Karty w cenie z gazetki, bez czekania na paczkę**",
        line: "Zły wybór, gdy potrzebujesz konkretnego zestawu — półka zależy od dostawy.",
        fact: retail_fact(retail)
      },
      %{
        icon: :league,
        name: "Sklep z ligą",
        key: "**Stół do grania i ludzie, którzy wytłumaczą zasady**",
        line: "Zły wybór, gdy chcesz tylko kupić — liczy się stół i ludzie, nie magazyn.",
        fact:
          "Prerelease i turnieje dla początkujących: " <>
            ArticleText.link("Event Locator", @events_locator) <> " pokaże, co jest blisko."
      },
      %{
        icon: :auction,
        name: "Cardmarket",
        key: "**Pojedyncze karty: wybór, stan i język**",
        line: "Zły wybór, gdy chcesz zapakowany produkt — sealed kupisz w sklepie.",
        fact: cards_fact(rows, paths)
      },
      %{
        icon: :abroad,
        name: "Sklep za granicą",
        key: "**Produkty, których w Polsce brakuje, i wydania, których tu nie ma**",
        line: "Zły wybór, gdy liczy się czas — paczka i zwrot idą dłużej.",
        fact: abroad_fact(rows, paths)
      }
    ]
  end

  # The specialist shops' figure: the cheapest booster a Polish shop sells and
  # the delivery floor under it. The count of stocked shops is the chip above
  # and does not need saying twice in one screen.
  defp shops_fact(%{domestic: 0}, _paths),
    do: "Dziś nie mamy w ofercie żadnego polskiego sklepu."

  defp shops_fact(%{cheapest_booster: nil} = rows, _paths) do
    "Towar ma dziś **#{Format.number(rows.stocked)} " <>
      ArticleText.plural(rows.stocked, ["sklep", "sklepy", "sklepów"]) <>
      "**; boostera nie mamy dziś w ofercie."
  end

  defp shops_fact(%{cheapest_booster: booster} = rows, paths) do
    "Booster **#{Format.price(booster.price)}** w #{shop_label(rows, booster.shop)}" <>
      delivery_clause(rows.delivery_from) <>
      "; " <>
      ArticleText.link("lista sklepów", paths.shops) <> "."
  end

  defp delivery_clause(%Decimal{} = price), do: ", dostawa od #{Format.price(price)}"
  defp delivery_clause(_unknown), do: ""

  defp shop_label(rows, key) do
    case Enum.find(rows.shops, &(&1.key == key)) do
      %{name: name} -> name
      nil -> to_string(key)
    end
  end

  # The chains' figure: today's leaflet deals. A day without one says what the
  # channel does owe the reader instead of advertising the gap: the shelf is
  # whatever the delivery brought, and the return right is the chain's own.
  defp retail_fact([]) do
    "Zwrotu w salonie nie ma z ustawy — zależy od sieci, a kartę kupisz, gdy trafi na półkę."
  end

  defp retail_fact(deals) do
    count = length(deals)

    "Dziś **#{Format.number(count)} " <>
      ArticleText.plural(count, ["oferta", "oferty", "ofert"]) <>
      "** z gazetek sieci, dopóki trwają."
  end

  # The single cards' figure: every card a shop has in stock today, counted by
  # the cards list, and the Trustee guide those cards' platform uses.
  defp cards_fact(rows, paths) do
    "Zanim kupisz, porównaj kartę z cenami sklepów: " <>
      ArticleText.link(Format.number(rows.cards_in_stock) <> " kart", paths.cards) <>
      " · Trustee trzyma pieniądze do potwierdzenia odbioru **przy śledzonej " <>
      "przesyłce**: " <> ArticleText.link("co chroni kupującego", paths.cardmarket) <> "."
  end

  # The shops abroad: how many deliver to Poland and the lowest delivery among
  # them.
  defp abroad_fact(%{abroad: 0}, _paths) do
    "Dziś żaden sklep z zagranicy nie wysyła do Polski z ceną dostawy."
  end

  defp abroad_fact(%{abroad_shops: []} = rows, _paths) do
    "Do Polski wysyła **#{Format.number(rows.abroad)}** " <>
      abroad_noun(rows.abroad) <> "; ceny dostawy nie znamy."
  end

  defp abroad_fact(%{abroad: count, abroad_shops: [%{delivery: delivery} | _]} = rows, paths) do
    "Do Polski wysyła **#{Format.number(count)}** #{abroad_noun(count)}; " <>
      "dostawa od **#{Format.price(delivery)}**; " <>
      ArticleText.link("sklepy z zagranicy", paths.shops) <>
      "." <>
      import_sentence(rows.abroad_shops, paths)
  end

  # A shop outside the EU sends a parcel through customs: the row says which
  # one, and the figure names the duty and the VAT it brings.
  defp import_sentence(shops, paths) do
    if Enum.any?(shops, &(&1.country not in @eu_countries)) do
      " Sklep spoza UE to import: doliczysz do niego " <>
        ArticleText.link("cło i VAT", paths.abroad) <> "."
    else
      ""
    end
  end

  # A real photograph of a table at a tournament: the league point's picture.
  defp league_photo do
    {:photos,
     %{
       class: "article-photos-league",
       items: [
         %{
           src: "/images/guides/pyrkon-2022.webp",
           alt:
             "Gracze siedzą przy stołach z matami do gry na stoisku Pokémon TCG na Pyrkonie " <>
               "w Poznaniu."
         }
       ],
       caption: [
         "Przy tych stołach na Pyrkonie w Poznaniu w 2022 roku grało się także " <>
           "pierwszy raz."
       ],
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
       "Kolejność: liczba produktów na stanie. Cena polskiego sklepu bez dostawy, " <>
         "zagranicznego z wysyłką."},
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
               line: import_line(row.country),
               cells: [delivery_cell(row.delivery)]
             }
           end)
       }},
      more_shops(length(rows.abroad_shops) - length(shown), paths)
    ]
  end

  defp import_line(country) when country in @eu_countries, do: nil
  defp import_line(_country), do: "spoza UE: cło i VAT"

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
     "**Pojedyncze karty** ma dziś tylko " <>
       name <> "; cenę zobaczysz na stronie karty."}
  end

  defp singles(%{singles_names: names}) do
    {:p,
     "**Pojedyncze karty** mają dziś " <>
       Enum.join(names, ", ") <> "; cenę zobaczysz na stronie karty."}
  end

  # 3. One card against the packs that hold it, on the read's own example: the
  # newest set whose own pull rates are recorded, so the odds and the cost are
  # real. A page whose read has no such set renders no section at all.
  defp chase_section(nil, _paths, _prices), do: nil

  defp chase_section(chase, paths, prices) do
    [
      {:h2, "Jedna karta czy otwieranie boosterów"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje jej wylosowanie, " <>
         "a ile ona sama.** Bierzemy najnowszy set, którego szanse znamy: #{chase.set}. " <>
         "Szansa na kartę tej rzadkości (#{Rarities.label(chase.card.rarity)}) to " <>
         "**1 na #{Format.number(chase.packs)}** boosterów."},
      chase_compare(chase),
      {:p, chase_note(chase)},
      booster_sentence(prices, paths)
    ]
    |> Enum.reject(&is_nil/1)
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

  defp chase_note(chase) do
    "Koszt wylosowania **#{Format.price(chase.cost)}** przy cenie karty " <>
      "**#{Format.price(chase.card.price)}**: kup kartę. Otwieranie ma sens tylko wtedy, " <>
      "gdy samo w sobie jest celem. Karta to trend Cardmarket, booster — najtańsza oferta " <>
      "polskiego sklepu; obie bez dostawy."
  end

  # The price per booster of every kind whose contents the catalogue knows, as
  # one sentence under the chase comparison: a section of its own drew bars for
  # numbers the catalogue does not have yet, so the sentence carries them.
  defp booster_sentence(%{tiles: tiles}, paths) do
    priced = Enum.filter(tiles, &(&1.boosters && &1.boosters > 0))

    case per_booster_text(priced) do
      nil ->
        nil

      text ->
        {:p,
         text <>
           " Rodzaje opakowań opisuje " <>
           ArticleText.link("Ile kosztuje booster Pokémon", paths.boosters) <> "."}
    end
  end

  # Only a kind whose contents the catalogue knows gives a per-booster price
  # worth comparing: a page that knows nothing but the booster's own price has
  # no comparison to make, so nothing is printed.
  defp per_booster_text([]), do: nil

  defp per_booster_text([%{kind: :booster}]), do: nil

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
    ] ++ basket_blocks(rows) ++ delivery_lessons(rows)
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

  # The basket's payoff, and only when the arithmetic earns it: a delivery
  # above half the product's price doubles what one booster costs.
  defp delivery_lessons(%{cheapest: nil}), do: []

  defp delivery_lessons(rows) do
    cheapest = rows.cheapest
    shop = Enum.find(rows.shops, &(&1.key == cheapest.shop))

    case shop && shop.delivery_from do
      %Decimal{} = delivery ->
        if Decimal.compare(delivery, Decimal.div(cheapest.price, 2)) == :gt do
          [
            {:p,
             "Dostawa kosztuje więcej niż połowę boostera: jeden kup na miejscu, a większe " <>
               "zamówienie dołóż do progu darmowej dostawy."}
          ]
        else
          []
        end

      _unknown ->
        []
    end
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
      {:p, "**Sklep, którego nie znasz, sprawdź przed zapłatą.**"},
      {:marks,
       [
         %{
           icon: :document,
           title: "Firma i rejestr",
           text:
             "Sklep musi podać firmę i numer, pod którym jest zarejestrowana — w praktyce " <>
               "NIP albo KRS. Sprawdź go w CEIDG (działalność) albo w KRS (spółka)."
         },
         %{
           icon: :calendar,
           title: "Termin",
           text:
             "Sklep musi przed zamówieniem podać termin realizacji. Szukaj daty, nie słowa „szybko”."
         },
         %{
           icon: :card,
           title: "Płatność",
           text:
             "**To nasza rada: płać przez platformę, która cię chroni.** Allegro zwraca do " <>
               "20 000 zł, " <>
               "gdy sprzedający nie rozwiąże problemu, a Cardmarket trzyma pieniądze przy " <>
               "śledzonej przesyłce."
         },
         %{
           icon: :parcel,
           title: "Gdy paczka nie przyjdzie",
           text:
             "Sprzedawca ma 30 dni na wydanie rzeczy, chyba że umówiliście się inaczej. Gdy " <>
               "minie, wyznacz dodatkowy termin; jeśli i w nim nie wyda, możesz odstąpić od " <>
               "umowy. Reklamację rozpatruje w 14 dni, a brak odpowiedzi znaczy, że ją uznał. " <>
               "Za paczkę w drodze odpowiada on, chyba że sam wybrałeś przewoźnika."
         }
       ]}
    ]
  end

  # 6. A sealed box and an opened one: the same right, a different amount back.
  defp return_section do
    [
      {:h2, "Zwrot zafoliowanego pudełka"},
      {:p,
       "**Pudełko kupione przez internet odeślesz bez podania przyczyny. Masz 14 dni na " <>
         "odstąpienie od otrzymania paczki, a na odesłanie kolejne 14 dni od złożenia " <>
         "oświadczenia. Odesłanie płacisz ty, chyba że sklep zgodził się je ponieść albo nie " <>
         "powiedział, że jest po twojej stronie.**"},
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
       "**Otwarte pudełko też odeślesz, ale sklep może obniżyć kwotę zwrotu.** Możesz " <>
         "obejrzeć towar tak, jak w sklepie; otwarcie boosterów to już korzystanie i za nie " <>
         "odpowiadasz. Przeczytaj, co sklep pisze o otwartych pudełkach. **Wyjątek dotyczy " <>
         "towaru, którego po otwarciu nie można zwrócić ze względu na zdrowie lub higienę:** " <>
         "UOKiK podaje soczewki kontaktowe, a kart tam nie wymieniono. Sklep musi powiedzieć, " <>
         "kiedy zwrot nie przysługuje; jeśli nie podał prawa odstąpienia, nie odpowiadasz za " <>
         "zmniejszenie wartości towaru."}
    ]
  end

  # 7. A pre-order's calendar (only while a premiere is still ahead), the
  # reprint note, and today's leaflets when there are any.
  defp preorder_section(data) do
    [
      {:h2, preorder_title(data.retail)},
      {:p,
       "**W przedsprzedaży kupujesz termin, a nie towar.** Sprawdź premierę i termin " <>
         "realizacji, żeby wiedzieć, czy zdążysz na swoje granie. **Data z przedsprzedaży to " <>
         "wasz umówiony termin:** gdy minie, wyznacz sklepowi dodatkowy czas, a jeśli i wtedy " <>
         "nic nie przyjdzie, możesz odstąpić od umowy."},
      timeline(%{set: data.prices.newest, premiere: data.premiere}),
      {:p,
       "**Dodruki.** Wydawca zaktualizował notatkę 26 maja 2026: popyt jest tak duży, że " <>
         "brakuje części produktów, a dodruki trafią do sprzedawców „tak szybko, jak to " <>
         "możliwe i z maksymalną wydajnością”. To zapowiedź, nie gwarancja terminu. Linię cen " <>
         "z ostatnich 30 dni znajdziesz na stronie produktu."},
      retail(data.retail)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp preorder_title([]), do: "Przedsprzedaż i dodruki"
  defp preorder_title(_deals), do: "Przedsprzedaż, dodruki i gazetki"

  defp timeline(%{premiere: nil}), do: nil

  defp timeline(%{set: set, premiere: %Date{} = premiere}) do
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
               text: "Premiera zestawu. Ta data to wasz umówiony termin wysyłki.",
               state: :hold
             },
             %{
               when: "Wysyłka",
               text: "Sklep wysyła zamówienie w terminie, który podał przed zakupem.",
               state: :hold
             },
             %{
               when: "14 dni",
               text: "Od otrzymania paczki masz 14 dni na odstąpienie.",
               state: :back
             }
           ]
         }
       ]
     }}
  end

  defp premiere_label(%Date{} = date), do: Format.date(date)

  # No current leaflet deal means no leaflet block: the heading loses the word
  # rather than the section advertising a gap.
  defp retail([]), do: nil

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
