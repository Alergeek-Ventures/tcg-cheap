defmodule TcgCheapWeb.Articles.Poland.WhereToSell do
  @moduledoc """
  Poland's "Gdzie sprzedać karty Pokémon w Polsce? Vinted, Cardmarket i skup":
  the places a collector can sell to, what each charges, when the money arrives
  and how one card is packed and defended in a dispute, with Vinted's order
  ladder as the page's centre.

  Vinted's help pages, pricelist and Regulamin, the Polish tax pages, OLX's
  help, Allegro Lokalnie's page and Cardmarket's fee table are quoted from the
  pages in the sources, read on `@facts_checked_on`. Cardmarket's Trustee fee
  is left out of the seller's costs: the fee table names the amount but not the
  side that pays it. The two buy-back desks keep the terms their own pages
  publish.

  The opening row reads the catalogue's dearest cards at render time, and the
  median reads the card-value spread; both keep an honest empty state, and the
  caption under the opening row names the price basis so no tile promises a
  buy-back rate.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format}

  # The marketplaces' rules, the tax pages and the desks' terms are policies,
  # not prices that move with today's market; the tiles carry their own date.
  @facts_checked_on ~D[2026-12-14]

  # Four tiles make a full row on a wide screen.
  @tiles 4

  @description "Vinted bez prowizji od sprzedającego, Cardmarket 5% od karty, " <>
                 "skup 50–80%, OLX 8% w Kolekcjach. Opłaty, terminy wypłat i spory o stan karty."

  @impl true
  def topic, do: :where_to_sell

  @impl true
  def slug, do: "gdzie-sprzedac-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie sprzedać karty Pokémon w Polsce? Vinted, Cardmarket i skup"

  @impl true
  def description(_data), do: @description

  # The prices change with the ranking, so the page is dated to that read; the
  # rules keep their own date in the note.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    ranking = Rows.expensive_cards(region, limit: @tiles)
    value = Rows.card_value(region, examples: :rule)

    %{
      today: ranking.today,
      cards: card_tiles(ranking.cards),
      dearest: length(ranking.cards),
      median: value.spread && value.spread.median,
      median_count: value.spread && value.spread.count,
      paths: %{
        card_value: Article.path(region, :card_value),
        bulk: Article.path(region, :bulk),
        guarantee: Article.path(region, :cardmarket_guarantee),
        grading: Article.path(region, :grading),
        second_hand: Article.path(region, :second_hand)
      },
      shops: shops(),
      facts_checked_on: @facts_checked_on
    }
  end

  # The ranking's dearest cards at the price each row names; a buy-back is a
  # share of that price, not the price.
  defp card_tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: Format.price(row.price),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: tile_note(row),
        path: row.path,
        image: row.image
      }
    end)
  end

  # Each tile says whose price it holds: no shop means the Cardmarket trend, and
  # a shop's row says the basis the card page prints.
  defp tile_note(%{shop_name: nil}), do: "brak oferty sklepu"

  defp tile_note(%{basis: :abroad, delivery: :included} = row),
    do: row.shop_name <> " · " <> offer(row) <> " · z dostawą do Polski"

  defp tile_note(%{basis: :abroad} = row),
    do: row.shop_name <> " · " <> offer(row) <> " · dostawa na stronie karty"

  defp tile_note(row), do: row.shop_name <> " · " <> offer(row) <> " · bez dostawy"

  defp offer(row), do: Format.price(row.offer_price)

  # The two buy-back desks with the terms each publishes. The rate is the
  # shop's own; a desk pays a share of a card's value, never the shop price the
  # tiles above show.
  defp shops do
    [
      %{
        key: "cardgallery",
        name: "Card Gallery",
        url: "https://cardgallery.pl/skup-kart-pokemon",
        note:
          "bulk " <>
            Format.price(Decimal.new("0.10")) <>
            " · wartościowe 50–70% · przelew lub kredyt sklepowy",
        delivery: nil
      },
      %{
        key: "swiatkart",
        name: "Świat Kart",
        url: "https://swiatkart.pl/pl/i/Skup-kart-TCG/15",
        note: "60–80% najniższej oferty · przelew lub voucher",
        delivery: nil
      }
    ]
  end

  # The home page's picture: the dearest card the page's own tile row draws.
  @impl true
  def cover(%{cards: cards}) do
    case Enum.find_value(cards, & &1.image) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:intro, %{lead: lead(), chips: [], opening: opening(data)}}
    ] ++
      [{:toc, "Spis treści"}] ++
      places_section() ++
      choice_section(data) ++
      vinted_section() ++
      paying_section() ++
      packing_section() ++
      bundle_section() ++
      dispute_section() ++
      cardmarket_section(data) ++
      olx_section() ++
      allegro_section() ++
      buy_list_section(data) ++
      tax_section() ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Źródła"},
        {:sources, sources(), %{summary: sources_summary(data.facts_checked_on)}}
      ]
  end

  defp lead do
    "Z karty zostaje ci tyle, ile nie zabierze miejsce sprzedaży: jego opłata, czas " <>
      "i ryzyko sporu. Vinted nie zabiera sprzedającemu nic, Cardmarket bierze 5% od " <>
      "karty, a skup płaci 50–80% wartości. Kupujący na Vinted dopłaca 5% + 2,90 zł."
  end

  # The opening figure: the catalogue's dearest cards as the tiles the page
  # already reads, with the price basis and the photo source under them. An
  # empty ranking keeps the honest sentence instead of a blank row.
  defp opening(%{cards: [], dearest: 0}) do
    [{:p, "Dziś żadna karta z rankingu nie ma ceny, więc nie pokazujemy kafelków."}]
  end

  defp opening(%{cards: cards, dearest: count}) do
    [{:cards, cards}, {:caption, dearest_caption(count)}]
  end

  defp dearest_caption(1) do
    "Najdroższa karta w katalogu; cena to trend Cardmarket bez dostawy."
  end

  defp dearest_caption(count) when count in 2..4 do
    Format.number(count) <> " najdroższe karty; ceny to trend Cardmarket bez dostawy."
  end

  defp dearest_caption(count) do
    Format.number(count) <> " najdroższych kart; ceny to trend Cardmarket bez dostawy."
  end

  defp median_sentence(%{median: nil}),
    do: "Dziś katalog nie ma dość ofert ze sklepów w Polsce, żeby podać medianę ceny karty."

  defp median_sentence(%{median: median, median_count: count}) do
    "Mediana ceny karty to " <>
      Format.price(median) <> ": połowa z " <> Format.cards_of(count) <> " kosztuje mniej."
  end

  # Plain-word advice, not a figure read from the catalogue: the bands are
  # round enough for a reader to place their own card in one.
  defp thresholds do
    "Kilka złotych to bulk, kilkadziesiąt–kilkaset złotych to pojedyncza karta " <>
      "ze zdjęcia, a powyżej tysiąca kupujący chce pewności, że jest oryginalna."
  end

  defp value_link(nil),
    do: "Jak czytać cenę karty, pokazuje przewodnik po wycenie kart."

  defp value_link(path) do
    "Jak czytać cenę karty, pokazuje " <>
      ArticleText.link("przewodnik po wycenie kart", path) <> "."
  end

  defp vinted_section do
    [
      {:h2, "Vinted: od ogłoszenia do pieniędzy na koncie",
       %{src: "/images/brands/vinted.svg", name: "Vinted"}},
      {:p,
       "Wystawiasz kartę w kategorii Hobby i kolekcjonerstwo\u00A0→\u00A0Karty " <>
         "kolekcjonerskie: pojedyncze karty, zestawy, boostery, talie, arkusze."},
      {:timeline, order_timeline()}
    ]
  end

  # The order's own calendar. The one deadline the seller meets is orange, the
  # buyer's window is navy because the money waits there, and the two steps
  # that bring the money to the seller stay ink, as "the seller gets paid" does
  # everywhere in the kit.
  defp order_timeline do
    %{
      title: "Ścieżka zamówienia",
      legend: [
        %{state: :act, label: "twój termin"},
        %{state: :hold, label: "okno kupującego, pieniądze czekają"},
        %{state: :neutral, label: "pieniądze do ciebie"}
      ],
      paths: [
        %{
          label: "Zamówienie",
          steps: [
            %{
              when: "Wystawiasz",
              text: "własne zdjęcia prawdziwej karty, bez linków do innych stron",
              state: :neutral
            },
            %{
              when: "Kup teraz",
              text: "kupujący płaci i kupuje etykietę",
              state: :neutral
            },
            %{
              when: "5 dni roboczych",
              text: "na nadanie; potem anuluje się samo, a kupujący dostaje zwrot",
              state: :act
            },
            %{
              when: "2 dni kalendarzowe",
              text:
                "kupujący ma na „Wszystko OK” albo „Mam problem”; bez ruchu zamówienie " <>
                  "kończy się samo",
              state: :hold
            },
            %{
              when: "2 dni",
              text: "od zakończenia płatność wchodzi do Portfela",
              state: :neutral
            },
            %{
              when: "Do 5 dni roboczych",
              text: "wypłata z Portfela na konto w polskim banku, tylko w złotych",
              state: :neutral
            }
          ]
        }
      ]
    }
  end

  defp paying_section do
    [
      {:h2, "Vinted: kto płaci za co"},
      {:basket,
       %{
         rows: [
           %{
             label: "Opłata Vinted",
             value: "5% + 2,90 zł",
             note:
               "Dodaje ją kupujący; zależy od przedmiotu i zamówienia, a kwota jest w podsumowaniu."
           },
           %{
             label: "Etykieta",
             value: "kupuje kupujący",
             note:
               "Ty ją drukujesz i naklejasz; rozmiar i przewoźnika wybierasz przy " <>
                 "wystawianiu — potem ich nie zmienisz."
           }
         ],
         total: %{label: "Dla ciebie", value: "cała cena karty"}
       }}
    ]
  end

  defp packing_section do
    [
      {:h2, "Jak zapakować jedną kartę"},
      {:diagram, card_post_drawing()},
      {:p,
       "Kopert bez wyściółki Vinted odradza. Zrób zdjęcia karty i zapakowanej paczki, " <>
         "w środku i na zewnątrz — przy sporze o transport rozstrzygają najszybciej."}
    ]
  end

  # The three layers in the order they go on: a marker on each panel, the line
  # beside it saying what that layer is for.
  defp card_post_drawing do
    %{
      kind: :card_post,
      title: "Trzy warstwy jednej karty",
      description:
        "Rysunek trzech paneli: karta w koszulce, ta sama karta w sztywnej osłonie " <>
          "zaklejonej taśmą i koperta z wyściółką.",
      callouts: [
        "Koszulka: karta do koszulki, potem do sztywnej osłony albo między dwie tekturki.",
        "Sztywna osłona (toploader): zaklej ją taśmą, żeby karta nie wysunęła się w drodze.",
        "Koperta z wyściółką: wolną przestrzeń wypełnij, żeby karta się nie przesuwała."
      ]
    }
  end

  defp bundle_section do
    [
      {:h2, "Kilka kart naraz"},
      {:table, ["", "Pakiet", "Zestaw"],
       [
         [
           "Co to",
           "jedno ogłoszenie, do 5 przedmiotów",
           "kilka twoich ogłoszeń razem"
         ],
         [
           "Zdjęcie i nazwa",
           "zdjęcie pokazuje wszystkie; w nazwie „pakiet” lub „zestaw”",
           "każde ma własne zdjęcie i nazwę"
         ],
         [
           "Cena",
           "za całość, bez wystawiania osobno",
           "za każde; rabat za liczbę, jedna wysyłka"
         ]
       ]},
      {:p,
       "**Uwaga:** konto prywatne nie służy do sprzedaży komercyjnej: rozdzielanie " <>
         "boosterów na karty to odsprzedaż."}
    ]
  end

  defp dispute_section do
    [
      {:h2, "Vinted: spór o stan karty"},
      {:p,
       "Kupujący ma 2 dni kalendarzowe na zgłoszenie, że karta znacznie różni się od " <>
         "opisu. Różnice bez wpływu na wygląd ani użytkowanie nie wystarczą: biały róg " <>
         "ze zdjęcia kupujący widział. Bezpieczniej sfotografować kartę bez koszulki: " <>
         "przód, tył, cztery rogi i przetarcia."},
      {:cases, dispute_cases()},
      {:list, donts()}
    ]
  end

  # The condition dispute is not a deadline of the reader's, so it stays ink;
  # the counterfeit claim is one, in orange.
  defp dispute_cases do
    %{
      cases: [
        %{
          title: "Karta różni się od opisu",
          tone: :neutral,
          lines: [
            %{
              label: "Co zgłasza kupujący",
              text:
                "uszkodzenia, których nie opisałeś i nie pokazałeś: rysy, zagięcia, " <>
                  "przetarcia, braki."
            },
            %{
              label: "Zwrot",
              text: "kupujący płaci za przesyłkę zwrotną, chyba że umówicie się inaczej."
            },
            %{
              label: "Twoje 2 dni",
              text: "na potwierdzenie, że karta do ciebie wróciła."
            }
          ]
        },
        %{
          title: "Zarzut podróbki",
          tone: :warn,
          lines: [
            %{
              label: "Twój czas",
              text: "48 godzin na dowód, że karta jest oryginalna."
            },
            %{
              label: "Bez dowodu",
              text: "transakcja jest anulowana, a kupujący nie odsyła karty."
            },
            %{
              label: "Dowód",
              text: "zdjęcia, paragon albo potwierdzenie zakupu."
            }
          ]
        }
      ]
    }
  end

  defp donts do
    [
      "Nie dogaduj się poza platformą ani nie przenoś rozmowy na SMS lub inną aplikację: " <>
        "płatność bez " <>
        "„Kup teraz” nie ma żadnej ochrony.",
      "Nie sprzedawaj podróbek — to zakaz, a sprzedaż może skończyć się sprawą cywilną " <>
        "lub karną.",
      "Nie licz na weryfikację karty: usługa dotyczy przedmiotów designerskich, kosztuje " <>
        "45 zł za przedmiot i wykupuje ją tylko kupujący."
    ]
  end

  defp tax_section do
    [
      {:h2, "Podatek: zgłoszenie do KAS to nie podatek"},
      {:p,
       "Sprzedaż własnych rzeczy po pół roku od końca miesiąca nabycia nie podlega PIT " <>
         "w ogóle — raport nie jest podatkiem."},
      {:cases, tax_cases()},
      {:note,
       "To nie jest porada podatkowa: kupowanie kart na sprzedaż to inna sytuacja niż " <>
         "sprzedaż kolekcji — zapytaj księgową."}
    ]
  end

  # The report is paperwork in ink; the tax itself is what the six-month rule
  # decides, and its filing window is the one deadline here, in orange.
  defp tax_cases do
    %{
      cases: [
        %{
          title: "Raport do KAS",
          tone: :neutral,
          lines: [
            %{
              label: "Kiedy",
              text: "30 transakcji albo 2000 euro (około 8600 zł) w roku."
            },
            %{
              label: "Co to jest",
              text: "platforma przekazuje dane o twojej sprzedaży do urzędu skarbowego."
            },
            %{
              label: "Czy to podatek",
              text: "nie; wypełnienie raportu nie oznacza obowiązku zapłaty."
            }
          ]
        },
        %{
          title: "Podatek",
          tone: :warn,
          lines: [
            %{
              label: "Kiedy",
              text:
                "sprzedaż przed upływem pół roku od końca miesiąca nabycia, poza " <>
                  "działalnością gospodarczą."
            },
            %{
              label: "Gdzie",
              text:
                "PIT-36, część E, wiersz „Odpłatne zbycie rzeczy… art. 10 ust. 1 pkt 8 lit. d”."
            },
            %{
              label: "Do kiedy",
              text: "od 15 lutego do 30 kwietnia następnego roku."
            },
            %{
              label: "Od czego",
              text:
                "od dochodu: przychód minus koszty nabycia; karta za 300 zł sprzedana za 250 zł to strata."
            }
          ]
        }
      ]
    }
  end

  # A: the options side by side, before the reader is told how to use any one of
  # them. The platform sections below keep this order.
  defp places_section do
    [
      {:h2, "Cztery miejsca obok siebie"},
      {:compare_list, places_compare()}
    ]
  end

  # The four places side by side: what each one takes, when the money arrives,
  # and what protects the seller while it travels. The row itself names the one
  # consequence that decides the choice on this page.
  defp places_compare do
    %{
      columns: ["Opłata", "Kiedy pieniądze", "Co chroni"],
      rows: [
        %{
          icon: :marketplace,
          name: "Vinted",
          logo: "/images/brands/vinted.svg",
          key: "cała cena zostaje u ciebie",
          line: "Kupujący płaci Opłatę i etykietę.",
          cells: ["0 zł", "portfel +2 dni", "2 dni na zgłoszenie"]
        },
        %{
          icon: :abroad,
          name: "Cardmarket",
          logo: "/images/brands/cardmarket.png",
          key: "pieniądze trzyma Trustee",
          line: "Trustee 0,5–1% przy przesyłce śledzonej; wypłata po potwierdzeniu odbioru.",
          cells: ["5%, maks. 100 €", "po potwierdzeniu", "Trustee"]
        },
        %{
          icon: :local,
          name: "OLX",
          logo: "/images/brands/olx.svg",
          key: "procent tylko, gdy sprzedasz",
          line: "„Zapłać, jeśli sprzedasz” w Kolekcjach.",
          cells: ["0 zł lub 8% ceny", "terminu nie znamy", "Pakiet Ochronny"]
        },
        %{
          icon: :auction,
          name: "Allegro Lokalnie",
          key: "płacisz od sprzedaży, nie od ogłoszenia",
          line: "7,9% przy Kup teraz lub licytacji; wystawienie bezpłatne.",
          cells: ["7,9%", "terminu nie znamy", "Ochrona Kupujących"]
        }
      ]
    }
  end

  # C, one section per platform in A's order. Cardmarket's dossier is the fee,
  # Trustee and the payout rule; the rest of its money path is the other guide.
  defp cardmarket_section(data) do
    [
      {:h2, "Cardmarket: sprzedaż z Trustee",
       %{src: "/images/brands/cardmarket.png", name: "Cardmarket"}},
      {:p,
       "Prowizja to 5% ceny karty, maksymalnie 100 €; Trustee przy przesyłce śledzonej " <>
         "kosztuje 0,5–1%, a pieniądze wypłaca po potwierdzeniu odbioru. Kto płaci Trustee, " <>
         "tabela nie mówi — nie wliczamy jej do kosztów; droga pieniędzy: " <>
         link_or_text("Cardmarket i zwroty", data.paths.guarantee) <> "."}
    ]
  end

  defp olx_section do
    [
      {:h2, "OLX: ogłoszenie i Pakiet Ochronny", %{src: "/images/brands/olx.svg", name: "OLX"}},
      {:p,
       "Wystawiasz w Kolekcjach. „Zapłać, jeśli sprzedasz” to 8% ceny i płacisz je " <>
         "dopiero po sprzedaży; bez niego ogłoszenie jest bezpłatne. Pakiet Ochronny to " <>
         "płatna ochrona kupującego — 120 godzin na dowody, zgłoszenie do 30 dni, zwrot na " <>
         "twój koszt. Terminu wypłaty nie znamy."}
    ]
  end

  defp allegro_section do
    [
      {:h2, "Allegro Lokalnie: Kup teraz albo licytacja"},
      {:p,
       "Wystawienie jest bezpłatne; sprzedaż kosztuje 7,9% — przy Kup teraz i przy " <>
         "licytacji. Kupującego chroni Ochrona Kupujących, a terminu wypłaty nie znamy."}
    ]
  end

  defp buy_list_section(data) do
    [
      {:h2, "Skup: cała kolekcja naraz"},
      {:p,
       "Skup płaci 60–80% najniższej oferty i jest szybszy niż sto ogłoszeń; dwa sklepy " <>
         "podają stawki, to nie pełna lista."},
      {:shops, data.shops}
    ]
  end

  # The page's answer stands under the opening, one row per situation the reader
  # may be in: what they have, where it sells, and the one thing that decides it.
  defp choice_section(data) do
    paths = data.paths

    [
      {:h2, "Co wybrać: co masz, gdzie to sprzedać"},
      {:p, median_sentence(data) <> " " <> thresholds()},
      {:compare_list,
       %{
         rows: [
           %{
             icon: :desk,
             name: "Commony i uncommony",
             key: "skup: 10 gr za kartę",
             line: "Setkami albo całością; " <> link_or_text("bulk", paths.bulk) <> "."
           },
           %{
             icon: :marketplace,
             name: "Pojedyncza karta",
             key: "Vinted: cała cena",
             line: "Kupujący płaci etykietę i opłatę."
           },
           %{
             icon: :forum,
             name: "Karta za ponad tysiąc złotych",
             key: "Cardmarket z Trustee",
             line:
               "Pieniądze po odbiorze; " <>
                 link_or_text("jak działa ochrona", paths.guarantee) <> "."
           },
           %{
             icon: :shop,
             name: "Cała kolekcja",
             key: "wycena w skupie",
             line: "Szybciej niż sto ogłoszeń; 60–80% najniższej oferty."
           },
           %{
             icon: :firm,
             name: "Karta po ocenie",
             key: "grading: nowa cena",
             line:
               "Zmienia cenę i sposób sprzedaży; " <>
                 link_or_text("grading kart Pokémon", paths.grading) <> "."
           }
         ]
       }},
      {:p,
       value_link(paths.card_value) <>
         " Kupujesz używane karty? Na co patrzeć: " <>
         link_or_text("używane karty Pokémon", paths.second_hand) <> "."}
    ]
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label

  # The disclosure's own line: how many pages the claims came from and when they
  # were read, so a reader knows what is behind it without opening it.
  defp sources_summary(checked_on) do
    "Źródła (" <>
      Integer.to_string(length(sources())) <> ") · czytane " <> Format.date(checked_on)
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Zasady Vinted, OLX, Allegro Lokalnie, Cardmarketu i polskie przepisy " <>
        "podatkowe sprawdzone " <> Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Vinted: karty kolekcjonerskie", "https://www.vinted.pl/catalog/4874-hc_trading_cards"},
      {"Vinted: jakie przedmioty mogę sprzedawać?", "https://www.vinted.pl/help/1095"},
      {"Vinted: reguły katalogu", "https://www.vinted.pl/catalog-rules"},
      {"Vinted: czy sprzedawanie jest bezpłatne?",
       "https://www.vinted.pl/help/373-czy-sprzedawanie-na-vinted-jest-bezplatne"},
      {"Vinted: cennik", "https://www.vinted.pl/pricelist"},
      {"Vinted: jak działa wysyłka?", "https://www.vinted.pl/help/234"},
      {"Vinted: jak zapakować przedmiot?", "https://www.vinted.pl/help/65"},
      {"Vinted: jak wybrać rozmiar przesyłki?",
       "https://www.vinted.pl/help/51-jak-wybrac-poprawny-rozmiar-przesylki"},
      {"Vinted: podstawy sprzedaży", "https://www.vinted.pl/help/26-selling-basics"},
      {"Vinted: kiedy otrzymam pieniądze?", "https://www.vinted.pl/help/465"},
      {"Vinted: kiedy zamówienie jest zakończone?", "https://www.vinted.pl/help/235"},
      {"Vinted: czym są środki oczekujące?", "https://www.vinted.pl/help/460"},
      {"Vinted: jak wypłacić zarobione środki?",
       "https://www.vinted.pl/help/68-jak-wyp%C5%82acic-zarobione-srodki"},
      {"Vinted: sprzedaż więcej niż jednego przedmiotu",
       "https://www.vinted.pl/help/4/257-sprzedaz-wiecej-niz-jednego-przedmiotu-w-zestawie"},
      {"Vinted: kupowanie zestawu", "https://www.vinted.pl/help/3/260-kupowanie-zestawu"},
      {"Vinted: zniżka na zestawy",
       "https://www.vinted.pl/help/3/422-ustawienie-znizki-na-zestawy"},
      {"Vinted: co oznacza „znacznie różni się od opisu”", "https://www.vinted.pl/help/1090"},
      {"Vinted: sprzedaż komercyjna", "https://www.vinted.pl/help/1120-sprzedaz-komercyjna"},
      {"Vinted: weryfikacja przedmiotów", "https://www.vinted.pl/help/1147"},
      {"Vinted: rozmawianie na czacie", "https://www.vinted.pl/help/1594"},
      {"Vinted: DAC7 – co należy wiedzieć",
       "https://www.vinted.pl/help/1149-dac7-co-nalezy-wiedziec"},
      {"Vinted: regulamin (obowiązuje od 08-10-2026)",
       "https://legal-assets.vinted.com/legal/terms/pl/pl-PL/terms-and-conditions-v12.pdf"},
      {"Podatki.gov.pl: zbycie rzeczy ruchomej",
       "https://podatki.gov.pl/podatki-osobiste/pit/informacje-podstawowe/co-jest-opodatkowane/zbycie-rzeczy-ruchomej"},
      {"Podatki.gov.pl: DPI – Digital Platform Information",
       "https://www.podatki.gov.pl/podatkowa-wspolpraca-miedzynarodowa/dpi-digital-platform-information"},
      {"OLX: zapłać, jeśli sprzedasz",
       "https://pomoc.olx.pl/olxplhelp/s/article/jak-dzia%C5%82a-zap%C5%82a%C4%87-je%C5%9Bli-sprzedasz-V37-olx"},
      {"OLX: Pakiet Ochronny",
       "https://pomoc.olx.pl/olxplhelp/s/article/za%C5%82%C4%85cznik-nr-8-pakiet-ochronny-olx-V20-olx"},
      {"OLX: regulamin, ogłoszenia bezpłatne",
       "https://pomoc.olx.pl/olxplhelp/sfc/servlet.shepherd/document/download/069Wy00000RKIB1IAP"},
      {"Allegro Lokalnie: sprzedaj teraz", "https://allegrolokalnie.pl/o/sprzedaj-teraz"},
      {"Cardmarket: opłaty", "https://www.cardmarket.com/en/Policies/Fees"},
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Card Gallery: skup kart Pokémon", "https://cardgallery.pl/skup-kart-pokemon"},
      {"Świat Kart: skup kart TCG", "https://swiatkart.pl/pl/i/Skup-kart-TCG/15"}
    ]
  end
end
