defmodule TcgCheapWeb.Articles.Poland.WhereToSell do
  @moduledoc """
  Poland's "Gdzie sprzedać karty Pokémon w Polsce? Vinted, Cardmarket i skup":
  the places a collector can sell to, what each charges, when the money arrives
  and how one card is packed and defended in a dispute, with Vinted's order
  ladder as the page's centre.

  Vinted's help pages, pricelist and Regulamin, the Polish tax pages, OLX's
  help, Allegro's and Allegro Lokalnie's help and Cardmarket's fee table are
  quoted from the pages in the sources, read on `@facts_checked_on`.
  Cardmarket's Trustee Service is the buyer's fee, 0,5–1% of the order's
  articles, as the fee table states it. The two buy-back desks keep the terms
  their own pages publish.

  The opening row shows the cards the card-value read names for a seller: a
  cheap one, a middle one and a dear one, each at its Cardmarket trend with the
  shop's lowest offer under it, as the card lists draw a card. The row keeps an
  honest empty state, and the caption under it names the price basis, so no
  tile promises a buy-back rate.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article
  alias TcgCheapWeb.Article.Layouts
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format}

  # The marketplaces' rules, the tax pages and the desks' terms are policies,
  # not prices that move with today's market; the tiles carry their own date.
  @facts_checked_on ~D[2026-12-14]

  @description "Vinted bez prowizji od sprzedającego, Cardmarket 5% od karty, " <>
                 "skup 50–70% wartości i 60–80% najniższej oferty Cardmarket, " <>
                 "OLX 8% w Kolekcjach."

  @impl true
  def topic, do: :where_to_sell

  @impl true
  def slug, do: "gdzie-sprzedac-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie sprzedać karty Pokémon w Polsce? Vinted, Cardmarket i skup"

  @impl true
  def description(_data), do: @description

  # The prices change with the read, so the page is dated to that read; the
  # rules keep their own date in the note.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    value = Rows.card_value(region)

    %{
      today: value.today,
      cards: card_tiles(value.cards),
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

  # The three cards a seller usually holds, as the value read names them: a
  # cheap one, a middle one and a dear one, each at its Cardmarket trend, with
  # the shop's lowest offer under it. A card whose trend the read does not have
  # says so instead of borrowing the shop's price.
  defp card_tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: card_price(row),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: Layouts.offer_line(row, tile_text()) || tile_text().no_offer,
        path: row.path,
        image: row.image
      }
    end)
  end

  defp card_price(%{price: nil}), do: tile_text().market_unknown
  defp card_price(%{price: price}), do: Format.price(price)

  # The words the shared offer line reads: a Polish shop prices a card without
  # delivery, while a shop abroad says whether its delivery is in the price.
  defp tile_text do
    %{
      market_unknown: "bez trendu Cardmarket",
      no_offer: "brak oferty sklepu",
      delivery_included: "z dostawą",
      delivery_separate: "+ dostawa",
      basis_domestic: "bez dostawy"
    }
  end

  # The two buy-back desks with the terms each publishes. The rate is the
  # shop's own, and each desk pays a share of a card's value, never the shop
  # price the tiles above show.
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

  # The home page's picture: the first example card that has one.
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
    "Ile dostaniesz, zależy od miejsca: od opłaty, terminu wypłaty i tego, kto " <>
      "rozstrzyga spór. Vinted nie zabiera sprzedającemu nic, Cardmarket bierze 5% " <>
      "wartości karty, a skup płaci 50–70% wartości w Card Gallery i 60–80% " <>
      "najniższej oferty w Świecie Kart."
  end

  # The opening figure: three cards a seller typically holds, at the trend the
  # read prices them with, and the shop's offer under each. A read with fewer
  # than two of them keeps the honest sentence instead of a blank row.
  defp opening(%{cards: []}) do
    [
      {:p,
       "Dziś w wycenie brakuje kart z ceną, więc nie pokazujemy przykładów. Zajrzyj " <>
         "na stronę karty, którą chcesz sprzedać."}
    ]
  end

  defp opening(%{cards: cards}) when length(cards) == 2 do
    [{:cards, cards}, {:caption, pair_caption()}]
  end

  defp opening(%{cards: cards}) do
    [{:cards, cards}, {:caption, examples_caption()}]
  end

  defp pair_caption do
    "Co zwykle masz w pudełku: karta tania i droższa. Cena to trend Cardmarket " <>
      "bez dostawy. Pod spodem stoi najniższa oferta sklepu."
  end

  defp examples_caption do
    "Co zwykle masz w pudełku: karta tania, średnia i droga. Cena to trend " <>
      "Cardmarket bez dostawy. Pod spodem stoi najniższa oferta sklepu."
  end

  defp median_sentence(%{median: nil}),
    do: "Dziś katalog nie ma dość ofert ze sklepów w Polsce, żeby podać medianę ceny karty."

  # The value guide's own sentence and its own basis: the lowest in-stock shop
  # price of each card in the Polish shops we read, rounded up to whole złoty.
  defp median_sentence(%{median: median, median_count: count}) do
    "**Większość kart jest warta niewiele:** połowa z " <>
      Format.cards_of(count) <>
      " na stanie w polskich sklepach kosztuje najwyżej " <>
      Format.whole_price_ceiling(median) <> "."
  end

  # Plain-word advice, not a figure read from the catalogue: the bands are
  # round enough for a reader to place their own card in one.
  defp thresholds do
    "Bulk to commony, uncommony i energie, których nie sprzedasz pojedynczo. Kartę " <>
      "za kilka złotych sprzedasz w pakiecie albo w zestawie, a kartę za " <>
      "kilkadziesiąt–kilkaset złotych już jako pojedynczą, ze zdjęciem. Powyżej " <>
      "tysiąca kupujący chce pewności, że jest oryginalna."
  end

  defp value_link(nil),
    do: "Jak czytać cenę karty, opisuje przewodnik po wycenie kart."

  defp value_link(path) do
    "Jak czytać cenę karty, opisuje " <>
      ArticleText.link("przewodnik po wycenie kart", path) <> "."
  end

  defp vinted_section do
    [
      {:h2, "Vinted: od ogłoszenia do pieniędzy na koncie",
       %{src: "/images/brands/vinted.svg", name: "Vinted"}},
      {:p,
       "Kartę wystawiasz w kategorii Hobby i kolekcjonerstwo\u00A0→\u00A0Karty " <>
         "kolekcjonerskie. Zmieścisz tam pojedyncze karty, zestawy, boostery, talie " <>
         "i arkusze."},
      {:timeline, order_timeline()},
      {:p,
       "Portfel to miejsce w Vinted, w którym leżą twoje pieniądze do wypłaty, " <>
         "dopóki nie przelejesz ich na konto."}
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
              text: "na nadanie. Potem zamówienie anuluje się samo, a kupujący dostaje zwrot",
              state: :act
            },
            %{
              when: "2 dni na decyzję",
              text:
                "kupujący wybiera „Wszystko OK” albo „Mam problem”. Bez ruchu zamówienie " <>
                  "kończy się samo",
              state: :hold
            },
            %{
              when: "2 dni po zakończeniu",
              text: "płatność wchodzi do Portfela",
              state: :neutral
            },
            %{
              when: "Do 5 dni roboczych",
              text: "wypłacasz z Portfela na konto w polskim banku, tylko w złotych",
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
             value: "zwykle 5% + 2,90 zł",
             note:
               "Dodaje ją kupujący. Kwota zależy od przedmiotu i zamówienia, a " <>
                 "dokładną widzi w podsumowaniu."
           },
           %{
             label: "Etykieta",
             value: "kupuje kupujący",
             note:
               "Ty ją drukujesz i naklejasz. Rozmiar i przewoźnika wybierasz przy " <>
                 "wystawianiu, a potem ich nie zmienisz."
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
       "Vinted każe nie używać kopert bez wyściółki. Zrób zdjęcia karty i " <>
         "zapakowanej paczki, w środku i na zewnątrz. W sporze o transport te " <>
         "zdjęcia rozstrzygają najszybciej."}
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
           "kilka twoich ogłoszeń, kupionych razem"
         ],
         [
           "Zdjęcie i nazwa",
           "pierwsze zdjęcie pokazuje wszystkie przedmioty, a w nazwie stoi „pakiet” lub „zestaw”",
           "każde ogłoszenie ma własne zdjęcie i nazwę"
         ],
         [
           "Cena",
           "dotyczy całości pakietu",
           "za każde osobno, z rabatem za liczbę i jedną wysyłką"
         ]
       ]},
      {:p,
       "**Konto prywatne to nie sklep.** Kupowanie boxów po to, by z zyskiem " <>
         "sprzedać karty, Vinted uznaje za sprzedaż komercyjną. Konto prywatne na to " <>
         "nie pozwala."}
    ]
  end

  defp dispute_section do
    [
      {:h2, "Vinted: spór o stan karty"},
      {:p,
       "Kupujący zgłasza problem w ciągu 2 dni od powiadomienia Vinted o " <>
         "doręczeniu, gdy karta znacznie różni się od opisu. Wada, którą opisałeś " <>
         "albo pokazałeś na zdjęciu, nie jest „znaczną różnicą”. Różnica bez wpływu " <>
         "na wygląd i użytkowanie też nie wystarczy."},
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
              text:
                "twoje zdjęcia przodu i tyłu bez koszulki. Vinted nie mówi, jaki " <>
                  "dowód wystarczy."
            }
          ]
        }
      ]
    }
  end

  defp donts do
    [
      "Nie dogaduj się poza platformą ani nie przenoś rozmowy na SMS lub inną " <>
        "aplikację. Płatność bez „Kup teraz” nie ma żadnej ochrony.",
      "Nie sprzedawaj podróbek. To zakaz, a sprzedaż może skończyć się sprawą " <>
        "cywilną lub karną.",
      "Nie licz na weryfikację. Usługa dotyczy wybranych ogłoszeń z przedmiotami " <>
        "designerskimi, kosztuje 45 zł za przedmiot i wykupuje ją tylko kupujący."
    ]
  end

  defp tax_section do
    [
      {:h2, "Podatek: zgłoszenie do KAS to nie podatek"},
      {:p,
       "Sprzedaż karty z prywatnej kolekcji po pół roku od końca miesiąca, w którym " <>
         "ją nabyłeś, nie podlega PIT. Platforma może ją zgłosić do KAS, ale samo " <>
         "zgłoszenie nie jest podatkiem."},
      {:cases, tax_cases()},
      {:p,
       "**Koszt karty wyjętej z boostera jest nieznany.** Nie mamy źródła, które " <>
         "mówi, jak go policzyć, więc nie zgadujemy."},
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
              text:
                "co najmniej 30 sprzedaży albo ponad 2000 euro (około 8600 zł) " <>
                  "w roku kalendarzowym na jednej platformie."
            },
            %{
              label: "Co to jest",
              text: "platforma przekazuje dane o twojej sprzedaży do urzędu skarbowego."
            },
            %{
              label: "Czy to podatek",
              text: "nie. Wypełnienie raportu nie oznacza obowiązku zapłaty."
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
                "od dochodu: przychód minus koszty nabycia. Karta kupiona za 300 zł " <>
                  "i sprzedana za 250 zł to strata."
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
  # and what the seller risks while it travels. The row itself names the one
  # consequence that decides the choice on this page.
  defp places_compare do
    %{
      columns: ["Opłata", "Kiedy pieniądze", "Co ryzykujesz"],
      rows: [
        %{
          icon: :marketplace,
          name: "Vinted",
          logo: "/images/brands/vinted.svg",
          key: "cała cena zostaje u ciebie",
          line: "Kupujący płaci Opłatę i etykietę.",
          cells: ["0 zł", "Portfel po 2 dniach", "spór 2 dni, podróbka 48 h"]
        },
        %{
          icon: :abroad,
          name: "Cardmarket",
          logo: "/images/brands/cardmarket.png",
          key: "Cardmarket trzyma pieniądze do potwierdzenia odbioru",
          line: "Trustee Service płaci kupujący: 0,5–1% wartości kart w zamówieniu.",
          cells: ["5%, maks. 100 €", "po potwierdzeniu", "10% za stopień stanu"]
        },
        %{
          icon: :local,
          name: "OLX",
          logo: "/images/brands/olx.svg",
          key: "procent tylko, gdy sprzedasz",
          line: "„Zapłać, jeśli sprzedasz” w Kolekcjach, przy Przesyłce OLX.",
          cells: ["limit bezpłatny; 8% z przesyłką", "terminu nie znamy", "zwrot na twój koszt"]
        },
        %{
          icon: :auction,
          name: "Allegro Lokalnie",
          logo: "/images/brands/allegro-lokalnie.png",
          logo_name: "Allegro Lokalnie",
          key: "płacisz od sprzedaży, nie od ogłoszenia",
          line: "7,9% przy Kup teraz lub w licytacji, wystawienie bezpłatne.",
          cells: ["7,9%", "też nie znamy", "wniosek 14 dni–2 lata"]
        }
      ]
    }
  end

  # C, one section per platform in A's order. Cardmarket's dossier is the fee,
  # the buyer's Trustee fee and the payout rule; the rest of its money path is
  # the other guide.
  defp cardmarket_section(data) do
    [
      {:h2, "Cardmarket: sprzedaż z Trustee",
       %{src: "/images/brands/cardmarket.png", name: "Cardmarket"}},
      {:p,
       "Trustee Service to usługa Cardmarketu, którą płaci kupujący: 0,5–1% " <>
         "wartości kart w zamówieniu, zależnie od wybranej przesyłki."},
      {:steps, cardmarket_steps()},
      {:p,
       "Kupujący ma 14 dni na odstąpienie od otrzymania tylko wtedy, gdy sprzedaje " <>
         "firma, a kupujący albo sprzedawca jest z UE. Ciebie jako prywatnego " <>
         "sprzedawcę ten termin nie dotyczy."},
      {:p,
       "Kiedy Cardmarket wypuszcza pieniądze i co zrobić, gdy paczka zginie, " <>
         "opisuje " <>
         link_or_text("przewodnik po Cardmarkecie", data.paths.guarantee) <> "."}
    ]
  end

  defp cardmarket_steps do
    [
      %{
        title: "Prowizja",
        text: "Cardmarket bierze 5% wartości karty, najwyżej 100 € za kartę."
      },
      %{
        title: "Stan karty",
        text:
          "Podaj stan ze skali Cardmarket. Gdy kupujący go zakwestionuje, dostaje " <>
            "propozycję 10% wartości za każdy stopień różnicy."
      },
      %{
        title: "Przesyłka",
        text:
          "Powyżej 25 € śledzenie jest obowiązkowe. Przy śledzonej przesyłce Cardmarket " <>
            "trzyma pieniądze, dopóki kupujący nie potwierdzi odbioru."
      }
    ]
  end

  defp olx_section do
    [
      {:h2, "OLX: ogłoszenie i Pakiet Ochronny", %{src: "/images/brands/olx.svg", name: "OLX"}},
      {:p,
       "W ramach limitu ogłoszenie jest bezpłatne. „Zapłać, jeśli sprzedasz” to 8% " <>
         "ceny w Kolekcjach, ale płacisz je dopiero wtedy, gdy kupujący kupi " <>
         "przedmiot z Przesyłką OLX. Do jego zamówienia OLX dolicza jeszcze Pakiet " <>
         "Ochronny, płatną ochronę kupującego. Kupujący zgłasza problem w 48 h od " <>
         "odbioru w Pakiecie Ochronnym; masz 120 h na wyjaśnienia, a OLX rozstrzyga " <>
         "w 30 dni. Zwrot idzie na twój koszt."}
    ]
  end

  defp allegro_section do
    [
      {:h2, "Allegro Lokalnie: Kup teraz albo licytacja",
       %{src: "/images/brands/allegro-lokalnie.png", name: "Allegro Lokalnie"}},
      {:p,
       "Wystawiasz bezpłatnie. Płacisz 7,9%, gdy sprzedasz przez Kup teraz albo " <>
         "w licytacji, i tylko wtedy, gdy kupujący zapłaci z góry albo wypełni " <>
         "formularz dostawy przy pobraniu. Ochrona Kupujących obejmuje Kup teraz " <>
         "i licytację. Wniosek o ochronę kupujący składa od 14 dni do 2 lat od zakupu."}
    ]
  end

  defp buy_list_section(data) do
    [
      {:h2, "Skup: cała kolekcja naraz"},
      {:p,
       "Card Gallery płaci 50–70% wartości karty, a Świat Kart 60–80% najniższej " <>
         "oferty Cardmarket w języku karty. Card Gallery wypłaca przelewem albo " <>
         "kredytem sklepowym, Świat Kart przelewem albo voucherem. To dwa sklepy, " <>
         "nie cała lista."},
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
      {:compare_list, %{rows: choice_rows(paths)}},
      {:p,
       value_link(paths.card_value) <>
         " Kupujesz używane karty? Sprawdź, na co patrzeć: " <>
         link_or_text("używane karty Pokémon", paths.second_hand) <> "."}
    ]
  end

  defp choice_rows(paths) do
    [
      %{
        icon: :desk,
        name: "Commony i uncommony",
        key: "skup: 10 gr za kartę",
        line:
          "Setki commonów sprzedasz jako bulk: " <>
            link_or_text("przewodnik po bulku", paths.bulk) <> "."
      },
      %{
        icon: :marketplace,
        name: "Karta za kilka–kilkanaście złotych",
        key: "Vinted: w pakiecie albo w zestawie",
        line: "Kupujący dokłada do ceny zwykle 5% + 2,90 zł i etykietę."
      },
      %{
        icon: :marketplace,
        name: "Pojedyncza karta do kilkuset złotych",
        key: "Vinted: cała cena",
        line: "Powyżej kilkuset złotych rośnie ryzyko sporu o podróbkę."
      },
      %{
        icon: :forum,
        name: "Karta za ponad tysiąc złotych",
        key: "Cardmarket z Trustee",
        line:
          "Cardmarket wypuszcza pieniądze po potwierdzeniu odbioru — " <>
            link_or_text("jak działa ochrona", paths.guarantee) <> "."
      },
      %{
        icon: :firm,
        name: "Slab PSA, CGC albo BGS",
        key: "skup: 50–70% wartości",
        line:
          "Card Gallery przyjmuje slaby. Co daje gradowanie, opisuje " <>
            link_or_text("przewodnik po gradowaniu", paths.grading) <> "."
      },
      %{
        icon: :shop,
        name: "Produkty sealed",
        key: "skup: 50–70% wartości",
        line: "Booster boxy, ETB, blistry i 3-packi też przyjmuje Card Gallery."
      },
      %{
        icon: :shop,
        name: "Cała kolekcja",
        key: "wycena w skupie",
        line:
          "Zamiast stu ogłoszeń sprzedasz ją w skupie: 50–70% w Card Gallery, " <>
            "60–80% w Świecie Kart."
      }
    ]
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label

  # The disclosure's own line: how many pages the claims came from and when they
  # were read, so a reader knows what is behind it without opening it.
  defp sources_summary(checked_on) do
    "Źródła (" <>
      Integer.to_string(length(sources())) <> ") · sprawdzone " <> Format.date(checked_on)
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Zasady Vinted, OLX, Allegro Lokalnie, Cardmarketu i polskie przepisy podatkowe " <>
        "sprawdziliśmy " <> Format.date(checked_on) <> "."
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
      {"Allegro Lokalnie: bezpieczne zakupy",
       "https://allegro.pl/pomoc/dla-kupujacych/zasady-i-bezpieczenstwo-na-allegro-lokalnie/bezpieczne-zakupy-i-sprzedaz-na-allegro-lokalnie-6Ma2lmb0BTZ"},
      {"Cardmarket: opłaty", "https://www.cardmarket.com/en/Policies/Fees"},
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Cardmarket: zły stan karty", "https://help.cardmarket.com/en/incorrect-card-grade"},
      {"Cardmarket: prawo do zwrotu", "https://help.cardmarket.com/en/right-of-withdrawal"},
      {"Cardmarket: koszty i czas dostawy", "https://help.cardmarket.com/en/ShippingCosts"},
      {"Card Gallery: skup kart Pokémon", "https://cardgallery.pl/skup-kart-pokemon"},
      {"Świat Kart: skup kart TCG", "https://swiatkart.pl/pl/i/Skup-kart-TCG/15"}
    ]
  end
end
