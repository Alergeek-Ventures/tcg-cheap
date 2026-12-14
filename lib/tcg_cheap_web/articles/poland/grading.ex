defmodule TcgCheapWeb.Articles.Poland.Grading do
  @moduledoc """
  Poland's "Grading kart Pokémon: czy warto?": the four things a grade is made
  of, what 10, 9 and 8 allow, the European offices that take a parcel from
  Poland, the whole bill and the home check before a card is sent, with today's
  count of graded offers in the guide's shops.

  PSA's price list and grading standards, CGC's German pages and scale, AOG's
  price ladder and scale, PCA's price list and resources and the Polish
  customs pages are quoted from the pages in "Źródła", read on
  @facts_checked_on. Every fee is the company's own figure in its own
  currency; the page prints no shipping estimate, because no carrier publishes
  one it could quote, and no VAT rate, because no customs page it could open
  states one.

  The bill in "Jak policzyć" reads the graded offers and the cheapest raw copy
  of the same print at render time and shows each term as the read or the
  firm's own price list has it; with no slab in the shops it keeps one honest
  sentence instead of an empty sum. The slab gallery sits where the page
  explains the grade: in-stock slabs with their prices, and with none in stock
  the slabs the shops last photographed, named by card, firm and grade, with no
  price and one line saying they are not for sale today.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Graded
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The companies' pages are policies with prices that change on their own
  # schedule; the note under the page carries the date they were read.
  @facts_checked_on ~D[2026-12-14]

  # Four slab offers fill the gallery; the shops rarely list more.
  @slabs 4

  @description "Co oceniają PSA, CGC, AOG i PCA, ile kosztuje wysłanie karty " <>
                 "z Polski, kiedy grading się opłaca i jak sprawdzić kartę przed wysyłką."

  @impl true
  def topic, do: :grading

  @impl true
  def slug, do: "grading-kart-pokemon"

  @impl true
  def title(_data), do: "Grading kart Pokémon: czy warto?"

  @impl true
  def description(_data), do: @description

  # The graded offers and the dearest card move with the market, so the page is
  # dated to that read; the company rules keep their own date in the note.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    ranking = Rows.expensive_cards(region, limit: 1)
    graded = Graded.graded(region.market, limit: @slabs)
    slab = List.first(graded.slabs)
    card = List.first(ranking.cards)

    %{
      today: ranking.today,
      graded: graded.graded,
      graded_shops: graded.graded_shops,
      slabs: slab_rows(graded.slabs),
      examples: Graded.examples(region.market, limit: @slabs),
      slab: slab && slab_side(slab),
      raw: raw_side(slab, card),
      paths: %{
        graded: graded.graded > 0 && Paths.page_path(region, :graded_cards),
        value: ranking.card_value_path,
        cards: ranking.cards_path
      },
      facts_checked_on: @facts_checked_on
    }
  end

  # The gallery shows only slabs whose offer carries a photo; the caption names
  # the shop, the grade and its price, so a picture is never a claim alone.
  defp slab_rows(slabs) do
    slabs
    |> Enum.filter(& &1.image)
    |> Enum.take(@slabs)
    |> Enum.map(fn slab ->
      %{
        name: slab.card.name,
        grading: slab.grading,
        price: Format.price(slab.price),
        shop: slab.shop_name,
        image: slab.image
      }
    end)
  end

  defp slab_side(slab) do
    %{
      grading: slab.grading,
      price: Format.price(slab.price),
      shop: slab.shop_name
    }
  end

  # The bill's second line: the cheapest raw copy of the same print when the
  # slab names one, otherwise the dearest card the catalogue prices, which is
  # the card a reader is most likely to consider sending. The basis says which
  # of the two figures the price is.
  defp raw_side(slab, card) do
    case slab && slab.raw do
      nil -> card && %{price: Format.price(card.price), basis: "trend Cardmarket"}
      raw -> %{price: Format.price(raw.price), basis: "oferta sklepu " <> raw.shop_name}
    end
  end

  @impl true
  def blocks(data) do
    [
      {:intro, %{lead: lead(), chips: chips(), opening: opening()}},
      {:toc, "Spis treści"},
      anatomy_section(),
      grades_section(data),
      routes_section(data),
      billing_section(data),
      presend_section(),
      not_to_send_section(data),
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources(), %{summary: sources_summary(data.facts_checked_on)}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Slab to karta w zamkniętym pojemniku, z etykietą i oceną od 1 do 10. Kosztuje cię " <>
      "opłata firmie i dwie wysyłki, a płacisz je przed sprzedażą — dlatego grading " <>
      "opłaca się tylko wtedy, gdy karta w slabie jest droższa od surowej o więcej niż " <>
      "te koszty."
  end

  # The figures the lead does not already carry: the scale it names stays out.
  defp chips do
    [
      %{label: "Firmy", value: "4", caption: "przyjmują kartę z Polski", detail: nil},
      %{
        label: "CGC Bulk",
        value: "20,23 €",
        caption: "za kartę, z VAT, min. 25 kart",
        detail: nil
      },
      %{
        label: "Zwrot z AOG",
        value: "12,99 €",
        caption: "do 5 kg, ubezpieczenie 500 €",
        detail: nil
      }
    ]
  end

  # The page opens on the drawing of what a slab is; the real slabs stand where
  # the page explains the grade.
  defp opening, do: [{:diagram, slab_diagram()}]

  # The drawing's spots, in its own order: the label, the card, the certificate
  # number at the foot and the sealed case.
  defp slab_diagram do
    %{
      kind: :slab,
      title: "Budowa slabu",
      description:
        "Rysunek slabu: etykieta z oceną, karta w środku, numer certyfikatu " <>
          "i zgrzewany pojemnik.",
      callouts: [
        "Etykieta: nazwa karty i ocena.",
        "Karta w środku, widoczna przez tworzywo.",
        "Numer certyfikatu na etykiecie; firmy mają wyszukiwarkę numeru.",
        "Zgrzewany pojemnik, odporny na próby otwarcia."
      ]
    }
  end

  defp anatomy_section do
    [
      {:h2, "Z czego składa się ocena"},
      {:p,
       "Ocena to jedna liczba z czterech rzeczy: centrowania, narożników, krawędzi " <>
         "i powierzchni. Każda firma opisuje je po swojemu, a centrowanie jest jedyną " <>
         "z nich, którą zmierzysz linijką."},
      {:diagram, centering_diagram()},
      {:p,
       "**Narożniki** to ostrość, białe kropki i rozdwojenia; **krawędzie** to biały " <>
         "osuw i wgniecenia; **powierzchnia** to rysy, wgniecenia, odciski, matowe plamy " <>
         "i printline, czyli cienka linia po druku."},
      {:p,
       "AOG podaje wagi: centrowanie 18%, powierzchnia 32%, krawędzie 25%, narożniki " <>
         "25%; PCA wymienia, co ogląda w każdej z nich."}
    ]
  end

  # The thresholds live here once: 55/45 and 75/25 at a ten, and AOG's 2,5% rule.
  defp centering_diagram do
    %{
      kind: :centering,
      numbered: false,
      labels: ["przód", "tył"],
      title: "Centrowanie karty",
      description:
        "Rysunek dwóch stron karty: przód z marginesami 55/45 i tył z marginesami 75/25.",
      callouts: [
        "Przód: przy 10 PSA i CGC dopuszczają marginesy do 55/45.",
        "Odwrót: przy 10 dopuszczają 75/25.",
        "AOG nie odejmuje punktu, dopóki marginesy różnią się o mniej niż 5%, czyli 2,5% na stronę."
      ]
    }
  end

  defp grades_section(data) do
    [
      {:h2, "Co znaczy 10, 9 i 8"},
      {:diagram, grade_scale()},
      {:p, "PCA dodaje własne oceny: 10+ Collector i 9.5 New."},
      {:p,
       "Białe przetarcie na narożniku oznacza, że nie licz na 10. Patrz na 8–9 i dla " <>
         "takiej oceny policz koszt."}
    ] ++ slab_gallery(data)
  end

  # Three grades, three magnified corners: the wear each one allows is drawn on
  # the corner and spelled out in the legend, since no card face may carry
  # another firm's artwork.
  defp grade_scale do
    %{
      kind: :grade_scale,
      numbered: false,
      labels: ["10", "9", "8"],
      title: "Skala ocen",
      description:
        "Rysunek trzech powiększonych narożników kart z ocenami 10, 9 i 8: czysty " <>
          "narożnik, narożnik z jedną białą kropką i narożnik wytarty na biało.",
      callouts: [
        "10: PSA „virtually perfect” — cztery ostre narożniki, pełny połysk. CGC: Gem " <>
          "Mint 10, a Pristine 10 wymaga centrowania 50/50.",
        "9: PSA dopuszcza jedną wadę — plamę po wosku na odwrocie, błąd druku albo " <>
          "przyżółcone brzegi; centrowanie 60/40. CGC: ostre narożniki z drobnym " <>
          "zużyciem i kilka drobinek.",
        "8: PSA — wygląda jak 9, ale ma lekkie przetarcia na narożnikach i centrowanie " <>
          "65/35. CGC: gładkie krawędzie, drobne ślady obchodzenia."
      ]
    }
  end

  defp routes_section(data) do
    [
      {:h2, "Kto przyjmie kartę z Polski"},
      {:p, "Ceny są za kartę i w walucie, w której firma je podaje."},
      {:compare_list, firms()},
      {:details, "Adresy i warunki", [{:list, addresses()}, {:p, companies_note()}]},
      {:p, brokers_note()}
    ] ++ graded_offer(data)
  end

  # One row per firm: the three numbers the choice turns on, and in the bold
  # line the one condition that decides a parcel. The streets and the fine
  # print sit behind the disclosure under the list.
  defp firms do
    %{
      columns: ["Najtaniej", "Limit", "Czas"],
      rows: [
        %{
          name: "PCA · Paryż",
          logo: "/images/brands/pca.png",
          logo_name: "PCA",
          key: "od 10 kart 10,90 €",
          line: "Paryż, bezpośrednio, z wydrukowanym formularzem.",
          cells: ["12,90 €", "249 €", "6 miesięcy"]
        },
        %{
          name: "CGC · Monachium",
          logo: "/images/brands/cgc.svg",
          logo_name: "CGC",
          key: "ceny brutto, z VAT",
          line: "Monachium, bezpośrednio, po uzgodnieniu.",
          cells: ["20,23 €", "500 €", "85 dni roboczych"]
        },
        %{
          name: "AOG · Schwaig",
          logo: "/images/brands/aog.jpg",
          logo_name: "AOG",
          logo_tall: true,
          key: "limit to suma Value Guard",
          line: "Schwaig, bezpośrednio; sklep i formularz po niemiecku.",
          cells: ["23,90 €", "100 €", "ok. 35 dni roboczych"]
        },
        %{
          name: "PSA · Frankfurt",
          key: "cennik tylko w dolarach",
          line: "Frankfurt od września 2026, zgłoszenia z Unii.",
          cells: ["39,99 $", "500 $", "75–85 dni roboczych"]
        }
      ]
    }
  end

  defp addresses do
    [
      "CGC: Elsenheimerstraße 63, 80687 Monachium; na paczce napisz „CGC CARDS”. " <>
        "Bez umowy z biurem zostaje droga przez autoryzowanego dealera.",
      "AOG: Reichswaldstraße 52, 90571 Schwaig pod Norymbergą.",
      "PCA: 2, rue Raffet, 75016 Paryż."
    ]
  end

  defp companies_note do
    "Limit to najwyższa wartość karty przyjmowana w danym progu. Ceny CGC w " <>
      "Monachium są brutto, z 19% niemieckiego VAT, także dla prywatnych klientów spoza " <>
      "Niemiec, a Bulk wymaga 25 kart. PCA liczy 12,90 € za kartę, a od 10 kart 10,90 €."
  end

  defp brokers_note do
    "Pośrednicy zbierają zgłoszenia do większych firm: sprawdź, kto jest nadawcą " <>
      "paczki, kto ubezpiecza i czy cena zawiera ich opłatę."
  end

  # The one count the page reads from its own list. The graded page answers 404
  # without a slab, so the link appears only when there is something behind it;
  # with nothing in the shops the sentence stays out and the gallery with it.
  defp graded_offer(%{graded: 0}), do: []

  defp graded_offer(data) do
    [
      {:p,
       "Dziś karty z gradingiem ma " <>
         Format.offers(data.graded) <> " w sklepach z listy." <> graded_link(data)}
    ]
  end

  defp graded_link(%{paths: %{graded: path}}) when is_binary(path) do
    " Wszystkie: " <> ArticleText.link("Gradowane karty", path) <> "."
  end

  defp graded_link(_data), do: ""

  # Up to four slabs, two a figure, so the caption can name each picture's
  # shop, grade and price on a phone. With none in stock the page shows the
  # slabs the shops last photographed, without a price: the pictures teach what
  # a slab is even when nothing is for sale, and the line under them says so.
  defp slab_gallery(%{slabs: []} = data), do: example_gallery(data.examples)

  defp slab_gallery(%{slabs: slabs}) do
    slabs
    |> Enum.chunk_every(2)
    |> Enum.map(&slab_photo/1)
  end

  defp example_gallery([]), do: []

  defp example_gallery(examples) do
    figures =
      examples
      |> Enum.chunk_every(2)
      |> Enum.map(fn pair ->
        {:photos,
         %{
           items: Enum.map(pair, &example_item/1),
           caption: example_caption_lines(pair),
           credit: "Zdjęcia pochodzą z ofert sklepów w katalogu."
         }}
      end)

    figures ++
      [
        {:p,
         "Te slaby nie są dziś na sprzedaż: to zdjęcia, które sklepy pokazywały " <>
           "ostatnio, więc pokazują, jak wygląda karta po ocenie."}
      ]
  end

  defp example_item(slab) do
    %{src: slab.image, alt: "Slab: " <> slab.name <> ", ocena " <> slab.grading}
  end

  defp example_caption_lines([slab]), do: [example_caption(slab)]

  defp example_caption_lines([left, right]),
    do: ["Z lewej: " <> example_caption(left), "Z prawej: " <> example_caption(right)]

  defp example_caption(slab), do: slab.name <> " · ocena " <> slab.grading

  defp slab_photo(slabs) do
    %{
      items: Enum.map(slabs, &slab_item/1),
      caption: caption_lines(slabs),
      credit: "Zdjęcia pochodzą z ofert sklepów w katalogu."
    }
  end

  defp slab_item(slab) do
    %{
      src: slab.photo || slab.image,
      alt: "Slab: " <> slab.name <> ", ocena " <> slab.grading <> ", oferta sklepu " <> slab.shop
    }
  end

  defp caption_lines([slab]), do: [slab_caption(slab)]

  defp caption_lines([left, right]),
    do: ["Z lewej: " <> slab_caption(left), "Z prawej: " <> slab_caption(right)]

  defp slab_caption(slab) do
    slab.name <> " · ocena " <> slab.grading <> " · " <> slab.price <> " · " <> slab.shop
  end

  # One bill for the whole page: the fee and the two legs, the import charge as
  # a condition, and the slab with the raw card it is compared with when the
  # read has them. A term the page has no number for keeps its name, and the
  # fee stays in euro, so a result across currencies is named, not summed.
  defp billing_section(data) do
    [
      {:h2, "Ile to naprawdę kosztuje"},
      {:p, "Do opłaty doliczasz dwie wysyłki, a przy powrocie spoza Unii także VAT i cło."},
      {:basket, bill(data)},
      {:p, bill_line(data)},
      {:p,
       "Karta do Niemiec albo Francji nie opuszcza Unii, więc nie ma importu; spoza " <>
         "Unii wraca tylko z USA. Tańsza droga, czyli uszlachetnianie bierne, wymaga " <>
         "pozwolenia przed wysyłką."},
      {:p, "Licz koszt dla oceny o jedno oczko niższej, niż wygląda na zdjęciu."}
    ]
  end

  defp bill(%{slab: nil}) do
    %{rows: bill_rows(), total: %{label: "Razem", value: "opłata i wysyłki"}}
  end

  defp bill(%{slab: slab, raw: raw}) do
    %{
      rows: [slab_row(slab), raw_row(raw) | bill_rows()],
      total: %{label: "Zostaje po kosztach", value: "różnica cen"},
      caption:
        "Slab to cena z oferty sklepu, karta surowa to trend Cardmarket z ostatnich " <>
          "dni, bez dostawy, " <>
          "a opłata jest w euro: przelicz ją przed odjęciem."
    }
  end

  # The comparison's own sentence, or today's count when there is no slab.
  defp bill_line(%{slab: nil}) do
    "Dziś żaden sklep z listy nie ma slabu: ceny nie ma i nie zgadujemy jej, nie mamy " <>
      "też zdjęcia prawdziwego slabu. Gdy będzie, odejmiesz od niej cenę surowej karty, " <>
      "opłatę i dwie wysyłki, przeliczając euro."
  end

  defp bill_line(_data) do
    "Porównaj cenę slabu z najtańszą surową kartą tego samego druku i odejmij cały koszt."
  end

  defp slab_row(slab) do
    %{label: "Cena slabu", value: slab.price, note: slab.shop <> ", ocena " <> slab.grading}
  end

  defp raw_row(nil), do: %{label: "Karta surowa", value: "brak ceny dziś"}

  defp raw_row(raw), do: %{label: "Karta surowa", value: raw.price, note: raw.basis}

  defp bill_rows do
    [
      %{
        label: "Opłata firmy (CGC)",
        value: "20,23 €",
        note: "cennik podaje ją za kartę, brutto"
      },
      %{
        label: "Wysyłka tam",
        value: "wg przewoźnika",
        note: "śledzona i ubezpieczona na wartość karty"
      },
      %{
        label: "Wysyłka z powrotem",
        value: "12,99 €",
        note: "AOG do Polski; CGC i PCA nie podają"
      },
      %{
        label: "VAT i cło",
        value: "tylko spoza Unii",
        note: "podstawa: wartość celna plus cło; VAT jak cło, także przy cle 0%",
        dashed: true
      }
    ]
  end

  defp presend_section do
    [
      {:h2, "Zanim wyślesz kartę"},
      {:steps, presend_steps()},
      {:diagram, wear_diagram()}
    ]
  end

  defp presend_steps do
    [
      %{
        title: "Centrowanie",
        text:
          "Zmierz marginesy linijką i porównaj z progiem firmy dla oceny, na którą " <>
            "liczysz."
      },
      %{
        title: "Światło",
        text:
          "Trzymaj kartę pod kątem do lampy: rysy i wgniecenia widać wtedy, nie " <>
            "w świetle z góry."
      },
      %{
        title: "Lupa",
        text: "10× wystarczy, żeby zobaczyć białe kropki na krawędziach i drobne wgniecenia."
      },
      %{
        title: "Zdjęcia",
        text: "Zrób przód i tył pod kątem przed pakowaniem i po wyjęciu karty z koszulki."
      },
      %{
        title: "Numer certyfikatu",
        text:
          "Kupując slab, wpisz numer na stronie firmy (PSA, CGC, PCA, AOG). PSA " <>
            "sprawdza też ślady retuszu, na przykład kolorowania i przycinania; tych " <>
            "samych śladów szukaj sam."
      }
    ]
  end

  defp not_to_send_section(data) do
    [
      {:h2, "Czego nie wysyłać"},
      {:list, not_to_send()},
      {:p, value_link(data)}
    ]
  end

  defp not_to_send do
    [
      "**Falsyfikat** — PCA nie przyjmie fałszywej karty ani takiej ze śladami retuszu. " <>
        "PSA sprawdza autentyczność przed oceną.",
      "**Karta po naprawach** — przycinanie i kolorowanie to rzeczy, których firmy szukają. " <>
        "Taka karta wróci bez oceny albo z obniżoną.",
      "**Karta tania** — najtańsza usługa AOG obejmuje kartę do 100 € wartości; przy " <>
        "karcie za kilkadziesiąt złotych grading nie ma z czego się zwrócić.",
      "**Karta bardzo zniszczona** — grading opisuje stan, nie poprawia go."
    ]
  end

  defp wear_diagram do
    %{
      kind: :card_wear,
      title: "Miejsca zużycia karty",
      description:
        "Rysunek trzech miejsc, w których karta się zużywa: wybielonego narożnika, " <>
          "rysy na powierzchni i złamania po zagięciu.",
      callouts: [
        "Róg: czysty kontra wybielony — białe przetarcie widać pod światło.",
        "Rysa na powierzchni obniża ocenę.",
        "Złamanie: po zagięciu karta nie wróci do 10."
      ]
    }
  end

  defp value_link(%{paths: %{value: path}}) when is_binary(path) do
    "Zamiast wysyłać, sprawdź najpierw, ile karta jest warta: " <>
      ArticleText.link("przewodnik po wycenie kart", path) <> "."
  end

  defp value_link(_data) do
    "Zamiast wysyłać, sprawdź najpierw, ile karta jest warta."
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Cenniki i skale PSA, CGC, AOG i PCA, przepisy celne i zdjęcia z Wikimedia " <>
        "Commons sprawdzone " <> Format.date(checked_on) <> "."
    )
  end

  defp sources_summary(checked_on) do
    "Źródła (" <>
      Integer.to_string(length(sources())) <> ") · czytane " <> Format.date(checked_on)
  end

  defp sources do
    [
      {"PSA: cennik usług", "https://www.psacard.com/services/card-grading"},
      {"PSA: skala ocen", "https://www.psacard.com/gradingstandards"},
      {"PSA: proces oceny", "https://www.psacard.com/services/grading-process"},
      {"PSA: Standard i grading w Europie",
       "https://www.psacard.com/articles/articleview/15763/psa-new-standard-service-level"},
      {"PSA: weryfikacja certyfikatu", "https://www.psacard.com/cert/"},
      {"CGC Cards Niemcy: usługi i opłaty", "https://www.cgccards.de/submit/services-fees/"},
      {"CGC Cards Niemcy: jak wysłać", "https://www.cgccards.de/submit/how-to-submit/"},
      {"CGC Cards Niemcy: VAT", "https://www.cgccards.de/legal/vat-collection/"},
      {"CGC Cards Niemcy: członkostwo", "https://www.cgccards.de/join/"},
      {"CGC Cards: skala ocen", "https://www.cgccards.com/card-grading/grading-scale/"},
      {"AOG: Standard Grading", "https://ao-grading.com/products/grading-standard"},
      {"AOG: skala i wagi", "https://ao-grading.com/blogs/news/aog-beurteilungs-skala"},
      {"AOG: wysyłka", "https://ao-grading.com/pages/versandinformationen"},
      {"AOG: dane firmy", "https://ao-grading.com/pages/impressum"},
      {"PCA: pytania i skala", "https://pcagrade.com/en/ressources"},
      {"PCA: cennik", "https://pcagrade.com/en/prices"},
      {"Biznes.gov.pl: VAT przy imporcie", "https://www.biznes.gov.pl/pl/portal/00262"},
      {"Biznes.gov.pl: uszlachetnianie bierne", "https://www.biznes.gov.pl/pl/portal/ou760"}
    ]
  end
end
