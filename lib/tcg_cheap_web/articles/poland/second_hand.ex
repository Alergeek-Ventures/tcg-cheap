defmodule TcgCheapWeb.Articles.Poland.SecondHand do
  @moduledoc """
  Poland's "Używane karty Pokémon: jak kupić bez rozczarowania": look the card
  up on its card page - the trend, the shop prices with delivery and the
  verdict - before paying a private seller. The page reads no asking prices
  from marketplaces, so what a private seller wants is never a price here.

  The example cards and their prices come on every render from
  `TcgCheapWeb.Article.Rows.card_value/1`; the shops that price single cards
  come from the shop directory. The rules about private sellers, the 14 days
  and the cost of a return come from UOKiK and the Civil Code, read on one
  day, which the note names.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.Article.Layouts
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format}

  @facts_checked_on ~D[2026-12-12]
  @delivery_text %{delivery_from: "od %{price}", delivery_unknown: "ceny dostawy nie znamy"}
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @description "Używana karta nie ma jednej ceny. Sprawdź ją na stronie karty: trend, ceny " <>
                 "w sklepach i stan. U osoby prywatnej nie masz praw konsumenta."

  @impl true
  def topic, do: :second_hand

  @impl true
  def slug, do: "uzywane-karty-pokemon"

  @impl true
  def title(_data), do: "Używane karty Pokémon: jak kupić bez rozczarowania"

  @impl true
  def description(nil), do: @description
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
      singles_shops: singles_shops(region),
      facts_checked_on: @facts_checked_on
    }
  end

  # The home shops that price single cards: the shop's price is what a private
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
      {:diagram, wear_diagram()},
      {:chips, chips(data.spread, data.basis)},
      examples_section(data),
      shops_section(data),
      {:h2, "Jak czytać stronę karty"},
      {:p, open_card_text(data)},
      {:steps, card_page_steps()},
      {:h2, "U osoby prywatnej czy w sklepie"},
      {:p, private_text()},
      {:compare, sellers_compare()},
      {:p, warranty_text()},
      {:p, deal_text()},
      {:note, facts_note(data)},
      {:h2, "Źródła"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp shops_section(%{singles_shops: []}), do: []

  defp shops_section(data) do
    [
      {:h2, "Pojedyncze karty w sklepach"},
      {:p,
       "Sklepy z największą liczbą pojedynczych kart; cena na stronie karty jest bez dostawy."},
      {:shops, data.singles_shops, %{more: @shops_more}}
    ]
  end

  defp lead do
    "Używana karta nie ma jednej ceny. Zanim zapłacisz, sprawdź na stronie karty " <>
      "trend, ceny w sklepach, dostawę i stan."
  end

  # What "stan" looks like on a card, where the lead sends the reader to check
  # it: the three marks a photo can hide.
  defp wear_diagram do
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

  # The figures the card-value page leads with, under this page's question.
  defp chips(nil, _basis), do: []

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

  defp examples_section(%{cards: []}), do: []

  defp examples_section(data) do
    [
      {:h2, "Przykładowe karty z ceną w sklepie"},
      {:p,
       "Cena to trend Cardmarket bez dostawy; pod nią najtańsza oferta sklepu i jej " <>
         "podstawa. Link otwiera stronę karty z trendem, ofertami i oceną."},
      {:cards, card_tiles(data.cards)}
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

  defp open_card_text(data) do
    "Otwórz kartę na " <>
      link_or_text("liście kart", data.cards_path) <>
      " albo zeskanuj ją " <>
      link_or_text("skanerem", data.scanner_path) <> "."
  end

  # The card page's own order: the reference, the shop's price and delivery,
  # then the page's verdict. Every line is a fact the paragraph above it held.
  defp card_page_steps do
    [
      %{
        title: "Trend Cardmarket",
        text:
          "Na górze strony karty jest trend Cardmarket bez dostawy, dla wszystkich " <>
            "języków i stanów; trend na liście kart też jest bez dostawy."
      },
      %{
        title: "Cena i dostawa w sklepie",
        text:
          "Niżej jest cena i dostawa w każdym sklepie. Gdy kartę sprzedaje polski " <>
            "sklep, strona dolicza dostawę do ceny Cardmarket; gdy sprzedają ją tylko " <>
            "sklepy z zagranicy, ocenia względem trendu bez dostawy."
      },
      %{
        title: "Ocena oferty",
        text:
          "Dobra cena to co najmniej 5% poniżej ceny odniesienia i co najmniej 5% " <>
            "poniżej trendu Cardmarket bez dostawy; więcej niż 10% powyżej ceny " <>
            "odniesienia to drogo."
      }
    ]
  end

  defp private_text do
    "Kupując od osoby prywatnej, nie jesteś konsumentem: UOKiK mówi to wprost. " <>
      "Nie przysługuje ci więc 14 dni na odstąpienie ani uprawnienia konsumenckie; " <>
      "sprawę wady reguluje Kodeks cywilny."
  end

  # The private buyer's problems and the shop's, side by side: the return right
  # and who pays for it, with the article's own facts. The guarantee stays out
  # of the table: the article states it for a private seller, not for a shop.
  defp sellers_compare do
    %{
      columns: ["Osoba prywatna", "Sklep (przedsiębiorca)"],
      rows: [
        [
          "Zwrot bez powodu",
          "brak; to nie jest zakup konsumencki (UOKiK)",
          "14 dni na odstąpienie od umowy zawartej przez internet, liczone od " <>
            "otrzymania rzeczy"
        ],
        [
          "Koszty odesłania",
          "nie dotyczy",
          "ponosisz je ty, chyba że sklep zgodził się je pokryć albo nie poinformował " <>
            "cię o nich przed zakupem"
        ]
      ]
    }
  end

  # The private seller's liability: the article's Civil Code fact, restored as
  # its own sentence after the comparison.
  defp warranty_text do
    "Rękojmia obowiązuje też przy zakupie od osoby prywatnej: sprzedawca odpowiada za " <>
      "wadę fizyczną stwierdzoną przed upływem dwóch lat od wydania rzeczy " <>
      "(art. 568 § 1 Kodeksu cywilnego)."
  end

  defp deal_text do
    "W praktyce liczy się to, co ustalicie przed wysyłką: stan karty, zdjęcia i to, " <>
      "czy karta jest oryginalna."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "Zasady dla osób prywatnych, terminy i koszty zwrotu sprawdziliśmy " <>
      Format.date(date) <> " w UOKiK i w Kodeksie cywilnym."
  end

  defp sources do
    {:sources,
     [
       {"UOKiK: czy jestem konsumentem, gdy kupuję od osoby prywatnej",
        "https://prawakonsumenta.uokik.gov.pl/pytania-i-odpowiedzi/zagadnienia-ogolne"},
       {"UOKiK: odstąpienie od umowy – terminy",
        "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/terminy-odstapienie/"},
       {"UOKiK: odstąpienie od umowy – koszty",
        "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/koszty/"},
       {"Kodeks cywilny, art. 568 – odpowiedzialność z tytułu rękojmi",
        "https://www.gov.pl/web/sprawiedliwosc/ustawa-z-dnia-23-kwietnia-1964-r---kodeks-cywilny-tj-dzu-z-2019-r-poz-1145"}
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

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
