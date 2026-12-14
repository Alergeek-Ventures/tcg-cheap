defmodule TcgCheapWeb.Articles.Poland.Grading do
  @moduledoc """
  Poland's "Grading kart Pokémon: czy warto?": the four things a grade is made
  of, what 10, 9, 8 and 7 allow, the European offices that take a parcel from
  Poland, the whole bill and the home check before a card is sent, with today's
  count of graded offers in the guide's shops.

  PSA's price list and grading standards, CGC's German pages and scale, AOG's
  price ladder and scale, PCA's price list and resources and the Polish
  customs pages are quoted from the pages in "Źródła", read on
  @facts_checked_on. Every fee is the company's own figure in its own
  currency; the page prints no shipping estimate, because no carrier publishes
  one it could quote, and no VAT rate, because no customs page it could open
  states one.

  The bill in "Ile to naprawdę kosztuje" reads the graded offers and the
  cheapest raw copy of the same print at render time and shows each term as the
  read or the firm's own price list has it. With no slab in the shops it prices
  one card at AOG, the only firm publishing both its fee and a return post to
  Poland, and names the outbound leg without a number.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Graded
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The companies' pages are policies with prices that change on their own
  # schedule; the note under the page carries the date they were read.
  @facts_checked_on ~D[2026-12-14]

  # The bill compares the dearest slab the shops have; four is enough to sort it.
  @slabs 4

  @description "Co oceniają PSA, CGC, AOG i PCA, ile kosztuje wysłanie karty " <>
                 "z Polski, kiedy gradowanie się opłaca i jak sprawdzić kartę przed wysyłką."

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
      slabs: slab_rows(graded, region.market),
      slab: slab && slab_side(slab),
      raw: raw_side(slab, card),
      paths: %{
        graded: graded.graded > 0 && Paths.page_path(region, :graded_cards),
        value: ranking.card_value_path,
        cards: ranking.cards_path,
        abroad: Paths.page_path(region, {:article, :buying_abroad})
      },
      facts_checked_on: @facts_checked_on
    }
  end

  # The gallery shows the slabs the bill's first line can be about, with the
  # shop's own photograph of the slab once the site has mirrored it, and the
  # price the shop asks. With nothing in stock today it still shows the
  # photographs it has, each without a price, and one line that says why.
  defp slab_rows(%{graded: 0}, market) do
    market
    |> Graded.photographed(limit: @slabs)
    |> Enum.filter(& &1.photo)
    |> Enum.take(@slabs)
    |> Enum.map(&gallery_row/1)
  end

  defp slab_rows(%{slabs: slabs}, _market) do
    slabs
    |> Enum.filter(& &1.photo)
    |> Enum.take(@slabs)
    |> Enum.map(&gallery_row/1)
  end

  defp gallery_row(slab) do
    %{
      name: slab.card.name,
      grading: slab.grading,
      # The read counts only offers in stock today, so the caption's price is
      # today's asking price of a live offer, never one already sold.
      price: if(slab.in_stock, do: Format.price(slab.price)),
      shop: slab.shop_name,
      photo: slab.photo,
      in_stock: slab.in_stock
    }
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
      {:intro, %{lead: lead(), chips: chips(), opening: opening(data)}},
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
    "Gradowanie opłaca się tylko wtedy, gdy slab jest droższy od surowej karty " <>
      "o więcej niż opłata firmie i dwie wysyłki. Płacisz je przed sprzedażą. " <>
      "Slab to karta w zamkniętym pojemniku z etykietą i oceną od 1 do 10."
  end

  # The figures the lead does not already carry: the scale it names stays out.
  defp chips do
    [
      %{label: "Firmy", value: "4", caption: "opisane firmy z biurem w UE", detail: nil},
      %{
        label: "CGC Economy",
        value: "22,61 €",
        caption: "za jedną kartę, z VAT",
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

  # The page opens on the real slabs the shops have, each with its grade and the
  # price that shop asks, so the answer to "is it worth it" stands before the
  # first paragraph. With no slab in stock the photographs still stand, without
  # prices and with the line that says so; only a page that has no slab
  # photograph at all falls back to the drawing of what a slab is.
  defp opening(%{slabs: []}), do: [{:diagram, slab_diagram()}]

  defp opening(%{slabs: slabs}), do: slab_gallery(slabs)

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
       "Ocenę tworzą cztery rzeczy: centrowanie, narożniki, krawędzie i powierzchnia. " <>
         "Każda firma opisuje je po swojemu. Centrowanie zmierzysz linijką, reszty nie."},
      {:diagram, centering_diagram()},
      {:p,
       "**Narożniki** to ostrość, białe kropki i rozdwojenia. **Krawędzie** to " <>
         "wybielenia, nierówności i wgniecenia, a **powierzchnia** to rysy, odciski, " <>
         "matowe plamy i printline, czyli cienka linia po druku."},
      {:p,
       "AOG podaje wagi: centrowanie 18%, powierzchnia 32%, krawędzie 25%, narożniki " <>
         "25%. PCA mówi tylko, na co patrzy w każdej z nich."}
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

  defp grades_section(_data) do
    [
      {:h2, "Co znaczy 10, 9, 8 i 7"},
      {:diagram, grade_scale()},
      {:p, "PCA dodaje własne oceny: 10+ Collector i 9.5 New."},
      {:p,
       "Róg starty na biało to już 7. Przy 7 PSA dopuszcza lekkie przetarcie na kilku " <>
         "narożnikach, a przy 8 tylko minimalne postrzępienie jednego lub dwóch rogów. " <>
         "Zanim wyślesz taką kartę, policz koszt."}
    ] ++ [slab_check_note()]
  end

  # The slabs as one row of pictures, one figure each so every caption stands
  # under its own photograph, the shop's picture of the slab with the grade and
  # the price that shop asks. Only a slab whose photograph the site has
  # mirrored appears; a broken picture never does. A gallery with no live offer
  # carries one line about it rather than a price on any picture.
  defp slab_gallery(rows) do
    [{:slab_gallery, %{items: Enum.map(rows, &slab_item/1), note: gallery_note(rows)}}]
  end

  defp slab_item(row) do
    %{
      src: row.photo,
      alt: "Slab: " <> row.name <> ", ocena " <> row.grading <> ", oferta sklepu " <> row.shop,
      caption:
        [row.name, "ocena " <> row.grading, row.price, row.shop]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" · ")
    }
  end

  defp gallery_note(rows) do
    if Enum.any?(rows, & &1.in_stock), do: nil, else: "Te slabs nie są dziś na sprzedaż."
  end

  # The certificate number is a buyer's check, not a step before sending, so it
  # stands with the real slabs it applies to.
  defp slab_check_note do
    {:p,
     "Kupujesz gotowy slab? Wpisz numer z etykiety na stronie firmy (PSA, CGC, " <>
       "PCA, AOG), zanim zapłacisz. PSA sprawdza też ślady retuszu, na przykład " <>
       "kolorowania i przycinania — tych samych śladów szukaj sam."}
  end

  # Three grades, three magnified corners: the wear each one allows is drawn on
  # the corner and spelled out in the legend, since no card face may carry
  # another firm's artwork.
  defp grade_scale do
    %{
      kind: :grade_scale,
      numbered: false,
      labels: ["10", "9", "7"],
      title: "Skala ocen",
      description:
        "Rysunek trzech powiększonych narożników kart z ocenami 10, 9 i 7: czysty " <>
          "narożnik, narożnik z lekko złamaną bielą brzegu i narożnik wytarty na biało.",
      callouts: [
        "10: PSA „virtually perfect” — cztery ostre narożniki i pełny połysk. CGC: Gem " <>
          "Mint 10, a Pristine 10 wymaga centrowania 50/50.",
        "9: PSA dopuszcza tylko jedną drobną wadę, na przykład błąd druku albo lekko " <>
          "złamaną biel brzegu, i centrowanie 60/40. CGC: ostre narożniki z drobnym " <>
          "zużyciem i kilka drobinek.",
        "7: PSA — lekki ślad zużycia na powierzchni i lekkie przetarcie na kilku " <>
          "narożnikach; centrowanie 70/30."
      ]
    }
  end

  defp routes_section(data) do
    [
      {:h2, "Kto przyjmie kartę z Polski"},
      {:p, "Każda firma podaje cenę za kartę we własnej walucie."},
      {:compare_list, firms()},
      {:details, "Adresy i warunki", [{:list, addresses()}, {:p, companies_note()}]}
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
          line: "Bezpośrednio; do paczki dołącz formularz wysyłkowy.",
          cells: ["12,90 €", "249 €", "6 miesięcy"]
        },
        %{
          name: "CGC · Monachium",
          logo: "/images/brands/cgc.svg",
          logo_name: "CGC",
          key: "ceny brutto, z VAT; Bulk od 25 kart po 20,23 €",
          line: "Bezpośrednio, po uzgodnieniu.",
          cells: ["22,61 €", "1 000 €", "50 dni roboczych"]
        },
        %{
          name: "AOG · Schwaig",
          logo: "/images/brands/aog.jpg",
          logo_name: "AOG",
          logo_tall: true,
          key: "limit to suma Value Guard",
          line: "Bezpośrednio; sklep i formularz po niemiecku.",
          cells: ["23,90 €", "100 €", "ok. 35 dni roboczych"]
        },
        %{
          name: "PSA · Frankfurt",
          icon: :firm,
          key: "cennik tylko w dolarach",
          line: "Biuro od września 2026, zgłoszenia z Unii.",
          cells: ["39,99 $", "500 $", "75–85 dni roboczych"]
        }
      ]
    }
  end

  defp addresses do
    [
      "CGC: Elsenheimerstraße 63, 80687 Monachium; na paczce napisz „CGC CARDS”. " <>
        "Do monachijskiego biura wysyłasz po uzgodnieniu i jako członek Collectors " <>
        "Society — wystarczy darmowe członkostwo Free. Bez tego zostaje autoryzowany " <>
        "dealer.",
      "AOG: Reichswaldstraße 52, 90571 Schwaig pod Norymbergą.",
      "PCA: 2, rue Raffet, 75016 Paryż."
    ]
  end

  defp companies_note do
    "Limit to najwyższa wartość karty, jaką firma przyjmie w danym progu. Ceny CGC " <>
      "w Monachium są brutto, z 19% niemieckiego VAT — także dla prywatnych klientów " <>
      "spoza Niemiec. Economy przyjmuje kartę do 1 000 €, a Bulk wymaga 25 kart. " <>
      "PCA liczy 12,90 € za kartę, a od 10 kart 10,90 €."
  end

  # The one count the page reads from its own list. The graded page answers 404
  # without a slab, so the link appears only when there is something behind it;
  # with nothing in the shops the sentence stays out, while the gallery keeps
  # the photographs it has, without prices.
  defp graded_offer(%{graded: 0}), do: []

  defp graded_offer(data) do
    [
      {:p,
       "Dziś karty z gradowaniem ma " <>
         Format.offers(data.graded) <> " w sklepach z listy." <> graded_link(data)}
    ]
  end

  defp graded_link(%{paths: %{graded: path}}) when is_binary(path) do
    " Wszystkie: " <> ArticleText.link("Gradowane karty", path) <> "."
  end

  defp graded_link(_data), do: ""

  # One bill for the whole page: the fee and the two legs, the import charge as
  # a condition, and the slab with the raw card it is compared with when the
  # read has them. A term the page has no number for keeps its name, and the
  # fee stays in euro, so a result across currencies is named, not summed.
  defp billing_section(data) do
    [
      {:h2, "Ile to naprawdę kosztuje"},
      {:p, "Do opłaty doliczasz dwie wysyłki."},
      {:basket, bill(data)},
      {:p, bill_line(data)},
      import_note(data),
      {:p, "Licz koszt dla oceny o jedno oczko niższej, niż wygląda na zdjęciu."}
    ]
  end

  # The one case that brings Polish import charges, with the guide that explains
  # them. No rate is typed: the customs pages this page could read state none.
  defp import_note(%{paths: %{abroad: path}}) when is_binary(path) do
    {:p,
     "Gdy karta jedzie do USA, slab wraca do Polski jako import: od wartości celnej " <>
       "płacisz cło i VAT. Jak to policzyć, opisują " <>
       ArticleText.link("zakupy z zagranicy", path) <> "."}
  end

  defp import_note(_data) do
    {:p,
     "Gdy karta jedzie do USA, slab wraca do Polski jako import: od wartości celnej " <>
       "płacisz cło i VAT."}
  end

  defp bill(%{slab: nil}) do
    %{
      rows: bill_rows(),
      total: %{label: "Razem w AOG", value: "36,89 €"},
      caption: "23,90 € za kartę i 12,99 € za odesłanie do 5 kg. Wysyłkę tam wycenia przewoźnik."
    }
  end

  defp bill(%{slab: slab, raw: raw}) do
    %{
      rows: [slab_row(slab), raw_row(raw) | bill_rows()],
      total: %{label: "Zostaje po kosztach", value: "różnica cen"},
      caption:
        "Cena slabu pochodzi z oferty sklepu, a karta surowa to trend Cardmarket " <>
          "z ostatnich dni, bez dostawy. Opłata jest w euro, więc przelicz ją, zanim " <>
          "odejmiesz."
    }
  end

  # The comparison's own sentence, or today's count when there is no slab.
  defp bill_line(%{slab: nil}) do
    "Dziś żaden sklep z listy nie ma slabu, więc nie podajemy ceny i jej nie zgadujemy. " <>
      "Gdy będzie, odejmiesz od niej cenę surowej karty, opłatę i dwie wysyłki, " <>
      "przeliczając euro."
  end

  defp bill_line(_data) do
    "Porównaj cenę slabu z najtańszą surową kartą tego samego druku, a potem odejmij " <>
      "cały koszt."
  end

  defp slab_row(slab) do
    %{label: "Cena slabu", value: slab.price, note: slab.shop <> ", ocena " <> slab.grading}
  end

  defp raw_row(nil), do: %{label: "Karta surowa", value: "brak ceny dziś"}

  defp raw_row(raw), do: %{label: "Karta surowa", value: raw.price, note: raw.basis}

  defp bill_rows do
    [
      %{
        label: "Opłata firmy (AOG)",
        value: "23,90 €",
        note: "za kartę do 100 €, z VAT"
      },
      %{
        label: "Wysyłka tam",
        value: "wg przewoźnika",
        note: "śledzona i ubezpieczona na wartość karty"
      },
      %{
        label: "Wysyłka z powrotem",
        value: "12,99 €",
        note: "AOG do Polski, do 5 kg"
      },
      %{
        label: "VAT i cło",
        value: "tylko spoza Unii",
        note: "podstawa: wartość celna plus cło",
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
        text: "10× wystarczy. Zobaczysz białe kropki na krawędziach i drobne wgniecenia."
      },
      %{
        title: "Zdjęcia",
        text:
          "Wyjmij kartę z koszulki, sfotografuj przód i tył prosto i pod kątem, potem zapakuj."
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
      "**Karta po naprawach** — przycinania i kolorowania szukają wszystkie firmy. " <>
        "Nie wysyłaj karty, która ma takie ślady.",
      "**Karta tania** — opłata AOG i odesłanie to 36,89 €, czyli około 165 zł, bez " <>
        "wysyłki tam. Karta za kilkadziesiąt złotych tego nie odrobi.",
      "**Karta bardzo zniszczona** — gradowanie opisuje stan, nie poprawia go."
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
      "Cenniki i skale PSA, CGC, AOG i PCA oraz przepisy celne sprawdziliśmy " <>
        Format.date(checked_on) <> "."
    )
  end

  defp sources_summary(checked_on) do
    "Źródła (" <>
      Integer.to_string(length(sources())) <> ") · sprawdzone " <> Format.date(checked_on)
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
