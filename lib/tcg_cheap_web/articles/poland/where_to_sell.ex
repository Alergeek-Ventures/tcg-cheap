defmodule TcgCheapWeb.Articles.Poland.WhereToSell do
  @moduledoc """
  Poland's "Gdzie sprzedać karty Pokémon w Polsce?": the two Polish shops that
  publish a card buy-back, what each pays and what it refuses, Cardmarket's
  commission and payout, and the private marketplace that charges the seller
  nothing.

  The rates and conditions are the shops' own pages; Cardmarket's commission
  and payout are its seller help, and Vinted's free selling is its help page.
  OLX's rules are left out: its help pages would not render on the day of the
  read, so the page states no OLX fee and no OLX protection. Every fact was read on
  `@facts_checked_on` and is attributed to the page that states it. The card
  tiles are today's read of the guide's dearest-card ranking, each at the price
  basis its row names, which is not what a buy-back pays.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format}

  # The shops' rates, Cardmarket's terms and the marketplaces' rules are
  # policies, not prices that move with today's market.
  @facts_checked_on ~D[2026-12-12]

  # Four tiles make a full row on a wide screen.
  @tiles 4
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @description "Gdzie sprzedać karty Pokémon: skup w polskich sklepach, Cardmarket i Vinted – " <>
                 "ile płacą, kiedy wypłacają i czego nie przyjmą."

  @impl true
  def topic, do: :where_to_sell

  @impl true
  def slug, do: "gdzie-sprzedac-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie sprzedać karty Pokémon w Polsce?"

  @impl true
  def description(_data), do: @description

  # The prices change with the ranking, so the page is dated to that read; the
  # rules keep their own date in the note.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region, limit: @tiles)

    %{
      today: rows.today,
      cards: card_tiles(rows.cards),
      card_value_path: Article.path(region, :card_value),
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
  # tiles below show.
  defp shops do
    [
      %{
        key: "cardgallery",
        name: "Card Gallery",
        url: "https://cardgallery.pl/skup-kart-pokemon",
        note:
          "bulk " <>
            Format.price(Decimal.new("0.10")) <>
            " za kartę · wartościowe 50–70% · przelew lub kredyt sklepowy",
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
      {:lead, lead()},
      {:chips, chips()},
      {:h2, "Skup w polskim sklepie"},
      {:p,
       "Dwa polskie sklepy publikują, co skupują i ile płacą; to nie jest pełna lista skupów."},
      {:shops, data.shops, %{more: @shops_more}},
      {:p, "Zasady obu skupów:"},
      {:compare, buyback_compare()}
    ] ++
      cardmarket_section() ++
      marketplaces_section() ++
      cards_section(data) ++
      [
        {:note, facts_note()},
        {:h2, "Źródła"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Kolekcję najszybciej sprzedasz w skupie polskiego sklepu: Card Gallery płaci " <>
      "50–70% wartości karty, a Świat Kart najczęściej 60–80% najniższych ofert " <>
      "Cardmarket w danym języku. " <>
      "Na Cardmarket od sprzedaży odchodzi 5% prowizji, a pieniądze dostajesz po " <>
      "wysłaniu przesyłki albo po potwierdzeniu odbioru. Vinted nie bierze opłaty " <>
      "za sprzedaż."
  end

  defp chips do
    [
      %{
        label: "Card Gallery",
        value: "50–70%",
        caption: "wartości karty",
        detail: "bulk: " <> Format.price(Decimal.new("0.10")) <> " za kartę"
      },
      %{
        label: "Świat Kart",
        value: "60–80%",
        caption: "najniższych ofert Cardmarket",
        detail: nil
      },
      %{
        label: "Cardmarket",
        value: "5%",
        caption: "prowizji od sprzedaży",
        detail: "wypłata po wysyłce lub odbiorze"
      },
      %{
        label: "Vinted",
        value: "0 zł",
        caption: "opłaty za sprzedaż",
        detail: "2 dni do Portfela, przelew do 5 dni roboczych"
      }
    ]
  end

  defp cardmarket_section do
    [
      {:h2, "Cardmarket"},
      {:p,
       "Cardmarket pobiera 5% prowizji od sprzedaży. Przy przesyłce bez śledzenia " <>
         "pieniądze dostajesz po potwierdzeniu nadania, a przy śledzonej – po " <>
         "potwierdzeniu odbioru przez kupującego."},
      {:p,
       "Przy usłudze Trustee Cardmarket trzyma pieniądze sprzedawcy do potwierdzenia " <>
         "odbioru."},
      {:timeline, trustee_timeline()}
    ]
  end

  # What each buy-back desk takes, pays and hands back, in the article's own
  # figures. The two shops differ on the first two rows and agree on the last.
  defp buyback_compare do
    %{
      columns: ["Card Gallery", "Świat Kart"],
      rows: [
        [
          "Przyjmuje",
          "Karty Near Mint; wyjątkiem starsze i vintage z lat 1998–2010. Angielskie lub " <>
            "japońskie.",
          "Ery Scarlet & Violet od „ex” w górę i Sword & Shield od „V” w górę; sety w " <>
            "bulku podaje mailowo."
        ],
        [
          "Płaci",
          "50–70% wartości karty; bulk 0,10 zł za kartę",
          "najczęściej 60–80% najniższych ofert Cardmarket w danym języku"
        ],
        [
          "Wypłata",
          "przelew, kredyt albo voucher do sklepu",
          "tak samo: przelew, kredyt albo voucher"
        ]
      ]
    }
  end

  # The Trustee deadlines, in the order the paragraph gave them.
  defp trustee_timeline do
    %{
      title: "Trustee: droga do potwierdzenia odbioru",
      paths: [
        %{
          label: "Trustee",
          steps: [
            %{
              when: "2 dni robocze",
              text: "Kupujący nie potwierdził odbioru; sprzedawca kontaktuje się z nim."
            },
            %{
              when: "3 dni robocze",
              text:
                "Po kolejnych 3 dniach roboczych sprzedawca zgłasza sprawę do pomocy Cardmarket."
            },
            %{
              when: "7 dni",
              text:
                "Cardmarket wyznacza kupującemu 7 dni i po tym terminie potwierdza " <>
                  "odbiór, jeśli nie wpłynie zgłoszenie problemu."
            }
          ]
        }
      ]
    }
  end

  defp marketplaces_section do
    [
      {:h2, "Vinted"},
      {:p,
       "Vinted nie pobiera opłat za zamieszczanie ani sprzedaż przedmiotów. Po " <>
         "zakończeniu zamówienia pieniądze trafiają do Portfela Vinted w ciągu 2 dni, " <>
         "a przelew na konto – w ciągu 5 dni roboczych."}
    ]
  end

  defp cards_section(%{cards: []}) do
    [
      {:h2, "Które karty warto sprzedać"},
      {:p,
       "Dziś w naszych danych nie ma cen żadnej karty z rankingu, więc nie pokazujemy " <>
         "przykładów. Ceny odświeżamy codziennie."}
    ]
  end

  defp cards_section(data) do
    [
      {:h2, "Które karty warto sprzedać"},
      {:p, cards_sentence(length(data.cards))},
      {:cards, data.cards},
      {:p,
       "Przed wysyłką sprawdź stan karty i porównaj ofertę skupu z ceną na stronie " <>
         "karty. " <> value_link(data)}
    ]
  end

  defp cards_sentence(1) do
    "Najdroższa karta z dzisiejszej listy. Cena to trend Cardmarket bez dostawy; " <>
      "gdy sklep ma kartę, pod trendem jest jego oferta. Skup liczy procent wartości " <>
      "karty, nie tę kwotę."
  end

  defp cards_sentence(_count) do
    "Najdroższe karty z dzisiejszej listy. Ceny to trendy Cardmarket bez dostawy; " <>
      "gdy sklep ma kartę, pod trendem jest jego oferta. Skup liczy procent wartości " <>
      "karty, nie tę kwotę."
  end

  defp value_link(%{card_value_path: nil}), do: ""

  defp value_link(%{card_value_path: path}) do
    "Jak czytać cenę, pokazuje " <> ArticleText.link("wycena kart", path) <> "."
  end

  defp facts_note do
    Format.sentence(
      "Zasady skupu, prowizje i wypłaty sprawdzone " <> Format.date(@facts_checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Card Gallery: skup kart Pokémon", "https://cardgallery.pl/skup-kart-pokemon"},
      {"Świat Kart: skup kart TCG", "https://swiatkart.pl/pl/i/Skup-kart-TCG/15"},
      {"Cardmarket: kiedy dostanę pieniądze za zamówienie",
       "https://help.cardmarket.com/en/SellingShipmentsFAQ"},
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Vinted: czy sprzedawanie jest bezpłatne",
       "https://www.vinted.pl/help/373-czy-sprzedawanie-na-vinted-jest-bezplatne"},
      {"Vinted: sprzedawanie od podstaw", "https://www.vinted.pl/help/26-sprzedawanie-od-podstaw"}
    ]
  end
end
