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

  @description "Skala stanu, zdjęcia od sprzedawcy, opłaty i terminy na Cardmarket, Vinted, " <>
                 "OLX i Allegro oraz co zrobisz, gdy karta przyjdzie inna."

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
      {:sources, sources(), %{summary: "Źródła · czytane #{sources_read()}"}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Używana karta nie ma jednej ceny. Sprawdź trend i ceny sklepów na jej stronie, " <>
      "poproś o pięć zdjęć, poznaj terminy platform — u osoby prywatnej nie masz praw " <>
      "konsumenta."
  end

  # The opening figure: what "stan" means, which is the whole subject of a used
  # card's price, drawn as the three marks a photograph can hide.
  defp opening_figure do
    [
      wear_diagram(),
      {:caption, "Róg, rysa i załamanie: te trzy ślady decydują o cenie karty z ogłoszenia."}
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
      {:h2, "Najpierw cena, potem ogłoszenie"},
      {:steps, price_steps()},
      prices(data)
    ]
  end

  defp price_steps do
    [
      %{
        title: "Znajdź kartę i jej trend",
        text:
          "Wpisz kartę w wyszukiwarkę albo zeskanuj; na górze jej strony jest trend bez " <>
            "dostawy."
      },
      %{
        title: "Ceny sklepów i ocena",
        text:
          "Cena sklepu z dostawą jest odniesieniem; gdy polskiego sklepu nie ma — trend bez " <>
            "dostawy."
      },
      %{
        title: "Dobra cena",
        text:
          "Dobrze: 5% poniżej odniesienia i trendu. Drogo: 10% powyżej albo więcej niż " <>
            "najlepsza oferta sklepu."
      }
    ]
  end

  defp prices(%{spread: nil}) do
    {:p,
     "**Dziś żadna angielska karta nie ma ceny w sklepie**, więc nie mamy liczby, do której " <>
       "przyłożyć cenę z ogłoszenia."}
  end

  # One sentence for the three figures the spread says: the same numbers the
  # chips showed, without three boxes on a phone.
  defp prices(data) do
    spread = data.spread

    {:p,
     "**Mediana #{Format.price(spread.median)}** z #{Format.cards_of(spread.count)}; 9 na 10 " <>
       "kosztuje najwyżej #{Format.price(spread.ninetieth)}, najdroższa " <>
       "#{Format.price(spread.max)} — #{where(data.basis)}, bez dostawy."}
  end

  # 2. The seven grades, and the four sentences that decide most disputes.
  defp condition_section(data) do
    [
      {:h2, "Skala stanu, którą posługują się sprzedawcy"},
      {:p,
       "**Siedem skrótów Cardmarket: między NM i EX leży często większość ceny.** W " <>
         "ogłoszeniach bywają używane luźno."},
      {:scale_rows, scale_rows()},
      {:p, "**Cztery zdania, które rozstrzygają większość sporów.**"},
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
      %{label: "GD", level: 4, text: "Po długim turnieju bez koszulek; nazwa myli."},
      %{
        label: "LP",
        level: 5,
        text: "Długo używana bez koszulek; w koszulce legalna w turnieju."
      },
      %{label: "PL", level: 6, text: "Najgorzej, jak może wyglądać zwykle używana karta."},
      %{label: "PO", level: 7, text: "Dosłownie zniszczona."}
    ]
  end

  # The scale's own caveat and the note the card page prints at an offer, in one
  # paragraph: both say what binds the seller rather than what a grade is called.
  defp deciding_sentences do
    [
      "Wiek karty nic nie zmienia: dwudziestoletnia ma te same kryteria.",
      "Rysy na powierzchni to najwyżej GD.",
      "Zmętnienie powierzchni (clouding) wyklucza NM.",
      "Białe brzegi to PO, a poprawiane pisakiem też — Cardmarket nazywa to oszustwem."
    ]
  end

  # The scale's caveat, the offer note and the grading scale, in one paragraph.
  defp scale_note(%{grading_path: path}) when is_binary(path) do
    "**To skala jednego serwisu, nie przepis:** wiąże cię ogłoszenie, a sprzedawca, który " <>
      "zataił wadę, odpowiada. **Notka przy ofercie** mówi, jaki wariant i stan podał sklep. " <>
      "**Karty w gradingu** mają osobną skalę; " <>
      "oznaczenie typu PSA 9 prowadzi do " <>
      ArticleText.link("przewodnika po gradowaniu", path) <> "."
  end

  defp scale_note(_data) do
    "**To skala jednego serwisu, nie przepis.** Wiąże cię ogłoszenie; sprzedawca, który " <>
      "zataił wadę, odpowiada. **Notka przy ofercie** mówi, jaki wariant i stan podał sklep. " <>
      "**Karty w gradingu** mają osobną skalę."
  end

  # 3. The five photographs, and what to do when they do not come.
  defp photos_section do
    [
      {:h2, "Co wysłać sprzedawcy, zanim zapłacisz"},
      {:p, "**Poproś o pięć zdjęć w dziennym świetle, zamiast wierzyć opisowi.**"},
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
        text: "Napisz, że chcesz zobaczyć tył i rogi; droższą niż booster box pokażą na wideo."
      },
      %{
        title: "Porównaj wydruk",
        text: "Zestaw zdjęcie ze stroną karty: akcent, krój pisma, szerokość ramki."
      }
    ]
  end

  # 4. Where the card comes from, and what each place does after the payment.
  defp channels_section(data) do
    [
      {:h2, "Gdzie kupujesz i co ci to daje"},
      {:p,
       "**To, gdzie kupujesz, decyduje, co zrobisz, gdy karta przyjdzie zła:** poza " <>
         "platformą zostają czat i Kodeks cywilny."},
      buy_lanes(),
      {:compare_list,
       %{
         columns: ["Opłata kupującego", "Zgłoszenie złej karty", "Poza platformą"],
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
        cells: [
          "Trustee Service: osobna opłata",
          "najpierw sprzedawca, potem support",
          "bez Trustee pieniądze nie czekają"
        ]
      },
      %{
        icon: :marketplace,
        name: "Vinted",
        cells: ["zwykle 5% + 2,90 zł", "2 dni od doręczenia", "bez „Kup teraz” brak ochrony"]
      },
      %{
        icon: :shop,
        name: "OLX",
        cells: ["w opłacie serwisowej", "48 godzin od odbioru", "poza Przesyłką brak Pakietu"]
      },
      %{
        icon: :shop,
        name: "Allegro i Allegro Lokalnie",
        cells: ["bez opłaty dla kupującego", "1 godzina–2 lata", "poza Allegro i gotówka"]
      },
      %{
        icon: :forum,
        name: "Grupa na Facebooku i giełda",
        cells: ["brak", "brak terminów", "umowa i Kodeks cywilny"]
      }
    ]
  end

  defp buy_lanes do
    {:diagram,
     %{
       kind: :buy_lanes,
       numbered: false,
       labels: ["Platforma", "Poza nią", "Osobiście"],
       title: "Trzy światy po zapłacie",
       description:
         "Trzy panele: paczka w platformie, czat poza platformą i karta w ręku przed " <>
           "zapłatą.",
       callouts: []
     }}
  end

  # What the rows cannot hold: the two links and the shop's own rights.
  defp channels_note(data) do
    "**Vinted** przyjmuje zwrot, gdy przedmiot różni się od opisu; wysyłkę zwrotną płacisz " <>
      "ty. **Grupa** wymaga sprawdzenia historii sprzedawcy i płatności po obejrzeniu karty. " <>
      "**Sklep** daje paragon i rękojmię; ceny w " <>
      link(data.where_to_buy_path, "przewodniku po sklepach") <>
      ", ochrona na Cardmarkecie w " <>
      link(data.cardmarket_path, "przewodniku po Cardmarkecie") <> "."
  end

  defp singles_block(%{singles_shops: []}) do
    {:p,
     "**Pojedyncze karty w sklepach.** Dziś żaden polski sklep nie ma na stanie " <>
       "pojedynczych kart; jeśli kartę sprzedaje sklep z zagranicy, strona karty pokaże " <>
       "jego cenę i dostawę."}
  end

  defp singles_block(data) do
    [
      {:p, "**Pojedyncze karty w sklepach.** Cena na stronie karty jest bez dostawy."},
      {:shops, data.singles_shops, %{more: @shops_more}}
    ]
  end

  # 5. The traps: three of them Cardmarket's own, the rest our practice.
  defp traps_section do
    [
      {:h2, "Pułapki, które widać w ogłoszeniu"},
      {:p,
       "**Siedem rzeczy do sprawdzenia przed przelewem.** Fałszywki, poprawiane brzegi " <>
         "i zgrzane paczki opisuje Cardmarket; reszta to wskazówki tego przewodnika."},
      {:list, traps()}
    ]
  end

  defp traps do
    [
      "**Zdjęcie katalogowe.** Skan albo render? Karty nie widziałeś — poproś o zdjęcie.",
      "**„NM” bez zdjęcia tyłu.** Traktuj jak EX: bez tyłu nie sprawdzisz białych kropek " <>
        "ani brzegów.",
      "**Karta czyszczona albo prasowana.** Patrz pod światło: falowany karton, jaśniejsze " <>
        "miejsce.",
      "**Zestawy i „mystery bundle”.** Policz kartę za kartę; energie i trenerzy niewiele " <>
        "ważyły.",
      "**Cena dużo niższa niż mediana.** To prawie zawsze inna karta, język albo stan.",
      "**Fałszywki.** Akcent w „Pokémon”, symbol energii, ramka i krój pisma jak na stronie " <>
        "karty; „2nd edition” nie istnieje.",
      "**Resealed.** Ślady po zgrzewie, bąble przy szwie, inny rok w copyright, brak znaku " <>
        "wodnego."
    ]
  end

  # 6. The seller decides the rights, question by question.
  defp seller_section do
    [
      {:h2, "Osoba prywatna czy sklep"},
      {:p,
       "**Cztery pytania z odpowiedzią „tak” albo „nie”; wszystko zależy od tego, kto " <>
         "sprzedaje.**"},
      {:table, ["Pytanie", "Osoba prywatna", "Sklep"], seller_rows(), :prose},
      {:p,
       "U osoby prywatnej nie jesteś konsumentem. **Rękojmia** to odpowiedzialność za wadę " <>
         "karty: obniżenie ceny albo zwrot, chyba że sprzedawca wymieni kartę lub wadę " <>
         "usunie. **Między osobami prywatnymi można ją wyłączyć** (art. 558 § 1 Kodeksu " <>
         "cywilnego)."},
      {:list, seller_bullets()}
    ]
  end

  # The four questions as a table: the same answers the cards carried, one row
  # a question, so the pair does not cost a card each.
  defp seller_rows do
    [
      [
        "Zwrot bez powodu",
        "**Nie** — to nie zakup konsumencki",
        "**Tak** — 14 dni przy zakupie na odległość"
      ],
      [
        "Koszt odesłania",
        "**Nie dotyczy** — zwrotu nie ma",
        "**Tak** — chyba że sklep zgodził się zapłacić"
      ],
      [
        "Rękojmia za wadę",
        "**Tak** — 2 lata od wydania",
        "**Tak** — 2 lata od wydania"
      ],
      [
        "Wyłączenie w ogłoszeniu",
        "**Tak** — art. 558 § 1",
        "**Nie** — poza wyjątkami z ustawy"
      ]
    ]
  end

  defp seller_bullets do
    [
      "Wyłączenie rękojmi nie działa, jeśli sprzedawca zataił wadę.",
      "Wadliwą kartę dostarczasz sprzedawcy na jego koszt, a reklamacja nie wymaga paragonu."
    ]
  end

  # 7. The card came wrong: the platform's window first, the statute after it.
  defp wrong_card_section do
    [
      {:h2, "Karta przyszła inna"},
      {:p,
       "**Zdjęcia paczki przed otwarciem i karty w tym samym świetle; problem zgłoś " <>
         "w oknie platformy, o stan spieraj się potem.**"},
      {:deadlines, %{title: "Terminy na zgłoszenie złej karty", paths: claim_deadlines()}},
      {:p, "Pomarańczowy — termin platformy; zielony — prawo, które masz niezależnie."},
      {:p,
       "**Allegro.** 7 dni na problem z przesyłką, 14 dni na pozostałe zgłoszenia; na " <>
         "Allegro Lokalnie wniosek od 14 dni do 2 lat. **Pakiet Ochronny OLX nie zastępuje " <>
         "ochrony prawnej**: jego decyzja nie przesądza o rękojmi ani o zgodności towaru " <>
         "z umową."}
    ]
  end

  defp claim_deadlines do
    [
      deadline("Vinted", "2 dni", "od doręczenia: „Mam problem”", :act),
      deadline("OLX", "48 h", "od odbioru w Pakiecie Ochronnym", :act),
      deadline("Allegro", "1 h–2 lata", "od zakupu na zgłoszenie", :act),
      deadline("Rękojmia", "2 lata", "od wydania, gdy wada się ujawni", :back)
    ]
  end

  defp deadline(label, when_text, text, state) do
    %{label: label, steps: [%{when: when_text, text: text, state: state}]}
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
      {"UOKiK: czy jestem konsumentem",
       "https://prawakonsumenta.uokik.gov.pl/pytania-i-odpowiedzi/zagadnienia-ogolne"},
      {"UOKiK: niezgodność towaru z umową",
       "https://prawakonsumenta.uokik.gov.pl/reklamacja/niezgodnosc/"},
      {"Kodeks cywilny, tekst jednolity",
       "https://api.sejm.gov.pl/eli/acts/DU/2026/795/text.pdf"},
      {"Ustawa o prawach konsumenta, tekst jednolity",
       "https://api.sejm.gov.pl/eli/acts/DU/2020/287/text.pdf"}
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
  defp where(:shops), do: "ceny polskich sklepów"
  defp where(_abroad), do: "ceny sklepów z zagranicy"

  # A tile's price basis: a Polish shop's price is without delivery, an abroad
  # price carries it when a Polish shop stocks the card, else the card page
  # prints it beside the price.

  defp link(path, label) when is_binary(path), do: ArticleText.link(label, path)
  defp link(_path, label), do: label
end
