defmodule TcgCheapWeb.Articles.Poland.SecondHand do
  @moduledoc """
  Poland's "Używane karty Pokémon: jak kupić bez rozczarowania": the card page
  is the reference for a private seller's asking price, the seven Cardmarket
  grades and what each allows, the five photographs to ask a seller for, and
  what every platform does when the card arrives wrong.

  The example cards, their prices and the shops that price single cards come on
  every render from `TcgCheapWeb.Article.Rows.card_value/1` and the shop
  directory. The grades, the platforms' fees and deadlines and the consumer
  rules are the sources the page lists, read on one day, which the note names.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-14]
  @delivery_text %{delivery_from: "od %{price}", delivery_unknown: "ceny dostawy nie znamy"}
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @description "Skala stanu, zdjęcia od sprzedawcy, opłaty i terminy na Cardmarkecie, " <>
                 "Vinted, OLX i Allegro oraz co zrobić, gdy karta przyjdzie inna."

  @impl true
  def topic, do: :second_hand

  @impl true
  def slug, do: "uzywane-karty-pokemon"

  @impl true
  def title(_data), do: "Używane karty Pokémon: jak kupić bez rozczarowania"

  @impl true
  def description(_no_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region)

    %{
      today: rows.today,
      basis: rows.basis,
      spread: rows.spread,
      grading_path: Paths.page_path(region, {:article, :grading}),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy}),
      cardmarket_path: Paths.page_path(region, {:article, :cardmarket_guarantee}),
      singles_shops: singles_shops(region),
      facts_checked_on: @facts_checked_on
    }
  end

  # The home shops that price single cards: a shop's price is what a private
  # seller is compared with.
  defp singles_shops(region) do
    region.market
    |> ShopDirectory.directory()
    |> Map.fetch!(:shops)
    |> Enum.filter(&(&1.singles.in_stock > 0))
    |> Enum.sort_by(&{-&1.singles.in_stock, &1.name})
    |> Enum.take(10)
    |> Enum.map(&singles_shop_row/1)
  end

  defp singles_shop_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      note: loose_cards(shop.singles.in_stock),
      delivery: Layouts.delivery_price(%{delivery_from: shop.shipping_from}, @delivery_text),
      delivery_known?: shop.shipping_from != nil
    }
  end

  # The home page's cover: one of the example cards a reader looks up.
  @impl true
  def cover(%{cards: cards}) do
    case Enum.find(cards, & &1.image) do
      nil -> nil
      row -> %{picture: row.image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      opening_figure(),
      price_section(data),
      condition_section(data),
      photos_section(),
      channels_section(data),
      traps_section(),
      seller_section(),
      wrong_card_section(),
      {:h2, "Źródła"},
      {:sources, sources(),
       %{summary: "Źródła (#{length(sources())}) · sprawdzone #{sources_read()}"}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Używana karta nie ma jednej ceny, bo każda jest w innym stanie. Zanim zapłacisz, " <>
      "sprawdź cenę na stronie karty, poproś o pięć zdjęć i sprawdź, ile masz czasu " <>
      "na zgłoszenie problemu. Od osoby prywatnej kupujesz bez praw konsumenta."
  end

  # The opening figure: what "stan" means, which is the whole subject of a used
  # card's price, drawn as the three marks a photograph can hide.
  defp opening_figure do
    [
      wear_diagram(),
      {:caption,
       "Róg, rysa i załamanie: te trzy ślady najczęściej obniżają cenę karty z ogłoszenia."}
    ]
  end

  defp wear_diagram do
    {:diagram,
     %{
       kind: :card_wear,
       title: "Ślady zużycia",
       description:
         "Trzy panele: czysty róg obok rogu wytartego na biało, rysa na powierzchni " <>
           "i załamanie karty.",
       callouts: [
         "Róg: czysty albo wytarty na biało przy krawędzi.",
         "Rysa na powierzchni.",
         "Załamanie: linia przez całą kartę."
       ]
     }}
  end

  # 1. The card page as the reference for an asking price.
  defp price_section(data) do
    [
      {:h2, "Najpierw sprawdź cenę"},
      {:steps, price_steps()},
      prices(data)
    ]
  end

  defp price_steps do
    [
      %{
        title: "Znajdź kartę i jej trend",
        text:
          "Wpisz nazwę w wyszukiwarkę albo zeskanuj kartę. Trend bez dostawy jest na " <>
            "górze jej strony."
      },
      %{
        title: "Porównaj ze sklepami",
        text:
          "Ceny sklepów na stronie karty są bez dostawy. Porównując je z ogłoszeniem, " <>
            "dolicz wysyłkę po obu stronach."
      },
      %{
        title: "Dobra cena",
        text:
          "Dobra cena to 5% poniżej ceny sklepu albo trendu, droga — 10% powyżej. Trend " <>
            "nie uwzględnia stanu, więc karta gorsza niż NM powinna kosztować mniej."
      }
    ]
  end

  defp prices(%{spread: nil}) do
    {:p,
     "Dziś żaden sklep nie ma ceny angielskiej karty, więc nie mamy z czym porównać " <>
       "ogłoszenia."}
  end

  # One sentence for the three figures the spread says: the same numbers the
  # chips showed, without three boxes on a phone.
  defp prices(data) do
    spread = data.spread

    {:p,
     "**Większość kart jest warta niewiele:** połowa z " <>
       Format.cards_of(spread.count) <>
       " na stanie w polskich sklepach kosztuje najwyżej " <>
       Format.whole_price_ceiling(spread.median) <>
       ". Dziewięć na dziesięć kosztuje najwyżej #{Format.price(spread.ninetieth)}, " <>
       "najdroższa #{Format.price(spread.max)}; to #{where(data)}, bez dostawy."}
  end

  # 2. The seven grades, and the four sentences that decide most disputes.
  defp condition_section(data) do
    [
      {:h2, "Skala stanu: od M do PO"},
      {:p,
       "Sprzedawcy opisują stan siedmioma skrótami z Cardmarketu. Gdy stan się nie " <>
         "zgadza, Cardmarket proponuje zwrot 10% wartości produktu za każdy stopień " <>
         "różnicy; to propozycja, nie reguła."},
      {:scale_rows, scale_rows()},
      {:p, "Do tego cztery reguły Cardmarketu:"},
      {:list, deciding_sentences()},
      {:p, scale_note(data)}
    ]
  end

  # The seven grades as seven rows: the label, a track that fills towards PO,
  # and that grade's own definition on the same row. The worn edge grows with
  # the track, so the ladder needs no card artwork and no separate callouts.
  defp scale_rows do
    [
      %{label: "M", level: 1, text: "Idealna, bez wymówek."},
      %{
        label: "NM",
        level: 2,
        text: "Nigdy nie grana bez koszulek; na brzegu kilka białych kropek."
      },
      %{label: "EX", level: 3, text: "Po kilku grach bez koszulek."},
      %{
        label: "GD",
        level: 4,
        text: "Po długim turnieju bez koszulek; nazwa myli."
      },
      %{
        label: "LP",
        level: 5,
        text: "Długo używana bez koszulek; w koszulce wciąż dopuszczona do turnieju."
      },
      %{label: "PL", level: 6, text: "Najgorzej, jak może wyglądać zwykle używana karta."},
      %{label: "PO", level: 7, text: "Dosłownie zniszczona."}
    ]
  end

  # The scale's own caveat and the note the card page prints at an offer, in one
  # paragraph: both say what binds the seller rather than what a grade is called.
  defp deciding_sentences do
    [
      "Wiek nie ma znaczenia: kartę sprzed dwudziestu lat ocenia się tak samo.",
      "Rysy na powierzchni to najwyżej GD.",
      "Zmętnienie powierzchni (clouding) wyklucza NM.",
      "Brzegi wybielone na całej długości to PO, a poprawiane pisakiem też — Cardmarket " <>
        "nazywa to oszustwem."
    ]
  end

  # The scale's caveat, the offer note and the grading scale, in one paragraph.
  defp scale_note(%{grading_path: path}) when is_binary(path) do
    "**To skala jednego serwisu, nie przepis.** Liczy się to, co obiecywało ogłoszenie, " <>
      "a sprzedawca, który świadomie zataił wadę, za nią odpowiada. Przy ofercie sklepu " <>
      "na stronie karty zobaczysz wariant i stan, jeśli sklep je podał. Karta w slabie, " <>
      "z oceną typu PSA 9, ma osobną skalę: opisuje ją " <>
      ArticleText.link("przewodnik po gradowaniu", path) <> "."
  end

  defp scale_note(_data) do
    "**To skala jednego serwisu, nie przepis.** Liczy się to, co obiecywało ogłoszenie, " <>
      "a sprzedawca, który świadomie zataił wadę, za nią odpowiada. Przy ofercie sklepu " <>
      "na stronie karty zobaczysz wariant i stan, jeśli sklep je podał. Karta w slabie, " <>
      "z oceną typu PSA 9, ma osobną skalę."
  end

  # 3. The five photographs, and what to do when they do not come.
  defp photos_section do
    [
      {:h2, "O jakie zdjęcia poprosić, zanim zapłacisz"},
      {:p, "Nie wierz samemu opisowi: poproś o pięć zdjęć w dziennym świetle."},
      photo_set(),
      {:steps, photo_steps()}
    ]
  end

  defp photo_set do
    {:diagram,
     %{
       kind: :photo_set,
       numbered: false,
       labels: ["Przód", "Tył", "Rogi", "Światło", "Holo"],
       title: "Pięć zdjęć, o które prosisz",
       description:
         "Pięć ramek: przód karty, tył, zbliżenie rogu, powierzchnia w ukośnym świetle " <>
           "i holo pod skosem.",
       callouts: []
     }}
  end

  defp photo_steps do
    [
      %{
        title: "Poproś wprost",
        text:
          "Napisz, że chcesz zobaczyć tył i rogi. Przy karcie droższej niż booster box " <>
            "poproś o krótkie wideo."
      },
      %{
        title: "Porównaj wydruk",
        text: "Porównaj zdjęcie ze stroną karty: akcent w nazwie, krój pisma, szerokość ramki."
      }
    ]
  end

  # 4. Where the card comes from, and what each place does after the payment.
  defp channels_section(data) do
    [
      {:h2, "Gdzie kupujesz i co ci to daje"},
      {:p,
       "Od miejsca zakupu zależy, co zrobisz, gdy karta przyjdzie zła. Poza platformą " <>
         "zostaje ci rozmowa ze sprzedawcą i Kodeks cywilny."},
      buy_lanes(),
      {:compare_list,
       %{
         columns: ["Ile dopłacasz", "Gdy karta przyjdzie zła", "Poza platformą"],
         rows: platform_rows()
       }},
      {:note, channels_note(data)},
      singles_block(data)
    ]
  end

  defp platform_rows do
    [
      %{
        icon: :auction,
        name: "Cardmarket",
        logo: "/images/brands/cardmarket.png",
        cells: [
          "Trustee Service: 0,5–1% wartości kart w zamówieniu",
          "najpierw sprzedawca, potem support",
          "płacisz Cardmarketowi, nie sprzedawcy"
        ]
      },
      %{
        icon: :marketplace,
        name: "Vinted",
        logo: "/images/brands/vinted.svg",
        cells: [
          "zwykle 5% + 2,90 zł",
          "2 dni od powiadomienia Vinted o doręczeniu",
          "bez „Kup teraz” nie ma ochrony"
        ]
      },
      %{
        icon: :shop,
        name: "OLX",
        logo: "/images/brands/olx.svg",
        cells: ["w opłacie serwisowej", "48 h od odbioru", "bez Przesyłki OLX nie ma Pakietu"]
      },
      %{
        icon: :marketplace,
        name: "Allegro",
        logo: "/images/brands/allegro.svg",
        cells: ["bez opłaty", "od 1 h do 2 lat od zakupu", "płatność poza Allegro lub gotówką"]
      },
      %{
        icon: :local,
        name: "Allegro Lokalnie",
        logo: "/images/brands/allegro-lokalnie.png",
        cells: [
          "bez opłaty",
          "od 14 dni do 2 lat, przy Kup teraz lub licytacji",
          "płatność poza Allegro lub gotówką"
        ]
      },
      %{
        icon: :forum,
        name: "Grupa na Facebooku i giełda",
        logo: "/images/brands/facebook.png",
        cells: ["nic", "nie ma terminów", "umowa i Kodeks cywilny"]
      }
    ]
  end

  defp buy_lanes do
    {:diagram,
     %{
       kind: :buy_lanes,
       numbered: false,
       labels: ["Platforma", "Poza nią", "Osobiście"],
       title: "Trzy sposoby zakupu",
       description:
         "Trzy panele: paczka w platformie, czat poza platformą i karta w ręku przed " <>
           "zapłatą.",
       callouts: []
     }}
  end

  # What the rows cannot hold: the two links and the shop's own rights.
  defp channels_note(data) do
    "**Vinted** przyjmuje zwrot, gdy przedmiot znacznie różni się od opisu; wysyłkę " <>
      "zwrotną płacisz ty, chyba że umówicie się inaczej. **Na grupie** płać dopiero " <>
      "po obejrzeniu karty i sprawdzeniu sprzedawcy. **Sklep** odpowiada przez 2 lata za " <>
      "niezgodność towaru z umową. Na **Cardmarkecie** 14 dni na odstąpienie od otrzymania " <>
      "masz tylko wtedy, gdy sprzedaje firma, a ty albo sprzedawca jesteście z UE. Ceny " <>
      "porównasz w " <>
      link(data.where_to_buy_path, "przewodniku po sklepach") <>
      ", a ochronę na Cardmarkecie opisuje " <>
      link(data.cardmarket_path, "przewodnik po Cardmarkecie") <>
      "."
  end

  defp singles_block(%{singles_shops: []}) do
    {:p,
     "Dziś żaden polski sklep nie ma pojedynczych kart na stanie. Jeśli kartę sprzedaje " <>
       "sklep z zagranicy, jego cenę i dostawę zobaczysz na stronie karty."}
  end

  defp singles_block(%{singles_shops: [_one]} = data) do
    [
      {:p, "Pojedyncze karty ma dziś na stanie jeden polski sklep:"},
      {:shops, data.singles_shops, %{more: @shops_more}}
    ]
  end

  defp singles_block(data) do
    [
      {:p, "Pojedyncze karty mają dziś na stanie te polskie sklepy:"},
      {:shops, data.singles_shops, %{more: @shops_more}}
    ]
  end

  # 5. The traps: three of them Cardmarket's own, the rest our practice.
  defp traps_section do
    [
      {:h2, "Pułapki, które widać w ogłoszeniu"},
      {:p,
       "Sześć rzeczy sprawdź przed przelewem. Podróbki, poprawiane brzegi i ponownie " <>
         "zgrzane boostery opisuje Cardmarket, resztę dopisaliśmy my."},
      {:list, traps()}
    ]
  end

  defp traps do
    [
      "**Zdjęcie katalogowe i sam przód.** Ze zdjęcia z katalogu nic nie sprawdzisz. Bez " <>
        "tyłu traktuj kartę jak EX, bo nie widzisz białych kropek ani brzegów.",
      "**Karta czyszczona albo prasowana.** Obejrzyj ją pod światło: zdradzi ją " <>
        "pofalowany karton albo jaśniejsze miejsce.",
      "**Zestawy i „mystery bundle”.** Wyceń kartę po karcie; energie i trenerzy są " <>
        "zwykle warte grosze.",
      "**Cena dużo niższa niż trend tej karty.** Najczęściej to inna wersja, język albo " <>
        "stan.",
      "**Podróbki.** Porównaj ze stroną karty akcent w „Pokémon”, symbol energii, ramkę " <>
        "i krój pisma. Napisu „2nd edition” na oryginałach nie ma.",
      "**Ponownie zgrzane boostery (resealed).** Zdradzają je ślady po zgrzewie, " <>
        "rozciągnięta folia, przypalenie, inny rok w copyright i brak znaku wodnego."
    ]
  end

  # 6. The seller decides the rights, question by question.
  defp seller_section do
    [
      {:h2, "Od osoby prywatnej czy ze sklepu: twoje prawa"},
      {:table, ["Pytanie", "Osoba prywatna", "Sklep"], seller_rows(), :prose},
      {:p,
       "**Jak poznać, kto sprzedaje.** Na Vinted sprzedawca firmowy ma znaczek „Pro” przy " <>
         "nazwie i w ofercie. Na Allegro firma pokazuje w ofercie swoją nazwę, adres, NIP " <>
         "i numer KRS. Na Cardmarkecie sprzedawca jest oznaczony jako Private, Professional albo " <>
         "Power, a filtr po lewej zawęża oferty do wybranego typu."},
      {:p,
       "Kupując od osoby prywatnej, nie jesteś konsumentem. **Rękojmia** to " <>
         "odpowiedzialność sprzedawcy za wadę karty: możesz żądać obniżenia ceny albo " <>
         "zwrotu pieniędzy, chyba że sprzedawca wymieni kartę albo usunie wadę. **Między osobami prywatnymi można ją wyłączyć** (art. 558 § 1 " <>
         "Kodeksu cywilnego), chyba że sprzedawca świadomie zataił wadę. Wadliwą kartę " <>
         "odsyłasz mu na jego koszt. W sklepie jesteś konsumentem: **sklep odpowiada przez " <>
         "2 lata za niezgodność towaru z umową**, a reklamację złożysz w dowolnej formie " <>
         "i bez paragonu."}
    ]
  end

  # The four questions as a table: the same answers the cards carried, one row
  # a question, so the pair does not cost a card each.
  defp seller_rows do
    [
      [
        "Zwrot bez podania przyczyny",
        "**Nie** — to nie zakup konsumencki",
        "**Tak** — 14 dni na odstąpienie od otrzymania"
      ],
      [
        "Kto płaci za odesłanie",
        "**Nie dotyczy** — zwrotu nie ma",
        "**Ty** — chyba że sklep zgodził się zapłacić albo cię nie uprzedził"
      ],
      [
        "Gdy karta ma wadę",
        "**Tak** — rękojmia, 2 lata od wydania",
        "**Tak** — 2 lata za niezgodność z umową"
      ]
    ]
  end

  # 7. The card came wrong: the platform's window first, the statute after it.
  defp wrong_card_section do
    [
      {:h2, "Karta przyszła inna niż w ogłoszeniu"},
      {:p,
       "**Sfotografuj paczkę przed otwarciem, potem kartę.** Problem zgłoś w terminie " <>
         "platformy, o stan spieraj się później. **Vinted.** Zgłoś problem w ciągu " <>
         "2 dni od powiadomienia Vinted o doręczeniu. " <>
         "**OLX.** Zgłaszasz w 48 h od odbioru w Pakiecie Ochronnym; sprzedający ma 120 h " <>
         "na wyjaśnienia, a OLX rozstrzyga w 30 dni. Zwrot idzie na koszt sprzedającego."},
      {:p,
       "**Allegro.** Sprzedający ma 7 dni na problem z przesyłką i 14 dni na pozostałe " <>
         "zgłoszenia. Potem wnioskujesz o rekompensatę. Na Allegro Lokalnie wniosek " <>
         "składasz od 14 dni do 2 lat, tylko przy Kup teraz lub licytacji. **Pakiet Ochronny " <>
         "OLX nie zastępuje ochrony prawnej**: jego decyzja nie przesądza o rękojmi ani o " <>
         "zgodności towaru z umową."}
    ]
  end

  # The day every source below was read, so the list names its own date rather
  # than the day the page happens to render.
  defp sources_read, do: Format.date(@facts_checked_on)

  defp sources do
    [
      {"Cardmarket: skala stanu karty", "https://help.cardmarket.com/en/CardCondition"},
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Cardmarket: źle oceniony stan", "https://help.cardmarket.com/en/incorrect-card-grade"},
      {"Cardmarket: jak rozpoznać fałszywkę", "https://help.cardmarket.com/en/Counterfeits"},
      {"Vinted: opłata Vinted", "https://www.vinted.pl/help/342"},
      {"Vinted: zwrot przedmiotu", "https://www.vinted.pl/help/272-zwrot-przedmiotu"},
      {"Vinted: ochrona kupujących", "https://www.vinted.pl/our-platform"},
      {"OLX: terminy Pakietu Ochronnego",
       "https://pomoc.olx.pl/olxplhelp/s/article/terminy-zwi%C4%85zane-z-pakietem-ochronnym-V5-olx"},
      {"OLX: załącznik nr 8 – Pakiet Ochronny",
       "https://pomoc.olx.pl/olxplhelp/s/article/za%C5%82%C4%85cznik-nr-8-pakiet-ochronny-olx-V20-olx"},
      {"OLX: jak działa Przesyłka OLX",
       "https://pomoc.olx.pl/olxplhelp/s/article/jak-dzia%C5%82a-przesy%C5%82ka-olx-V1-olx"},
      {"OLX: co to jest Pakiet Ochronny",
       "https://pomoc.olx.pl/olxplhelp/s/article/co-to-jest-pakiet-ochronny-V14-olx"},
      {"Allegro: jak działa Ochrona Kupujących",
       "https://allegro.pl/pomoc/dla-kupujacych/allegro-ochrona-kupujacych/jak-dziala-allegro-ochrona-kupujacych-qzdAg2Klbsl"},
      {"Allegro: jak zgłosić problem z zakupem",
       "https://allegro.pl/pomoc/dla-kupujacych/problemy-transakcyjne/jak-zglosic-problem-z-zakupem-i-wyjasnic-go-ze-sprzedajacym-1nGAz9lDgT5"},
      {"Allegro Lokalnie: bezpieczne zakupy",
       "https://allegro.pl/pomoc/dla-kupujacych/zasady-i-bezpieczenstwo-na-allegro-lokalnie/bezpieczne-zakupy-i-sprzedaz-na-allegro-lokalnie-6Ma2lmb0BTZ"},
      {"Vinted: przewodnik dla sprzedawców Pro", "https://www.vinted.com/pro-guide"},
      {"Allegro: jak aktywować konto firmowe",
       "https://help.allegro.com/pl/sell/a/jak-aktywowac-konto-firmowe-LR8WwM867S9"},
      {"Cardmarket: przewodnik dla nowych użytkowników",
       "https://help.cardmarket.com/new-user-guide"},
      {"UOKiK: czy jestem konsumentem",
       "https://prawakonsumenta.uokik.gov.pl/pytania-i-odpowiedzi/zagadnienia-ogolne"},
      {"UOKiK: niezgodność towaru z umową",
       "https://prawakonsumenta.uokik.gov.pl/reklamacja/niezgodnosc/"},
      {"Kodeks cywilny, tekst jednolity",
       "https://api.sejm.gov.pl/eli/acts/DU/2026/795/text.pdf"},
      {"Ustawa o prawach konsumenta, Dz.U. 2026 poz. 1244",
       "https://isap.sejm.gov.pl/isap.nsf/download.xsp/WDU20260001244/T/D20261244L.pdf"}
    ]
  end

  # A shop's card count in the form its number governs.
  defp loose_cards(count),
    do:
      ArticleText.plural(count, [
        "1 pojedyncza karta",
        "#{Format.number(count)} pojedyncze karty",
        "#{Format.number(count)} pojedynczych kart"
      ])

  # The chips' prices are the market's own shops' when it has them, otherwise
  # the shops abroad that sell there.
  defp where(%{basis: :shops, singles_shops: [_one]}),
    do: "ceny jedynego polskiego sklepu z singlami"

  defp where(%{basis: :shops}), do: "ceny polskich sklepów z singlami"
  defp where(_abroad), do: "ceny sklepów z zagranicy"

  # A tile's price basis: a Polish shop's price is without delivery, an abroad
  # price carries it when a Polish shop stocks the card, else the card page
  # prints it beside the price.

  defp link(path, label) when is_binary(path), do: ArticleText.link(label, path)
  defp link(_path, label), do: label
end
