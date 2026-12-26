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

  The bill in "Ile kosztuje ocena jednej karty" reads the graded offers and the
  cheapest raw copy of the same print at render time and shows each term as the
  read or the firm's own price list has it. With no slab in the shops it prices
  one card at AOG, the only firm publishing both its fee and a return post to
  Poland, and names the outbound leg without a number.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Graded
  alias TcgCheap.Sealed.Market
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The companies' pages are policies with prices that change on their own
  # schedule; the note under the page carries the date they were read.
  @facts_checked_on ~D[2026-12-14]

  # The slabs the gallery shows.
  @slabs 4

  # The dearest card AOG's cheapest service takes, in euro.
  @aog_card_limit Decimal.new(100)

  # The graded read's own cap (`Graded.graded/2`): the gallery keeps only the
  # slabs with a mirrored photo, so it filters the whole read before taking four.
  @read_slabs 100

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
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    ranking = Rows.expensive_cards(region, limit: 1)
    graded = Graded.graded(region.market, limit: @read_slabs)
    slab = example_slab(graded, region.market)

    %{
      today: ranking.today,
      graded: graded.graded,
      graded_shops: graded.graded_shops,
      slabs: slab_rows(graded, region.market),
      slab: slab && slab_side(slab),
      raw: raw_side(slab),
      paths: %{
        graded: graded.graded > 0 && Paths.page_path(region, :graded_cards),
        value: ranking.card_value_path,
        cards: ranking.cards_path,
        abroad: Paths.page_path(region, {:article, :buying_abroad})
      },
      facts_checked_on: @facts_checked_on
    }
  end

  # The dearest slab whose raw copy AOG's fee in the bill covers: that service
  # takes a card worth up to 100 EUR, so a dearer card's sum would be wrong.
  defp example_slab(%{slabs: slabs, on: today}, market) do
    limit =
      Market.in_market(@aog_card_limit, Market.cardmarket_rate(market, today), market)

    limit && Enum.find(slabs, &(&1.raw && Decimal.compare(&1.raw.price, limit) != :gt))
  end

  # The gallery shows the slabs the bill's first line can be about, with the
  # shop's own photograph of the slab once the site has mirrored it, and the
  # price the shop asks. With nothing in stock today it still shows the
  # photographs it has, each without a price, and one line that says why; so
  # does a day whose slabs in stock have no mirrored photograph.
  defp slab_rows(%{slabs: slabs}, market) do
    case slabs |> Enum.filter(& &1.photo) |> Enum.take(@slabs) do
      [] ->
        market
        |> Graded.photographed(limit: @slabs)
        |> Enum.filter(& &1.photo)
        |> Enum.map(&gallery_row/1)

      photographed ->
        Enum.map(photographed, &gallery_row/1)
    end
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

  # The bill's second line: the cheapest raw copy of the slab's own print.
  defp raw_side(nil), do: nil

  defp raw_side(%{raw: raw}),
    do: %{price: Format.price(raw.price), basis: "oferta sklepu " <> raw.shop_name}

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
      {:h2, "Źródła"},
      {:sources, sources(), %{summary: sources_summary(data.facts_checked_on)}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Gradowanie opłaca się tylko wtedy, gdy slab sprzedasz drożej od surowej karty " <>
      "o więcej, niż zapłacisz firmie i za dwie wysyłki. Te koszty ponosisz z góry."
  end

  # The figures the lead does not already carry: the scale it names stays out.
  defp chips do
    [
      %{
        label: "CGC Economy",
        value: "22,61 €",
        caption: "za jedną kartę, z VAT",
        detail: nil
      },
      %{
        label: "Odesłanie z AOG",
        value: "12,99 €",
        caption: "paczka do 5 kg, ubezpieczona na 500 €",
        detail: nil
      }
    ]
  end

  # The page opens on the drawing of what a slab is: the label, the card, the
  # certificate number and the sealed case, each with its marker, which no
  # photograph explains. The real slabs the shops have stand in the section
  # about the grades, as the example those grades apply to.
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
        "Numer certyfikatu: sprawdzisz go w wyszukiwarce na stronie firmy.",
        "Zgrzewany pojemnik, trudny do otwarcia."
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
       "Na **narożnikach** liczą się kształt, ostrość, białe kropki i ślady cięcia. Na " <>
         "**krawędziach** wybielenia, nierówności i wgniecenia. Na **powierzchni** rysy, " <>
         "odciski, matowe plamy i printline, czyli cienka linia z drukarni."},
      {:p,
       "AOG podaje, ile waży każda z czterech rzeczy: centrowanie 18%, powierzchnia " <>
         "32%, krawędzie 25%, narożniki 25%. PCA wymienia tylko, na co w nich patrzy."}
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
        "Tył: przy 10 dopuszczają 75/25.",
        "AOG nie odejmuje punktu, dopóki marginesy różnią się najwyżej o 5%, czyli 2,5% na stronę."
      ]
    }
  end

  defp grades_section(data) do
    [
      {:h2, "Co oznaczają oceny 10, 9, 8 i 7"},
      {:diagram, grade_scale()},
      {:p, "PCA dodaje własne oceny: 10+ Collector i 9.5 New."},
      {:p,
       "Przy 8 PSA dopuszcza tylko minimalne postrzępienie jednego lub dwóch rogów. " <>
         "Róg wytarty na biało to już 7 albo mniej, więc policz koszt, zanim wyślesz kartę."}
    ] ++ slab_gallery(data.slabs) ++ [slab_check_note()]
  end

  # The real slabs as one row of pictures, one figure each so every caption
  # stands under its own photograph, the shop's picture of the slab with the
  # grade and the price that shop asks: the example the grades above describe.
  # Only a slab whose photograph the site has mirrored appears; a broken
  # picture never does. A gallery with no live offer carries one line about it
  # rather than a price on any picture.
  defp slab_gallery([]), do: []

  defp slab_gallery(rows) do
    [
      {:p, "Tak wyglądają slaby ze sklepów z naszej listy:"},
      {:slab_gallery, %{items: Enum.map(rows, &slab_item/1), note: gallery_note(rows)}}
    ]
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
    if Enum.any?(rows, & &1.in_stock),
      do: nil,
      else: "Żadnego z tych slabów nie ma dziś w sprzedaży."
  end

  # The certificate number is a buyer's check, not a step before sending, so it
  # stands with the real slabs it applies to.
  defp slab_check_note do
    {:p,
     "Kupujesz gotowy slab? Zanim zapłacisz, sprawdź numer z etykiety na stronie " <>
       "firmy, która go oceniła. Obejrzyj też kartę: PSA szuka śladów kolorowania " <>
       "i przycinania, więc ty szukaj tych samych."}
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
        "10: dla PSA to karta „praktycznie idealna”, z czterema ostrymi narożnikami " <>
          "i pełnym połyskiem. CGC ma Gem Mint 10, a Pristine 10 tylko przy centrowaniu 50/50.",
        "9: PSA dopuszcza jedną drobną wadę, na przykład błąd druku albo lekko " <>
          "złamaną biel brzegu, i centrowanie przodu 60/40. CGC chce ostrych narożników " <>
          "z drobnym zużyciem i pozwala na kilka drobinek.",
        "7: PSA dopuszcza lekkie zużycie powierzchni, lekkie postrzępienie kilku " <>
          "narożników i centrowanie przodu 70/30."
      ]
    }
  end

  defp routes_section(data) do
    [
      {:h2, "Kto przyjmie kartę z Polski"},
      {:p,
       "Wszystkie cztery mają biura w Unii. Ceny są za jedną kartę: trzy firmy liczą " <>
         "w euro, PSA w dolarach."},
      {:compare_list, firms()},
      {:details, "Adresy i warunki", [{:list, addresses()}, {:p, companies_note()}]}
    ] ++ graded_offer(data)
  end

  # One row per firm: the three numbers the choice turns on, and in the bold
  # line the one condition that decides a parcel. The streets and the fine
  # print sit behind the disclosure under the list.
  defp firms do
    %{
      columns: ["Najtańsza ocena", "Karta warta najwyżej", "Ile czekasz"],
      rows: [
        %{
          name: "PCA · Paryż",
          logo: "/images/brands/pca.png",
          key: "od 10 kart po 10,90 €",
          line: "Wysyłasz sam, z formularzem wysyłkowym w paczce.",
          cells: ["12,90 €", "249 €", "6 miesięcy"]
        },
        %{
          name: "CGC · Monachium",
          logo: "/images/brands/cgc.svg",
          key: "cena z VAT, od 25 kart po 20,23 €",
          line: "Wysyłasz sam po uzgodnieniu z biurem albo przez dealera.",
          cells: ["22,61 €", "1 000 €", "50 dni roboczych"]
        },
        %{
          name: "AOG · Schwaig",
          mark_text: "AOG",
          key: "Value Guard ubezpiecza kartę do 100 €",
          line: "Wysyłasz sam. Sklep i formularz są po niemiecku.",
          cells: ["23,90 €", "100 €", "ok. 35 dni roboczych"]
        },
        %{
          name: "PSA · Frankfurt",
          logo: "/images/brands/psa.png",
          key: "cennik jest tylko w dolarach",
          line: "Biuro działa od września 2026 i przyjmuje karty z całej Unii.",
          cells: ["39,99 $", "500 $", "75–85 dni roboczych"]
        }
      ]
    }
  end

  defp addresses do
    [
      "CGC: Elsenheimerstraße 63, 80687 Monachium. Na paczce napisz „CGC CARDS”. " <>
        "Bezpośrednio wyślesz tylko po uzgodnieniu z biurem i jako członek Collectors " <>
        "Society; wystarczy darmowe członkostwo Free. Bez członkostwa kartę wyślesz " <>
        "przez autoryzowanego dealera.",
      "AOG: Reichswaldstraße 52, 90571 Schwaig pod Norymbergą.",
      "PCA: 2, rue Raffet, 75016 Paryż."
    ]
  end

  defp companies_note do
    "Ceny CGC w Monachium zawierają 19% niemieckiego VAT, także dla prywatnego " <>
      "klienta spoza Niemiec. Najtańsza pojedyncza ocena, Economy, przyjmuje kartę " <>
      "wartą do 1 000 €. Tańszy Bulk wymaga 25 kart."
  end

  # The one count the page reads from its own list. The graded page answers 404
  # without a slab, so the link appears only when there is something behind it;
  # with nothing in the shops the sentence stays out, while the gallery keeps
  # the photographs it has, without prices.
  defp graded_offer(%{graded: 0}), do: []

  defp graded_offer(data) do
    [
      {:p,
       "Sklepy z naszej listy mają dziś " <>
         Format.offers(data.graded) <> " kart w slabach." <> graded_link(data)}
    ]
  end

  defp graded_link(%{paths: %{graded: path}}) when is_binary(path) do
    " Wszystkie znajdziesz na stronie " <> ArticleText.link("Gradowane karty", path) <> "."
  end

  defp graded_link(_data), do: ""

  # One bill for the whole page: the fee and the two legs, the import charge as
  # a condition, and the slab with the raw card it is compared with when the
  # read has them. A term the page has no number for keeps its name, and the
  # fee stays in euro, so a result across currencies is named, not summed.
  defp billing_section(data) do
    [
      {:h2, "Ile kosztuje ocena jednej karty"},
      {:p, "Do opłaty firmy doliczasz dwie wysyłki: tam i z powrotem."},
      {:basket, bill(data)},
      {:p, bill_line(data)},
      import_note(data),
      {:p, "Licz zysk dla oceny o oczko niższej, niż się spodziewasz."}
    ]
  end

  # The one case that brings Polish import charges, with the guide that explains
  # them. No rate is typed: the customs pages this page could read state none.
  defp import_note(%{paths: %{abroad: path}}) when is_binary(path) do
    {:p,
     "Gdy karta jedzie do USA, slab wraca do Polski jako import. Płacisz cło, a VAT " <>
       "od wartości celnej powiększonej o cło. Jak to policzyć, przeczytasz " <>
       "w przewodniku po " <> ArticleText.link("zakupach z zagranicy", path) <> "."}
  end

  defp import_note(_data) do
    {:p,
     "Gdy karta jedzie do USA, slab wraca do Polski jako import. Płacisz cło, a VAT " <>
       "od wartości celnej powiększonej o cło."}
  end

  defp bill(%{slab: nil}) do
    %{
      rows: bill_rows(),
      total: %{label: "Razem w AOG", value: "36,89 €"},
      caption:
        "36,89 € to ocena i odesłanie. Wysyłkę do AOG wyceni przewoźnik, więc jej tu " <>
          "nie doliczamy."
    }
  end

  defp bill(%{slab: slab, raw: raw}) do
    %{
      rows: [slab_row(slab), raw_row(raw) | bill_rows()],
      total: %{label: "Twój zysk", value: "cena slabu minus reszta"},
      caption:
        "Ceny slabu i surowej karty to oferty sklepów, bez dostawy. Opłata jest " <>
          "w euro, więc przelicz ją na złote, zanim odejmiesz."
    }
  end

  # The comparison's own sentence, or why the sum has no slab.
  defp bill_line(%{slab: nil, graded: 0}) do
    "Dziś żaden sklep z naszej listy nie sprzedaje slabu, więc nie znamy jego ceny. " <>
      "Gdy się pojawi, odejmij od niej cenę surowej karty, opłatę i obie wysyłki, " <>
      "przeliczone na złote."
  end

  defp bill_line(%{slab: nil}) do
    "Dziś żaden slab w sklepach nie ma surowej karty do 100 €, więc liczymy sam koszt oceny."
  end

  defp bill_line(_data) do
    "Porównaj cenę slabu z najtańszą surową kartą tego samego druku, a potem odejmij " <>
      "cały koszt."
  end

  defp slab_row(slab) do
    %{label: "Cena slabu", value: slab.price, note: slab.shop <> ", ocena " <> slab.grading}
  end

  defp raw_row(raw), do: %{label: "Karta surowa", value: raw.price, note: raw.basis}

  defp bill_rows do
    [
      %{
        label: "Ocena w AOG",
        value: "23,90 €",
        note: "karta warta do 100 €, z VAT"
      },
      %{
        label: "Wysyłka tam",
        value: "cena u przewoźnika",
        note: "śledzona i ubezpieczona na wartość karty"
      },
      %{
        label: "Wysyłka z powrotem",
        value: "12,99 €",
        note: "AOG odsyła do Polski paczkę do 5 kg"
      },
      %{
        label: "VAT i cło",
        value: "tylko spoza Unii",
        note: "VAT liczony od wartości celnej z cłem",
        dashed: true
      }
    ]
  end

  defp presend_section do
    [
      {:h2, "Jak sprawdzić kartę przed wysyłką"},
      {:p, "Zanim zapłacisz za ocenę, obejrzyj kartę sam:"},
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
          "Oświetl kartę z boku, lampą albo światłem z okna. Rysy i wgniecenia zobaczysz " <>
            "wtedy, a w świetle z góry nie."
      },
      %{
        title: "Lupa",
        text:
          "Wystarczy powiększenie 10×. Zobaczysz białe kropki na krawędziach i drobne wgniecenia."
      },
      %{
        title: "Zdjęcia",
        text: "Wyjmij kartę z koszulki, sfotografuj przód i tył prosto i z ukosa, potem zapakuj."
      }
    ]
  end

  defp not_to_send_section(data) do
    [
      {:h2, "Jakich kart nie wysyłać"},
      {:p, "Cztery rodzaje kart lepiej zostawić w domu:"},
      {:list, not_to_send()},
      {:p, value_link(data)}
    ]
  end

  defp not_to_send do
    [
      "**Podróbka** — PSA najpierw sprawdza, czy karta jest oryginalna, a PCA " <>
        "podróbki w ogóle nie przyjmie.",
      "**Karta po naprawach** — PSA szuka śladów przycinania i kolorowania, a PCA " <>
        "nie przyjmie karty z zamaskowanymi wadami.",
      "**Tania karta** — sama ocena w AOG i odesłanie kosztują 36,89 €, czyli około " <>
        "165 zł, a do tego dochodzi wysyłka tam. Karta za kilkadziesiąt złotych tego " <>
        "nie odrobi.",
      "**Mocno zniszczona karta** — ocena opisze jej stan, ale go nie poprawi."
    ]
  end

  defp wear_diagram do
    %{
      kind: :card_wear,
      title: "Gdzie karta się zużywa",
      description:
        "Rysunek trzech miejsc, w których karta się zużywa: wybielonego narożnika, " <>
          "rysy na powierzchni i złamania po zagięciu.",
      callouts: [
        "Róg: białe przetarcie zobaczysz pod światło.",
        "Rysa na powierzchni obniża ocenę.",
        "Złamanie: po zagięciu karta nie wróci do 10."
      ]
    }
  end

  defp value_link(%{paths: %{value: path}}) when is_binary(path) do
    "Zanim cokolwiek wyślesz, sprawdź, ile karta jest warta. Jak to zrobić, " <>
      "przeczytasz w " <> ArticleText.link("przewodniku po wycenie kart", path) <> "."
  end

  defp value_link(_data) do
    "Zanim cokolwiek wyślesz, sprawdź, ile karta jest warta."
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
