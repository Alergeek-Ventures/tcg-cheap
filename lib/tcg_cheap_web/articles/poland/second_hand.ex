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
      cards: Enum.take(rows.cards, 2),
      cards_path: rows.cards_path,
      scanner_path: rows.scanner_path,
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
      {:note, facts_note(data)},
      {:h2, "Źródła"},
      {:p, "Wszystkie źródła czytane #{sources_read()} roku."},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Używana karta nie ma jednej ceny. Sprawdź trend i sklepy na jej stronie, poproś " <>
      "sprzedawcę o pięć zdjęć, poznaj terminy platform i pamiętaj, że u osoby prywatnej " <>
      "nie masz praw konsumenta."
  end

  # The opening figure: what "stan" means, which is the whole subject of a used
  # card's price, drawn as the three marks a photograph can hide.
  defp opening_figure do
    [
      wear_diagram(),
      {:caption,
       "Ten sam róg, rysa i załamanie: te trzy ślady decydują o cenie karty z ogłoszenia."}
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
      {:p,
       "**Najpierw sprawdź kartę na jej stronie, a dopiero potem odpowiadaj na ogłoszenie.** " <>
         "Trend Cardmarket i ceny sklepów to odniesienie dla ceny z ogłoszenia."},
      {:steps, price_steps()},
      prices(data),
      examples(data)
    ]
  end

  defp price_steps do
    [
      %{
        title: "Znajdź kartę",
        text: "Wpisz ją w wyszukiwarkę albo użyj skanera."
      },
      %{
        title: "Trend Cardmarket",
        text: "Na górze strony karty jest trend bez dostawy, dla wszystkich języków i stanów."
      },
      %{
        title: "Ceny sklepów i ocena",
        text:
          "Niżej są ceny sklepów z dostawą i ocena oferty. Odniesieniem jest cena sklepu " <>
            "z dostawą, a gdy polskiego sklepu nie ma — trend bez dostawy."
      },
      %{
        title: "Dobra cena",
        text:
          "Co najmniej 5% poniżej odniesienia i co najmniej 5% poniżej trendu; więcej niż " <>
            "10% powyżej odniesienia to drogo."
      },
      %{
        title: "Drożej niż w sklepie",
        text:
          "Jeśli sprzedawca chce więcej niż najlepsza oferta sklepu, to nie jest okazja — " <>
            "nawet gdy w ogłoszeniu stoi „okazja”."
      }
    ]
  end

  defp prices(%{spread: nil}) do
    {:p,
     "**Dziś żadna angielska karta nie ma ceny w sklepie**, więc nie mamy liczby, do której " <>
       "przyłożyć cenę z ogłoszenia, ani przykładowych kart."}
  end

  defp prices(data) do
    [
      {:chips, chips(data.spread, data.basis)},
      {:caption, "Tyle kosztują karty w sklepach. Twoja cena ma się do tego odnieść."}
    ]
  end

  defp chips(spread, basis) do
    [
      %{
        label: "Mediana",
        value: Format.price(spread.median),
        caption: "połowa z #{Format.cards_of(spread.count)}",
        detail: where(basis)
      },
      %{
        label: "9 na 10",
        value: Format.price(spread.ninetieth),
        caption: "kosztuje tyle lub mniej",
        detail: nil
      },
      %{
        label: "Najdroższa",
        value: Format.price(spread.max),
        caption: "jedna karta",
        detail: nil
      },
      %{
        label: "Karty z ceną",
        value: Format.number(spread.count),
        caption:
          ArticleText.plural(spread.count, [
            "angielska karta",
            "angielskie karty",
            "angielskich kart"
          ]),
        detail: nil
      }
    ]
  end

  # Without a spread the sentence above already says the examples are missing
  # too, so the block adds nothing.
  defp examples(%{spread: nil}), do: nil

  defp examples(%{cards: []}) do
    {:p,
     "**Przykładowych kart nie ma.** Liczby powyżej pochodzą z cen wszystkich kart, " <>
       "nie z jednej."}
  end

  defp examples(%{cards: cards}) do
    [
      {:p,
       "**Przykładowe karty z ceną w sklepie.** Dotknij karty, żeby zobaczyć trend, " <>
         "oferty i ocenę."},
      {:cards, card_tiles(cards)}
    ]
  end

  defp card_tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: Format.price(row.price),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: card_note(row),
        path: row.path,
        image: row.image
      }
    end)
  end

  # 2. The seven grades, and the four sentences that decide most disputes.
  defp condition_section(data) do
    [
      {:h2, "Skala stanu, którą posługują się sprzedawcy"},
      {:p,
       "**Poznaj siedem skrótów Cardmarket, bo różnica między NM i EX to często większość " <>
         "ceny.** W polskich ogłoszeniach te skróty bywają używane luźno."},
      condition_scale(),
      {:p, "**Cztery zdania, które rozstrzygają większość sporów.**"},
      {:list, deciding_sentences()},
      {:p,
       "**To skala jednego serwisu, nie przepis.** Wiąże cię to, co obiecało ogłoszenie; " <>
         "jeśli sprzedawca zataił wadę, odpowiada mimo zastrzeżeń w opisie."},
      {:p, offer_note(data)},
      {:p, graded_text(data)}
    ]
  end

  defp condition_scale do
    {:diagram,
     %{
       kind: :condition_scale,
       numbered: false,
       labels: ["M", "NM", "EX", "GD", "LP", "PL", "PO"],
       title: "Siedem stopni stanu Cardmarket",
       description:
         "Siedem rogów karty jeden pod drugim: biały brzeg rośnie od M do PO, a odcień " <>
           "karty blednie w tę samą stronę.",
       callouts: [
         "**M** — idealna, bez wymówek.",
         "**NM** — nigdy nie grana bez koszulek; na brzegu tylko kilka małych białych kropek.",
         "**EX** — po kilku grach bez koszulek.",
         "**GD** — po długim turnieju bez koszulek; nazwa myli.",
         "**LP** — długo używana bez koszulek, ale w koszulkach legalna w turnieju.",
         "**PL** — najgorzej, jak może wyglądać zwykle używana karta.",
         "**PO** — dosłownie zniszczona."
       ]
     }}
  end

  # The live example of the note: the card page the tiles above open, whose
  # offers carry a variant and a condition when the shop gave one.
  defp offer_note(%{cards: [%{path: path, name: name} | _]}) when is_binary(path) do
    "**Notka przy ofercie.** Na stronie karty notka przy ofercie mówi, jaki to wariant i " <>
      "jaki stan podał sklep, a gdy sklep nie podał ani jednego — nie ma jej wcale. Na " <>
      "stronie " <>
      ArticleText.link(name, path) <> " zobaczysz ją na żywo; zestaw ją z opisem w ogłoszeniu."
  end

  defp offer_note(_data) do
    "**Notka przy ofercie.** Na stronie karty notka przy ofercie mówi, jaki to wariant i " <>
      "jaki stan podał sklep, a gdy sklep nie podał ani jednego — nie ma jej wcale. " <>
      "Zestaw ją z opisem w ogłoszeniu."
  end

  defp deciding_sentences do
    [
      "Wiek karty nic nie zmienia: dwudziestoletnia musi spełniać te same kryteria co " <>
        "dwudniowa.",
      "Rysy na powierzchni to najwyżej GD.",
      "Zmętnienie powierzchni (clouding) wyklucza NM.",
      "Białe brzegi to PO, a brzegi poprawiane pisakiem to też PO — Cardmarket nazywa takie " <>
        "poprawianie oszustwem."
    ]
  end

  defp graded_text(%{grading_path: path}) when is_binary(path) do
    "**Karty w gradingu**, czyli zamknięte w plastikowym etui z oceną firmy, mają osobną " <>
      "skalę. Jeśli w ogłoszeniu widzisz oznaczenie typu PSA 9, zajrzyj do " <>
      ArticleText.link("przewodnika po gradowaniu", path) <> "."
  end

  defp graded_text(_data) do
    "**Karty w gradingu**, czyli zamknięte w plastikowym etui z oceną firmy, mają osobną " <>
      "skalę — nie mieszaj jej ze skalą stanu z ogłoszenia."
  end

  # 3. The five photographs, and what to do when they do not come.
  defp photos_section do
    [
      {:h2, "Co wysłać sprzedawcy, zanim zapłacisz"},
      {:p,
       "**Poproś o pięć zdjęć w dziennym świetle, a ogłoszenie bez zdjęcia tyłu traktuj " <>
         "jak nieznany stan — nie jak NM.**"},
      photo_set(),
      {:caption, "Pięć zdjęć i wiesz, co kupujesz; bez zdjęcia tyłu nie ma NM."},
      {:steps, photo_steps()},
      {:p,
       "Bezpieczniej jest zapłacić po zdjęciach niż po opisie. Jeśli sprzedawca odmawia " <>
         "zdjęcia tyłu, to już jest odpowiedź."}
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
        text: "Napisz, że chcesz zobaczyć tył i rogi — to zwykła prośba, nie obraza."
      },
      %{
        title: "Droższa karta? Wideo",
        text: "Powyżej ceny booster boxa poproś o krótkie wideo, jak sprzedawca obraca kartę."
      },
      %{
        title: "Porównaj wydruk",
        text:
          "Zestaw zdjęcie ze zdjęciem na stronie karty: akcent w „Pokémon”, krój pisma, " <>
            "szerokość ramki."
      },
      %{
        title: "Bez tyłu nie ma NM",
        text:
          "Bez zdjęcia tyłu nie sprawdzisz białych kropek ani białych brzegów; wyceń " <>
            "kartę najwyżej jak EX i powiedz to sprzedawcy."
      }
    ]
  end

  # 4. Where the card comes from, and what each place does after the payment.
  defp channels_section(data) do
    [
      {:h2, "Gdzie kupujesz i co ci to daje"},
      {:p,
       "**To, gdzie kupujesz, decyduje, co zrobisz, gdy karta przyjdzie zła.** Płacąc poza " <>
         "platformą, zostajesz z czatem i Kodeksem cywilnym."},
      {:cases, %{cases: platform_cases()}},
      buy_lanes(),
      {:caption,
       "Po zapłacie: platforma trzyma pieniądze sprzedawcy (granat), poza nią nie czeka nic " <>
         "(atrament), a przy stole masz kartę w ręku, zanim zapłacisz (zieleń)."},
      {:p, "**Jak to czytać.**"},
      {:list, platform_notes(data)},
      singles_block(data)
    ]
  end

  defp platform_cases do
    [
      %{
        title: "Cardmarket",
        tone: :a,
        lines:
          three_lines(
            "Trustee Service to osobna opłata zależna od wartości zamówienia.",
            "Najpierw sprzedawca, potem support przez stronę zamówienia.",
            "Bez Trustee Service pieniądze sprzedawcy nie czekają na twoje potwierdzenie."
          )
      },
      %{
        title: "Vinted",
        tone: :b,
        lines:
          three_lines(
            "Zwykle 5% + 2,90 zł, doliczane przy płatności.",
            "2 dni od powiadomienia o doręczeniu.",
            "Bez „Kup teraz” zakup nie jest chroniony."
          )
      },
      %{
        title: "OLX",
        tone: :c,
        lines:
          three_lines(
            "Wliczona w opłatę serwisową, widoczna przy płatności.",
            "48 godzin od odebrania przesyłki.",
            "Poza Przesyłką OLX nie ma Pakietu Ochronnego."
          )
      },
      %{
        title: "Allegro i Allegro Lokalnie",
        tone: :a,
        lines:
          three_lines(
            "Ochrona Kupujących bez osobnej opłaty dla kupującego.",
            "Od 1 godziny do 2 lat od zakupu; na Lokalnie od 14 dni do 2 lat.",
            "Zakup poza Allegro i gotówka przy odbiorze osobistym nie są objęte."
          )
      },
      %{
        title: "Grupa na Facebooku i giełda",
        tone: :c,
        lines:
          three_lines(
            "Brak.",
            "Brak terminów.",
            "Zostaje umowa, Kodeks cywilny i to, co zachowasz z rozmowy."
          )
      }
    ]
  end

  defp three_lines(fee, deadline, outside) do
    [
      %{label: "Opłata kupującego", text: fee},
      %{label: "Zgłoszenie złej karty", text: deadline},
      %{label: "Poza platformą", text: outside}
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

  defp platform_notes(data) do
    [
      "**Cardmarket.** Trustee Service trzyma pieniądze sprzedawcy, dopóki nie potwierdzisz " <>
        "odbioru; przy złym stanie piszesz najpierw do sprzedawcy. Więcej: " <>
        link(data.cardmarket_path, "ochrona kupującego na Cardmarkecie") <> ".",
      "**Vinted.** Ochrona włącza się sama przy „Kup teraz”. Zwrot należy się, gdy " <>
        "przedmiot znacznie różni się od opisu, a wysyłkę zwrotną płacisz ty.",
      "**OLX.** Pakiet Ochronny obejmuje tylko transakcje z Przesyłką OLX. Sprzedający ma " <>
        "72 godziny na potwierdzenie sprzedaży, inaczej dostajesz zwrot.",
      "**Allegro i Allegro Lokalnie.** Zwrot do 20 000 zł; nieoryginalny przedmiot jest " <>
        "objęty ochroną, a zakup poza Allegro i gotówka przy odbiorze osobistym już nie.",
      "**Sklep w Polsce.** Paragon i rękojmia; ceny i dostawę sklepów masz w " <>
        link(data.where_to_buy_path, "przewodniku po sklepach") <> ".",
      "**Grupa na Facebooku i giełda.** Nie ma żadnych terminów. Sprawdź historię " <>
        "sprzedawcy w grupie, zachowaj rozmowę i płać po obejrzeniu karty."
    ]
  end

  defp singles_block(%{singles_shops: []}) do
    {:p,
     "**Pojedyncze karty w sklepach.** Dziś żaden polski sklep nie ma na stanie " <>
       "pojedynczych kart; jeśli kartę sprzedaje sklep z zagranicy, strona karty pokaże " <>
       "jego cenę i dostawę."}
  end

  defp singles_block(data) do
    [
      {:p,
       "**Pojedyncze karty w sklepach.** Sklepy z największą liczbą pojedynczych kart; " <>
         "cena na stronie karty jest bez dostawy."},
      {:shops, data.singles_shops, %{more: @shops_more}},
      {:caption, "Sklepy w kolejności liczby pojedynczych kart na stanie, z najniższą dostawą."}
    ]
  end

  # 5. The traps: three of them Cardmarket's own, the rest our practice.
  defp traps_section do
    [
      {:h2, "Pułapki, które widać w ogłoszeniu"},
      {:p,
       "**Siedem rzeczy do sprawdzenia przed przelewem.** Fałszywki, poprawiane brzegi " <>
         "i ponownie zgrzane paczki opisuje Cardmarket; pozostałe to wskazówki z tego " <>
         "przewodnika, nie przepisy."},
      {:steps, traps()},
      {:photos, bulk_photo()}
    ]
  end

  defp traps do
    [
      %{
        title: "Zdjęcie katalogowe",
        text:
          "Jeśli w ogłoszeniu jest skan albo render, karty nie widziałeś. Poproś o własne " <>
            "zdjęcie."
      },
      %{
        title: "„NM” bez zdjęcia tyłu",
        text:
          "Traktuj jak EX i tak samo wyceń: bez tyłu nie sprawdzisz białych kropek ani " <>
            "białych brzegów."
      },
      %{
        title: "Karta czyszczona albo prasowana",
        text:
          "Tak ukrywa się zgięcie. Patrz pod światło: falowany karton i jaśniejsze " <>
            "miejsce po czyszczeniu."
      },
      %{
        title: "Zestawy i „mystery bundle”",
        text:
          "Policz kartę za kartę; energie i trenerzy prawie nigdy nie są warte tyle co " <>
            "hity."
      },
      %{
        title: "Cena dużo niższa niż mediana",
        text:
          "To prawie zawsze inna karta, inny język albo inny stan. Sprawdź to, zanim " <>
            "się ucieszysz."
      },
      %{
        title: "Fałszywki",
        text:
          "Brak akcentu w „Pokémon”, symbol energii nie wyśrodkowany, złota ramka, " <>
            "której na tej karcie nie ma, inny krój pisma, tekst z innej karty, „2nd " <>
            "edition” (nie istnieje), za gruba ramka, błyszczący karton."
      },
      %{
        title: "Resealed, czyli ponownie zgrzana paczka",
        text: "Ślady po zgrzewie, bąble przy szwie, inny rok w copyright, brak znaku wodnego."
      }
    ]
  end

  # The picture for the lots and bundles: a pile of cards is what a lot really
  # is, and the caption says the bill is per card. The file is this page's own
  # copy of the Commons photograph, resized to WebP.
  defp bulk_photo do
    %{
      items: [
        %{
          src: "/images/guides/used-cards-lot.webp",
          alt: "Stos luźnych kart Pokémon na stole, częściowo zasłaniających się nawzajem."
        }
      ],
      caption: ["Stos luźnych kart: w zestawie liczy się każda karta, nie tylko ta ze zdjęcia."],
      credit:
        "Zdjęcie: " <>
          ArticleText.link(
            "Jarek Tuszyński, Wikimedia Commons",
            "https://commons.wikimedia.org/wiki/File:Pokemon_collection.jpg"
          ) <> ", licencja CC BY-SA 4.0."
    }
  end

  # 6. The seller decides the rights, question by question.
  defp seller_section do
    [
      {:h2, "Osoba prywatna czy sklep"},
      {:p,
       "**Cztery pytania z odpowiedzią „tak” albo „nie” rozstrzygają wszystko, a odpowiedź " <>
         "zależy od tego, kto sprzedaje.**"},
      {:cases, %{cases: seller_cases()}},
      {:p,
       "Kupując od osoby prywatnej, nie jesteś konsumentem: konsumentem jesteś tylko przy " <>
         "zakupie od przedsiębiorcy, także od osoby fizycznej prowadzącej działalność " <>
         "gospodarczą. Przedsiębiorcą jest osoba prowadząca we własnym imieniu działalność " <>
         "gospodarczą lub zawodową."},
      {:p,
       "**Rękojmia** to odpowiedzialność sprzedawcy za wadę karty: możesz żądać obniżenia " <>
         "ceny albo zwrotu pieniędzy, chyba że sprzedawca od razu wymieni kartę na wolną od " <>
         "wad albo wadę usunie."},
      {:p,
       "**Między osobami prywatnymi rękojmię można wyłączyć** — art. 558 § 1 Kodeksu " <>
         "cywilnego mówi wprost: „Strony mogą odpowiedzialność z tytułu rękojmi rozszerzyć, " <>
         "ograniczyć lub wyłączyć”."},
      {:list, seller_bullets()}
    ]
  end

  defp seller_cases do
    [
      %{
        title: "Osoba prywatna",
        tone: :b,
        lines:
          four_lines(
            "**Nie** — to nie zakup konsumencki",
            "**Nie dotyczy** — zwrotu nie ma",
            "**Tak** — 2 lata od wydania",
            "**Tak** — art. 558 § 1"
          )
      },
      %{
        title: "Sklep",
        tone: :right,
        lines:
          four_lines(
            "**Tak** — 14 dni przy zakupie na odległość",
            "**Tak** — chyba że sklep zgodził się zapłacić",
            "**Tak** — 2 lata od wydania",
            "**Nie** — poza wyjątkami z ustawy"
          )
      }
    ]
  end

  defp four_lines(return_free, return_cost, warranty, exclusion) do
    [
      %{label: "Zwrot bez powodu", text: return_free},
      %{label: "Koszt odesłania", text: return_cost},
      %{label: "Rękojmia za wadę", text: warranty},
      %{label: "Wyłączenie w ogłoszeniu", text: exclusion}
    ]
  end

  defp seller_bullets do
    [
      "Wyłączenie rękojmi nie działa, jeśli sprzedawca zataił wadę.",
      "Odesłanie przy zwrocie bez powodu płacisz ty, chyba że sklep zgodził się zapłacić " <>
        "albo cię o tym nie uprzedził.",
      "Wadliwą kartę dostarczasz sprzedawcy na jego koszt.",
      "Reklamację składasz w dowolnej formie, a paragon nie jest konieczny."
    ]
  end

  # 7. The card came wrong: the platform's window first, the statute after it.
  defp wrong_card_section do
    [
      {:h2, "Karta przyszła inna"},
      {:p,
       "**Zrób zdjęcia paczki przed otwarciem i zgłoś problem w oknie platformy, a o stan " <>
         "spieraj się dopiero potem.**"},
      {:deadlines, %{title: "Terminy na zgłoszenie złej karty", paths: claim_deadlines()}},
      {:p, "Pomarańczowy to termin platformy, zielony — prawo, które masz niezależnie od niej."},
      {:list, wrong_card_bullets()},
      {:p,
       "**Pakiet Ochronny OLX nie zastępuje ani nie wyłącza ochrony prawnej.** Rozpatrzenie " <>
         "zgłoszenia przez OLX nie przesądza o rękojmi ani o niezgodności towaru z umową."}
    ]
  end

  defp claim_deadlines do
    [
      deadline("Vinted", "2 dni", "od powiadomienia o doręczeniu: „Mam problem”", :act),
      deadline("OLX", "48 h", "od odebrania przesyłki w Pakiecie Ochronnym", :act),
      deadline("Allegro", "1 h–2 lata", "od zakupu na zgłoszenie problemu", :act),
      deadline("Rękojmia", "2 lata", "od wydania rzeczy, gdy wada się ujawni", :back)
    ]
  end

  defp deadline(label, when_text, text, state) do
    %{label: label, steps: [%{when: when_text, text: text, state: state}]}
  end

  defp wrong_card_bullets do
    [
      "Zdjęcia koperty i paczki przed otwarciem, potem karta na biurku, w tym samym świetle.",
      "**Cardmarket.** Najpierw sprzedawca; jeśli się nie dogadacie, support przez stronę " <>
        "zamówienia.",
      "**OLX.** Sprzedający ma 72 godziny na potwierdzenie sprzedaży, a przesyłkę zwrotną " <>
        "płaci sprzedający.",
      "**Allegro.** Sprzedający ma 7 dni na problemy z przesyłką i 14 dni na pozostałe " <>
        "zgłoszenia; na Allegro Lokalnie wniosek składasz od 14 dni do 2 lat.",
      "**Rękojmia.** Dwa lata od otrzymania karty, w dowolnej formie i bez paragonu."
    ]
  end

  defp facts_note(%{facts_checked_on: date}) do
    "Stopnie stanu, opłaty i terminy platform oraz zasady dla osób prywatnych: źródła " <>
      "z listy poniżej, czytane #{Format.date(date)}."
  end

  # The day every source below was read, so the list names its own date rather
  # than the day the page happens to render.
  defp sources_read, do: Format.date(@facts_checked_on)

  defp sources do
    {:sources,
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
     ]}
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
  defp card_note(%{offer_price: nil}), do: "brak oferty sklepu"

  defp card_note(row) do
    [row.shop_name, Format.price(row.offer_price), card_basis(row)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join(" · ")
  end

  defp card_basis(%{delivery: :included}), do: "z dostawą do Polski"
  defp card_basis(%{delivery: :separate}), do: "dostawa na stronie karty"
  defp card_basis(%{basis: :abroad}), do: "dostawa na stronie karty"
  defp card_basis(_row), do: "bez dostawy"

  defp link(path, label) when is_binary(path), do: ArticleText.link(label, path)
  defp link(_path, label), do: label
end
