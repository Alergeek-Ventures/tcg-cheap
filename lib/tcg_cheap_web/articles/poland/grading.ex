defmodule TcgCheapWeb.Articles.Poland.Grading do
  @moduledoc """
  Poland's "Grading kart Pokémon: czy warto?": the four things a grade is made
  of, what 10, 9 and 8 allow, the European offices that take a parcel from
  Poland, the whole bill and the home check before a card is sent, with today's
  count of graded offers in the guide's shops.

  PSA's price list and grading standards, CGC's German pages and scale, AOG's
  price ladder and scale, PCA's price list and resources, the Polish customs
  pages and the two Commons photographs are quoted from the pages in "Źródła",
  read on @facts_checked_on. Every fee is the company's own figure in its own
  currency; the page prints no shipping estimate, because no carrier publishes
  one it could quote, and no VAT rate, because no customs page it could open
  states one.

  The page does not price a slab: the guide's list prices raw cards only. The
  slab gallery and the two-sided comparison read the graded offers and the
  cheapest raw copy of the same print at render time; with no slab in the
  shops both keep an honest empty state instead of a picture or a figure the
  list does not have.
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
      slab: slab && slab_side(slab),
      raw: raw_side(slab, card),
      card: card && card_side(card),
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
      name: slab.card.name,
      grading: slab.grading,
      price: Format.price(slab.price),
      shop: slab.shop_name,
      cardmarket: slab.cardmarket && Format.price(slab.cardmarket)
    }
  end

  # The left-hand side of the comparison: the cheapest raw copy of the same
  # print when a slab names one, otherwise the dearest card the catalogue
  # prices, which is the card a reader is most likely to consider sending.
  defp raw_side(slab, card) do
    case slab && slab.raw do
      nil ->
        card && card_side(card)

      raw ->
        %{
          name: slab.card.name,
          trend: nil,
          offer: Format.price(raw.price) <> " · " <> raw.shop_name
        }
    end
  end

  # The ranked card carries the market trend and, when a shop has it, the
  # shop's own offer beside it: two prices, named for what they are.
  defp card_side(card) do
    %{
      name: card.name,
      trend: Format.price(card.price),
      offer: offer_line(card)
    }
  end

  defp offer_line(%{offer_price: nil, shop_name: _}), do: "brak oferty dziś"

  defp offer_line(card),
    do: Format.price(card.offer_price) <> " · " <> (card.shop_name || "")

  @impl true
  def blocks(data) do
    [
      {:intro, %{lead: lead(), chips: chips()}},
      {:photos, open_photo()},
      {:diagram, slab_diagram()},
      anatomy_section(),
      grades_section(),
      routes_section(data),
      cost_section(),
      maths_section(data),
      presend_section(),
      not_to_send_section(data),
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Slab to karta w zamkniętej plastikowej obudowie, z etykietą i oceną w skali " <>
      "od 1 do 10. Grading opłaca się tylko wtedy, gdy karta w slabie jest droższa " <>
      "od surowej o więcej niż opłata za usługę i wysyłka w obie strony."
  end

  defp chips do
    [
      %{label: "Skala", value: "1–10", caption: "ocena stanu karty", detail: nil},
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
        "Etykieta: nazwa karty i ocena od 1 do 10, z ocenami połówkowymi.",
        "Karta w środku, widoczna przez tworzywo.",
        "Numer certyfikatu i kod QR do sprawdzenia w serwisie firmy.",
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
      {:p,
       "**Centrowanie** to szerokość marginesów: PSA przy dziesiątce dopuszcza 55/45 " <>
         "na przodzie i 75/25 na odwrocie, CGC tyle samo przy Gem Mint 10, a AOG nie " <>
         "odejmuje punktów, dopóki marginesy różnią się o mniej niż 5%, czyli 2,5% na stronę."},
      {:p,
       "**Narożniki** to ostrość, białe kropki i rozdwojenia; **krawędzie** to biały " <>
         "osuw i wgniecenia; **powierzchnia** to rysy, wgniecenia, odciski, matowe plamy " <>
         "i printline, czyli cienka linia po druku."},
      {:p,
       "AOG podaje wagi: centrowanie 18%, powierzchnia 32%, krawędzie 25%, narożniki " <>
         "25%. PCA wymienia, co ogląda w każdej z tych czterech rzeczy."},
      {:diagram, centering_diagram()},
      {:p,
       "Obejrzyj kartę w tych miejscach i zapisz, co widzisz. Czego nie zauważysz " <>
         "przed wysłaniem, tego nie naprawi grading."}
    ]
  end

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

  defp grades_section do
    [
      {:h2, "Co znaczy 10, 9 i 8"},
      {:p,
       "Dziesiątka to karta praktycznie idealna, dziewiątka dopuszcza jedną drobną " <>
         "wadę, a ósemka wygląda jak dziewiątka tylko na pierwszy rzut oka."},
      {:diagram, grade_scale()},
      {:p, "PCA dodaje własne oceny: 10+ Collector i 9.5 New."},
      {:p,
       "Białe przetarcie na narożniku oznacza, że nie licz na 10. Patrz na 8–9 i dla " <>
         "takiej oceny policz koszt."}
    ]
  end

  # Three grades, three cards: the wear each one allows is drawn on the card and
  # spelled out in the legend, since no card face may carry another firm's
  # artwork.
  defp grade_scale do
    %{
      kind: :grade_scale,
      numbered: false,
      labels: ["10", "9", "8"],
      title: "Skala ocen",
      description:
        "Rysunek trzech kart z ocenami 10, 9 i 8: czysta karta, karta z jednym " <>
          "uszkodzonym narożnikiem i karta z dwoma przetarciami oraz rysą.",
      callouts: [
        "10: PSA „virtually perfect” — cztery ostre narożniki, pełny połysk, " <>
          "centrowanie do 55/45. CGC ma Gem Mint 10 i Pristine 10, gdzie centrowanie " <>
          "musi być 50/50.",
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
      {:p,
       "Z Polski wyślesz kartę bezpośrednio do CGC w Monachium, AOG w Norymberdze " <>
         "i PCA w Paryżu. PSA od września 2026 przyjmuje zgłoszenia z Unii we " <>
         "Frankfurcie. Ceny są za kartę i w walucie, w której firma je podaje."},
      {:cases, %{cases: company_cases(), explanation: companies_note()}},
      {:list, addresses()},
      {:p, brokers_note()},
      {:p, graded_sentence(data)}
    ] ++ slab_gallery(data)
  end

  defp company_cases do
    [
      %{
        tone: :neutral,
        title: "PCA · Paryż",
        lines: [
          line("Najtaniej", "12,90 € za kartę"),
          line("Limit wartości", "249 €"),
          line("Czas", "6 miesięcy")
        ]
      },
      %{
        tone: :neutral,
        title: "CGC · Monachium",
        lines: [
          line("Najtaniej", "20,23 € za kartę, z VAT"),
          line("Limit wartości", "500 €"),
          line("Czas", "85 dni roboczych")
        ]
      },
      %{
        tone: :neutral,
        title: "AOG · Schwaig pod Norymbergą",
        lines: [
          line("Najtaniej", "23,90 € za kartę"),
          line("Limit wartości", "100 €"),
          line("Czas", "ok. 35 dni roboczych")
        ]
      },
      %{
        tone: :neutral,
        title: "PSA · Frankfurt",
        lines: [
          line("Najtaniej", "39,99 $ za kartę"),
          line("Limit wartości", "500 $"),
          line("Czas", "75–85 dni roboczych")
        ]
      }
    ]
  end

  defp companies_note do
    "Limit to najwyższa wartość karty przyjmowana w danym progu; w AOG to suma " <>
      "ubezpieczenia Value Guard. Ceny CGC w Monachium są brutto, z 19% niemieckiego " <>
      "VAT, a Bulk wymaga 25 kart. PCA liczy 12,90 € za kartę, a od 10 kart 10,90 €."
  end

  defp addresses do
    [
      "CGC: Elsenheimerstraße 63, 80687 Monachium; na paczce napisz „CGC CARDS”. " <>
        "Biuro w Europie przyjmuje przesyłki po wcześniejszym uzgodnieniu, a bez umowy " <>
        "zostaje droga przez autoryzowanego dealera.",
      "AOG: Reichswaldstraße 52, 90571 Schwaig pod Norymbergą; sklep i formularz są " <>
        "po niemiecku.",
      "PCA: 2, rue Raffet, 75016 Paryż; kartę wysyłasz z wydrukowanym formularzem.",
      "PSA: zgłoszenia z Unii przez Frankfurt, a cennik jest w dolarach."
    ]
  end

  defp brokers_note do
    "Pośrednicy, czyli firmy zbierające zgłoszenia do większych firm gradingowych, " <>
      "istnieją. Zanim im zaufasz, sprawdź w ich regulaminie, kto jest nadawcą paczki, " <>
      "kto odpowiada za ubezpieczenie i czy cena zawiera opłatę firmy gradingowej."
  end

  # The one count the page reads from its own list: whether anything in the
  # shops already carries a grade. The graded page answers 404 without one, so
  # the link appears only when there is something behind it.
  defp graded_sentence(%{graded: 0}) do
    "Dziś żaden sklep z listy nie ma karty z gradingiem, więc nie mamy zdjęcia " <>
      "prawdziwego slabu."
  end

  defp graded_sentence(%{graded: graded} = data) do
    "Dziś karty z gradingiem ma " <>
      Format.offers(graded) <>
      " w sklepach z listy." <> graded_link(data)
  end

  defp graded_link(%{paths: %{graded: path}}) when is_binary(path) do
    " Wszystkie: " <> ArticleText.link("Gradowane karty", path) <> "."
  end

  defp graded_link(_data), do: ""

  # Up to four slabs, two a figure, so the caption can name each picture's
  # shop, grade and price on a phone.
  defp slab_gallery(%{slabs: []}), do: []

  defp slab_gallery(%{slabs: slabs}) do
    slabs
    |> Enum.chunk_every(2)
    |> Enum.map(&slab_photo/1)
  end

  defp slab_photo(slabs) do
    %{
      items: Enum.map(slabs, &slab_item/1),
      caption: caption_lines(slabs),
      credit: "Zdjęcia pochodzą z ofert sklepów w katalogu."
    }
  end

  defp slab_item(slab) do
    %{
      src: slab.image,
      alt: "Slab: " <> slab.name <> ", ocena " <> slab.grading <> ", oferta sklepu " <> slab.shop
    }
  end

  defp caption_lines([slab]), do: [slab_caption(slab)]

  defp caption_lines([left, right]),
    do: ["Z lewej: " <> slab_caption(left), "Z prawej: " <> slab_caption(right)]

  defp slab_caption(slab) do
    slab.name <> " · ocena " <> slab.grading <> " · " <> slab.price <> " · " <> slab.shop
  end

  defp cost_section do
    [
      {:h2, "Ile to naprawdę kosztuje"},
      {:p, "Do opłaty doliczasz dwie wysyłki, a przy powrocie spoza Unii także VAT i cło."},
      {:diagram, cost_diagram()},
      {:p,
       "Karta wysłana do Niemiec albo Francji nie opuszcza Unii, więc nie ma importu. " <>
         "Wraca spoza Unii tylko wtedy, gdy leci do USA. Tańsza droga, czyli procedura " <>
         "uszlachetniania biernego, wymaga pozwolenia uzyskanego przed wysłaniem karty."},
      {:p,
       "Koszt to opłata plus dwie wysyłki plus ewentualny VAT. Dopiero potem patrz na " <>
         "cenę slabu."}
    ]
  end

  # The bill as a stack: the fee and the two legs in the ink ramp, the import
  # charge outside the bracket. The bands are positions, not proportions, and
  # the legend says so.
  defp cost_diagram do
    %{
      kind: :cost_stack,
      numbered: false,
      labels: [
        "płacisz zawsze",
        "opłata firmy",
        "wysyłka tam",
        "wysyłka z powrotem",
        "tylko gdy slab wraca spoza Unii",
        "VAT i cło"
      ],
      title: "Rachunek za grading",
      description:
        "Rysunek stosu kosztów: opłata firmy, wysyłka tam i wysyłka z powrotem, " <>
          "a pod nimi VAT i cło, płatne tylko przy powrocie spoza Unii.",
      callouts: [
        "Opłata firmy: cennik podaje ją za kartę. CGC w Monachium liczy ceny brutto " <>
          "z 19% niemieckiego VAT, także dla prywatnych klientów spoza Niemiec.",
        "Wysyłka tam: cenę ustala przewoźnik. Nadaj paczkę śledzoną i ubezpieczoną na " <>
          "wartość karty.",
        "Wysyłka z powrotem: AOG podaje 12,99 € do Polski, do 5 kg, z ubezpieczeniem " <>
          "500 €. CGC i PCA nie podają jej w cenniku.",
        "VAT i cło: podstawą opodatkowania w imporcie jest wartość celna powiększona " <>
          "o należne cło.",
        "VAT płacisz na takich samych zasadach jak cło, także gdy cło wynosi 0%.",
        "Pasy pokazują kolejne pozycje rachunku, a nie ich wielkość."
      ]
    }
  end

  defp maths_section(data) do
    [
      {:h2, "Jak policzyć, czy się opłaca"},
      {:p,
       "Porównaj cenę slabu z najtańszą surową kartą tego samego druku i odejmij cały " <>
         "koszt. Jeśli dla tej karty nie ma oferty z gradingiem, nie zgaduj."},
      {:cases, %{cases: maths_cases(data), explanation: maths_note()}},
      {:steps, maths_steps()},
      {:p,
       "Bezpieczniej jest zakładać ocenę o jedno oczko niżej, niż wygląda na zdjęciu, " <>
         "i liczyć koszt dla tej niższej."}
    ]
  end

  defp maths_cases(data) do
    [
      raw_case(data.raw),
      slab_case(data.slab)
    ]
  end

  defp raw_case(nil) do
    %{
      title: "Karta surowa",
      tone: :a,
      lines: [line("Dziś", "brak ceny surowej karty w katalogu")]
    }
  end

  defp raw_case(raw) do
    lines =
      [line("Karta", raw.name)] ++
        if(raw.trend, do: [line("Trend Cardmarket", raw.trend)], else: []) ++
        [line("Oferta sklepu", raw.offer)]

    %{title: "Karta surowa", tone: :a, lines: lines}
  end

  defp slab_case(nil) do
    %{
      title: "Karta w slabie",
      tone: :neutral,
      lines: [line("Dziś", "żaden sklep z listy nie ma karty z gradingiem")]
    }
  end

  defp slab_case(slab) do
    %{
      title: "Karta w slabie",
      tone: :b,
      lines: [
        line("Karta", slab.name),
        line("Ocena", slab.grading),
        line("Cena", slab.price),
        line("Sklep", slab.shop),
        line("Trend Cardmarket", slab.cardmarket || "brak")
      ]
    }
  end

  defp maths_note do
    "Cena surowej karty to trend Cardmarket z ostatnich dni, bez dostawy; gdy sklep " <>
      "ma kartę, jego oferta stoi pod trendem. Cena slabu to cena z oferty sklepu, " <>
      "a trend Cardmarket jest pod nią osobno."
  end

  defp maths_steps do
    [
      %{
        title: "Cena slabu",
        text: "Weź cenę karty w slabie z listy ofert z gradingiem."
      },
      %{
        title: "Minus karta surowa",
        text: "Odejmij cenę najtańszej surowej karty tego samego druku."
      },
      %{
        title: "Minus koszt",
        text: "Odejmij opłatę i obie wysyłki; VAT i cło tylko przy powrocie spoza Unii."
      }
    ]
  end

  defp presend_section do
    [
      {:h2, "Zanim wyślesz: centering, światło, lupa, numer certyfikatu"},
      {:p,
       "Zmierzyć marginesy, obejrzeć powierzchnię w świetle i pod lupą, sfotografować " <>
         "kartę, a numer certyfikatu sprawdzić na stronie firmy."},
      {:steps, presend_steps()},
      {:diagram, wear_diagram()}
    ]
  end

  defp presend_steps do
    [
      %{
        title: "Centrowanie",
        text:
          "Zmierz linijką szerokość marginesów i porównaj z progiem firmy: 55/45 przy " <>
            "10 w PSA i CGC, 60/40 przy 9, 65/35 przy 8. AOG liczy 2,5% odchyłki na stronę."
      },
      %{
        title: "Światło",
        text:
          "Trzymaj kartę pod kątem do lampy. Rysy i wgniecenia widać wtedy, a nie " <>
            "w świetle prosto z góry."
      },
      %{
        title: "Lupa",
        text: "10× wystarczy, żeby zobaczyć białe kropki na krawędziach i drobne wgniecenia."
      },
      %{
        title: "Zdjęcia",
        text:
          "Zrób przód i tył pod kątem, jeszcze przed pakowaniem, i drugi raz po wyjęciu " <>
            "karty z koszulki."
      },
      %{
        title: "Numer certyfikatu",
        text:
          "Kupując slab, wpisz numer na stronie firmy: PSA, CGC, PCA i AOG. PSA sprawdza " <>
            "autentyczność i ślady retuszu, na przykład kolorowania i przycinania; tych " <>
            "samych śladów szukaj sam."
      }
    ]
  end

  # The page's opening photograph: the tool the page's own check starts with.
  # The loupe carries the size of its glass on the casing, so the caption names
  # it and says which magnification the check needs. Author and licence follow.
  defp open_photo do
    %{
      items: [
        %{
          src: "/images/guides/loupe.webp",
          alt: "Lupa jubilerska w mosiężnej oprawie na dłoni, z nadrukiem 30X21MM na obudowie."
        }
      ],
      caption: [
        "Lupa jubilerska: na obudowie ma rozmiar szkła, 30 × 21 mm; do krawędzi i narożników wystarczy powiększenie 10×."
      ],
      credit:
        "Zdjęcie: " <>
          ArticleText.link(
            "Billjones94, Wikimedia Commons",
            "https://commons.wikimedia.org/wiki/File:A_jeweller%27s_loupe.jpg"
          ) <> ", licencja CC BY-SA 4.0."
    }
  end

  defp not_to_send_section(data) do
    [
      {:h2, "Czego nie wysyłać"},
      {:p,
       "Nie wysyłaj falsyfikatów, kart naprawianych i kart, których cena surowa jest ułamkiem kosztu."},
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
      "**Karta tania** — najtańsza usługa AOG kosztuje 23,90 € i obejmuje kartę do " <>
        "100 € wartości. Przy karcie za kilkadziesiąt złotych grading nie ma z czego " <>
        "się zwrócić.",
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

  defp line(label, text), do: %{label: label, text: text}

  defp facts_note(checked_on) do
    Format.sentence(
      "Cenniki i skale PSA, CGC, AOG i PCA, przepisy celne i zdjęcia z Wikimedia " <>
        "Commons sprawdzone " <> Format.date(checked_on) <> "."
    )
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
      {"Biznes.gov.pl: uszlachetnianie bierne", "https://www.biznes.gov.pl/pl/portal/ou760"},
      {"Wikimedia Commons: lupa jubilerska, Billjones94, CC BY-SA 4.0",
       "https://commons.wikimedia.org/wiki/File:A_jeweller%27s_loupe.jpg"}
    ]
  end
end
