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
  median with its three examples reads the card-value spread; both keep an
  honest empty state, and the caption under the opening row names the price
  basis so no tile promises a buy-back rate.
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
      examples: if(value.spread, do: example_tiles(value.cards), else: []),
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

  # The three examples the value read names: the first two are priced by the
  # shop offer the spread counts, so their tile says so instead of claiming the
  # trend; the dearest keeps its shop's asking price under its trend.
  defp example_tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: Format.price(row.price),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: example_note(row),
        path: row.path,
        image: row.image
      }
    end)
  end

  defp example_note(%{price_from: :offer, basis: :domestic} = row),
    do: row.shop_name <> " · cena sklepu w Polsce"

  defp example_note(%{price_from: :offer} = row), do: row.shop_name <> " · cena sklepu"

  defp example_note(
         %{offer_price: %Decimal{} = price, basis: :abroad, delivery: :included} = row
       ),
       do: row.shop_name <> " · " <> Format.price(price) <> " · z dostawą do Polski"

  defp example_note(%{offer_price: %Decimal{} = price} = row),
    do: row.shop_name <> " · " <> Format.price(price) <> " · dostawa na stronie karty"

  defp example_note(_row), do: "trend Cardmarket, brak oferty sklepu"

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
          "Bulk " <>
            Format.price(Decimal.new("0.10")) <>
            " za kartę · karty wartościowe 50–70% · przelew lub kredyt sklepowy",
        delivery: nil
      },
      %{
        key: "swiatkart",
        name: "Świat Kart",
        url: "https://swiatkart.pl/pl/i/Skup-kart-TCG/15",
        note: "najczęściej 60–80% najniższych ofert Cardmarket · przelew lub voucher",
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
      {:intro, %{lead: lead(), chips: chips()}}
    ] ++
      opening(data) ++
      value_section(data) ++
      vinted_section() ++
      paying_section() ++
      packing_section() ++
      bundle_section() ++
      dispute_section() ++
      tax_section() ++
      places_section(data) ++
      choice_section(data.paths) ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Źródła"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Na Vinted sprzedający nie płaci nic, a kupujący dopłaca zwykle 5% + 2,90 zł. " <>
      "Cardmarket bierze 5% od karty, skup płaci 50–80% wartości od razu. " <>
      "Bulk sprzedasz w skupie, zwykłą kartę na Vinted, a drogi hit na Cardmarkecie."
  end

  defp chips do
    [
      %{
        label: "Vinted",
        value: "0 zł",
        caption: "sprzedający nie płaci",
        detail: nil
      },
      %{
        label: "Cardmarket",
        value: "5%",
        caption: "od karty, do 100 €",
        detail: nil
      },
      %{
        label: "Skup",
        value: "50–80%",
        caption: "wartości karty",
        detail: nil
      },
      %{
        label: "OLX",
        value: "8%",
        caption: "w Kolekcjach",
        detail: nil
      }
    ]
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
    "Najdroższa karta w katalogu. Cena to trend Cardmarket bez dostawy; gdy sklep " <>
      "ma kartę, pod trendem jest jego oferta. Skup płaci procent tej wartości, nie " <>
      "tę kwotę. Zdjęcia pochodzą z ofert sklepów w katalogu."
  end

  defp dearest_caption(count) when count in 2..4 do
    Format.number(count) <>
      " najdroższe karty w katalogu. Cena to trend Cardmarket bez dostawy; gdy sklep " <>
      "ma kartę, pod trendem jest jego oferta. Skup płaci procent tej wartości, nie " <>
      "tę kwotę. Zdjęcia pochodzą z ofert sklepów w katalogu."
  end

  defp dearest_caption(count) do
    Format.number(count) <>
      " najdroższych kart w katalogu. Cena to trend Cardmarket bez dostawy; gdy sklep " <>
      "ma kartę, pod trendem jest jego oferta. Skup płaci procent tej wartości, nie " <>
      "tę kwotę. Zdjęcia pochodzą z ofert sklepów w katalogu."
  end

  defp value_section(data) do
    [
      {:h2, "Najpierw sprawdź, ile karta jest warta"},
      {:p,
       "Wartość pojedynczej karty sprawdzisz w katalogu. Cena, którą pokazujemy, to " <>
         "trend Cardmarket z ostatnich dni, bez kosztu przesyłki."},
      {:p, median_sentence(data)}
    ] ++ examples(data) ++ [{:p, thresholds()}, {:p, value_link(data.paths.card_value)}]
  end

  defp median_sentence(%{median: nil}),
    do: "Dziś katalog nie ma dość ofert ze sklepów w Polsce, żeby podać medianę ceny karty."

  defp median_sentence(%{median: median, median_count: count}) do
    "Mediana ceny karty to " <>
      Format.price(median) <> ": połowa z " <> Format.cards_of(count) <> " kosztuje mniej."
  end

  # The examples come from the spread's own read; without a spread there is no
  # cheap and no middle card to name, so the block keeps the sentence rather
  # than the ranking's next dearest tiles under a sentence about cheap cards.
  defp examples(%{examples: []}) do
    [
      {:p,
       "Dziś katalog nie ma dość ofert ze sklepów w Polsce, żeby pokazać przykłady " <>
         "kart w trzech przedziałach cen."}
    ]
  end

  defp examples(%{examples: rows}) do
    [{:p, examples_sentence(length(rows))}, {:cards, rows}]
  end

  defp examples_sentence(1), do: "Jeden przykład z katalogu:"

  defp examples_sentence(2), do: "Dwa przykłady z katalogu: tania i droga karta."

  defp examples_sentence(3), do: "Trzy przykłady z katalogu: tania, średnia i droga karta."

  defp examples_sentence(count) do
    Format.number(count) <> " przykładów z katalogu."
  end

  # Plain-word advice, not a figure read from the catalogue: the bands are
  # round enough for a reader to place their own card in one.
  defp thresholds do
    "Trzy progi, które wystarczą do decyzji: kilka złotych za kartę to bulk, czyli " <>
      "karty sprzedawane setkami; kilkadziesiąt–kilkaset złotych to pojedyncza karta, " <>
      "którą ktoś kupi ze zdjęcia; powyżej tysiąca złotych kupujący chce już pewności, " <>
      "że karta jest oryginalna."
  end

  defp value_link(nil),
    do: "Jak czytać cenę karty, pokazuje przewodnik po wycenie kart."

  defp value_link(path) do
    "Jak czytać cenę karty, pokazuje " <>
      ArticleText.link("przewodnik po wycenie kart", path) <> "."
  end

  defp vinted_section do
    [
      {:h2, "Vinted: od ogłoszenia do pieniędzy na koncie"},
      {:p,
       "Wystawiasz kartę w kategorii Hobby i kolekcjonerstwo\u00A0→\u00A0Karty " <>
         "kolekcjonerskie. Podkategorie: pojedyncze karty, zestawy, boostery i booster " <>
         "boxy, talie, niepocięte arkusze."},
      {:timeline, order_timeline()},
      {:p,
       "Portfel to konto, na którym Vinted trzyma twoje pieniądze do wypłaty. Nie " <>
         "musisz wypłacać od razu — możesz zapłacić nimi za kolejne zakupy."}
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
              text: "kupujący płaci i kupuje etykietę; ty ją drukujesz i naklejasz",
              state: :neutral
            },
            %{
              when: "5 dni roboczych",
              text: "na nadanie; po tym zamówienie anuluje się samo, a kupujący dostaje zwrot",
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
      {:p,
       "Sprzedający nie płaci nic; kupujący dopłaca Opłatę Vinted — zwykle " <>
         "5% + 2,90 zł — i kupuje etykietę."},
      {:cases, who_pays()},
      {:p,
       "Ile dokładnie: opłata zależy od przedmiotu, wartości zamówienia i tego, czy " <>
         "kupujący bierze jeden przedmiot, czy zestaw. Kwotę widzisz w podsumowaniu " <>
         "zamówienia."},
      {:p,
       "Czego nie zmienisz: rozmiar przesyłki wybierasz przy wystawianiu; po zakupie " <>
         "nie zmienisz ani rozmiaru, ani przewoźnika."}
    ]
  end

  # Two sides of one payment: the seller's zero in green, because it is the
  # reader's right, and the buyer's bill in ink.
  defp who_pays do
    %{
      cases: [
        %{
          title: "Sprzedający: 0 zł",
          tone: :right,
          lines: [
            %{
              label: "Za wystawienie",
              text: "nic; Vinted nie pobiera opłat za zamieszczanie ani sprzedaż."
            },
            %{
              label: "Za sprzedaż",
              text: "nic; po zakończeniu transakcji pełna kwota trafia do Portfela."
            },
            %{label: "Etykieta", text: "kupuje ją kupujący; ty ją drukujesz i naklejasz."}
          ]
        },
        %{
          title: "Kupujący płaci",
          tone: :neutral,
          lines: [
            %{
              label: "Opłata Vinted",
              text: "zwykle 5% + 2,90 zł, dodana do ceny zamówienia."
            },
            %{
              label: "Etykieta",
              text: "wybiera przewoźnika i kupuje etykietę przy „Kup teraz”."
            },
            %{
              label: "Kwota",
              text: "zależy od przedmiotu i zamówienia; widać ją w podsumowaniu."
            }
          ]
        }
      ]
    }
  end

  defp packing_section do
    [
      {:h2, "Jak zapakować jedną kartę"},
      {:p,
       "Karta w koszulce i sztywnej osłonie, całość w kopercie z wyściółką. Kopert " <>
         "bez wyściółki Vinted wprost odradza."},
      {:photos, sleeve_photo()},
      {:diagram, card_post_drawing()},
      {:steps, packing_steps()},
      {:p,
       "Przed wysłaniem zrób zdjęcia karty i zapakowanej paczki, w środku i na " <>
         "zewnątrz. Jeśli kupujący zgłosi problem z transportem, te zdjęcia rozwiązują " <>
         "sprawę najszybciej."}
    ]
  end

  # The one real photograph on the page: a card in its sleeve, from the free
  # licence the draft names, kept small and centred so a phone sees it whole.
  defp sleeve_photo do
    %{
      single: true,
      items: [
        %{
          src: "/images/guides/sleeved-card.webp",
          alt: "Karta do gry w przezroczystej plastikowej koszulce, położona na tekturze."
        }
      ],
      caption: [
        "Koszulka to pierwsza warstwa — reszta zależy od tego, jak sztywno chcesz ją " <>
          "zabezpieczyć."
      ],
      credit:
        "Zdjęcie: " <>
          ArticleText.link(
            "Lord Belbury, Wikimedia Commons",
            "https://commons.wikimedia.org/wiki/File:Sleeved_playing_card.jpg"
          ) <> ", licencja CC BY-SA 4.0."
    }
  end

  defp card_post_drawing do
    %{
      kind: :card_post,
      title: "Trzy warstwy jednej karty",
      description:
        "Trzy panele: karta w koszulce, karta w sztywnej osłonie między tekturkami " <>
          "i koperta z wyściółką z etykietą kupującego.",
      labels: ["Koszulka", "Sztywna osłona", "Koperta z wyściółką"],
      callouts: []
    }
  end

  defp packing_steps do
    [
      %{
        title: "Koszulka",
        text:
          "Karta do koszulki, potem do sztywnej osłony (toploader) albo między dwie " <>
            "tekturki."
      },
      %{
        title: "Taśma",
        text: "Osłonę zaklej taśmą, żeby karta nie wysunęła się w drodze."
      },
      %{
        title: "Koperta",
        text: "Całość do koperty bąbelkowej albo pudełka; wolną przestrzeń wypełnij."
      }
    ]
  end

  defp bundle_section do
    [
      {:h2, "Kilka kart naraz"},
      {:cases, bundle_cases()},
      {:p,
       "**Uwaga:** konto prywatne na Vinted nie służy do sprzedaży komercyjnej. " <>
         "Kupowanie boosterów po to, żeby rozdzielać je na karty i sprzedawać z zyskiem, " <>
         "Vinted nazywa odsprzedażą i nie pozwala na nią na koncie prywatnym."}
    ]
  end

  defp bundle_cases do
    %{
      cases: [
        %{
          title: "Pakiet",
          tone: :a,
          lines: [
            %{label: "Co to", text: "jedno ogłoszenie z maksymalnie 5 przedmiotami."},
            %{
              label: "Zdjęcie i nazwa",
              text: "pierwsze zdjęcie pokazuje wszystkie; w nazwie jest „pakiet” albo „zestaw”."
            },
            %{
              label: "Cena",
              text: "dotyczy całości, a przedmiotów nie wystawiasz osobno."
            }
          ]
        },
        %{
          title: "Zestaw",
          tone: :b,
          lines: [
            %{label: "Co to", text: "kilka twoich ogłoszeń kupionych razem."},
            %{label: "Co daje", text: "kupujący oszczędza na przesyłce."},
            %{label: "Zniżka", text: "możesz ustawić rabat za liczbę przedmiotów."}
          ]
        }
      ]
    }
  end

  defp dispute_section do
    [
      {:h2, "Vinted: spór o stan karty"},
      {:p,
       "Kupujący ma 2 dni kalendarzowe na zgłoszenie, że karta znacznie różni się od " <>
         "opisu. Różnice, które nie wpływają na wygląd ani użytkowanie, nie wystarczą — " <>
         "jeśli biały róg jest na zdjęciu, kupujący widział go przed zakupem."},
      {:cases, dispute_cases()},
      {:diagram, wear_drawing()},
      {:p,
       "Bezpieczniej sfotografować kartę bez koszulki: przód i tył, cztery rogi " <>
         "i każde przetarcie. Przy droższej karcie poproś w opisie o przesyłkę śledzoną — " <>
         "wybór należy do kupującego."},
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

  # The shared wear drawing: the three marks a photograph of the card has to
  # show before the parcel leaves.
  defp wear_drawing do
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
    }
  end

  defp donts do
    [
      "Nie dogaduj się poza platformą: płatność bez „Kup teraz” nie ma żadnej ochrony.",
      "Nie przenoś rozmowy na SMS ani do innej aplikacji.",
      "Nie sprzedawaj podróbek — to zakaz, a sprzedaż może skończyć się postępowaniem " <>
        "cywilnym lub karnym.",
      "Nie licz na weryfikację karty: usługa Vinted dotyczy wybranych ogłoszeń " <>
        "z przedmiotami designerskimi i kosztuje 45 zł za przedmiot; może ją wykupić " <>
        "tylko kupujący."
    ]
  end

  defp tax_section do
    [
      {:h2, "Podatek: zgłoszenie do KAS to nie podatek"},
      {:p,
       "Platforma zgłasza twoją sprzedaż po 30 transakcjach albo 2000 euro, ale to nie " <>
         "znaczy, że płacisz podatek — a sprzedaż własnych rzeczy po pół roku od końca " <>
         "miesiąca nabycia nie podlega PIT w ogóle."},
      {:cases, tax_cases()},
      {:note,
       "To nie jest porada podatkowa. Jeśli kupujesz karty po to, żeby je sprzedawać, " <>
         "to inna sytuacja niż sprzedaż własnej kolekcji — zapytaj księgową."}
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
              text: "przekazanie danych o sprzedaży do urzędu skarbowego."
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
                "PIT-36, część E, wiersz „Odpłatne zbycie rzeczy określonych w art. 10 " <>
                  "ust. 1 pkt 8 lit. d”."
            },
            %{
              label: "Do kiedy",
              text: "od 15 lutego do 30 kwietnia następnego roku."
            },
            %{
              label: "Od czego",
              text:
                "od dochodu: przychód minus koszty nabycia; karta kupiona za 300 zł " <>
                  "i sprzedana za 250 zł to strata."
            }
          ]
        }
      ]
    }
  end

  defp places_section(data) do
    [
      {:h2, "Cztery miejsca obok siebie"},
      {:p,
       "Na Vinted sprzedający nie płaci nic, na OLX procent tylko z „Zapłać, jeśli " <>
         "sprzedasz”, Allegro Lokalnie bierze 7,9% przy Kup teraz, a Cardmarket 5% od " <>
         "karty."},
      {:compare, places_compare()},
      {:p,
       "OLX: w Kolekcjach „Zapłać, jeśli sprzedasz” to 8% ceny przedmiotu. Pakiet " <>
         "Ochronny to płatna ochrona kupującego: przy sporze masz 120 godzin na " <>
         "wyjaśnienia i dowody, OLX rozpatruje zgłoszenie do 30 dni, a zwrot idzie na " <>
         "twój koszt."},
      {:p,
       "Allegro Lokalnie: opłatę płacisz tylko wtedy, gdy sprzedasz przez Kup teraz " <>
         "albo licytację. Samo wystawienie jest bezpłatne."},
      {:p,
       "Terminu, w którym OLX i Allegro Lokalnie wypłacają pieniądze sprzedającemu, " <>
         "nie mamy potwierdzonego w ich pomocy — sprawdź go, zanim wystawisz droższą " <>
         "kartę."},
      {:p,
       "Cardmarket: prowizja to 5% od karty, maksymalnie 100 €. Przy przesyłce " <>
         "śledzonej pieniądze trzyma Trustee — Cardmarket wypłaca je po potwierdzeniu " <>
         "odbioru przez kupującego."},
      {:p,
       "Trustee kosztuje 0,5–1% wartości zamówienia, zależnie od metody wysyłki, ale " <>
         "tabela opłat nie mówi, kto tę opłatę płaci — nie wliczamy jej więc do kosztów " <>
         "sprzedającego."},
      {:timeline, trustee_timeline()},
      {:p,
       "Skup płaci od razu 50–80% wartości karty, czyli mniej niż rynek. Dwa polskie " <>
         "sklepy publikują, co skupują i ile płacą; to nie jest pełna lista skupów."},
      {:shops, data.shops}
    ]
  end

  defp places_compare do
    %{
      columns: ["Vinted", "OLX", "Allegro Lokalnie", "Cardmarket"],
      rows: [
        ["Opłata sprzedającego", "0 zł", "0 zł lub 8%", "7,9%", "5%"],
        [
          "Kiedy pieniądze",
          "Portfel +2 dni, konto +5",
          "brak potwierdzonego terminu",
          "brak potwierdzonego terminu",
          "po potwierdzeniu odbioru"
        ],
        [
          "Co chroni",
          "2 dni na zgłoszenie",
          "Pakiet Ochronny",
          "Ochrona Kupujących",
          "Trustee przy śledzonej"
        ]
      ]
    }
  end

  # The Trustee's own calendar: the money waits through every step, so every
  # step is navy and the legend says what that colour means.
  defp trustee_timeline do
    %{
      title: "Trustee: droga do potwierdzenia odbioru",
      legend: [%{state: :hold, label: "pieniądze czekają u Cardmarketu"}],
      paths: [
        %{
          label: "Trustee",
          steps: [
            %{
              when: "2 dni robocze",
              text: "Kupujący nie potwierdził odbioru; sprzedawca kontaktuje się z nim.",
              state: :hold
            },
            %{
              when: "3 dni robocze",
              text:
                "Po kolejnych 3 dniach roboczych sprzedawca zgłasza sprawę do pomocy " <>
                  "Cardmarket.",
              state: :hold
            },
            %{
              when: "7 dni",
              text:
                "Cardmarket wyznacza kupującemu 7 dni i po tym terminie potwierdza " <>
                  "odbiór, jeśli nie wpłynie zgłoszenie problemu.",
              state: :hold
            }
          ]
        }
      ]
    }
  end

  defp choice_section(paths) do
    [
      {:h2, "Co wybrać"},
      {:list,
       [
         bulk_choice(paths.bulk),
         vinted_choice(),
         cardmarket_choice(paths.guarantee),
         grading_choice(paths.grading),
         collection_choice(),
         flip_choice(),
         buying_choice(paths.second_hand)
       ]}
    ]
  end

  defp bulk_choice(path) do
    "**Masz pudełko commonów i uncommonów:** skup płaci 10 gr za kartę, więc " <>
      "sprzedawaj setkami albo oddaj całość. Więcej o bulku: " <>
      link_or_text("bulk kart Pokémon", path) <> "."
  end

  defp vinted_choice do
    "**Masz pojedynczą kartę za kilkadziesiąt złotych:** Vinted, bo kupujący płaci " <>
      "etykietę i opłatę, a ty dostajesz całą cenę."
  end

  defp cardmarket_choice(path) do
    "**Masz kartę za ponad tysiąc złotych:** Cardmarket z Trustee — kupujący " <>
      "potwierdza odbiór, zanim zobaczysz pieniądze. Jak działa ochrona kupującego: " <>
      link_or_text("Cardmarket i zwroty", path) <> "."
  end

  defp grading_choice(path) do
    "**Karta może być warta więcej po ocenie:** grading zmienia cenę i sposób " <>
      "sprzedaży, opisujemy go osobno: " <> link_or_text("grading kart Pokémon", path) <> "."
  end

  defp collection_choice do
    "**Sprzedajesz kolekcję:** wycena w skupie jest szybsza niż sto ogłoszeń, a " <>
      "60–80% najniższej oferty Cardmarket to często więcej, niż dostaniesz za bulk."
  end

  defp flip_choice do
    "**Kupujesz boostery, żeby sprzedawać karty:** to sprzedaż komercyjna, a Vinted " <>
      "nie pozwala na nią na koncie prywatnym."
  end

  defp buying_choice(path) do
    "Używane karty — na co patrzeć przy zakupie: " <>
      link_or_text("używane karty Pokémon", path) <> "."
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label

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
      {"Świat Kart: skup kart TCG", "https://swiatkart.pl/pl/i/Skup-kart-TCG/15"},
      {"Wikimedia Commons: karta w koszulce, Lord Belbury, CC BY-SA 4.0",
       "https://commons.wikimedia.org/wiki/File:Sleeved_playing_card.jpg"}
    ]
  end
end
