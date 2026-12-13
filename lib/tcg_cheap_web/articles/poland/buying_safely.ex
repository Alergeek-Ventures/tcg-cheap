defmodule TcgCheapWeb.Articles.Poland.BuyingSafely do
  @moduledoc """
  Poland's "Bezpieczne kupowanie kart Pokémon": three checks before a payment,
  the protection Allegro and OLX publish, the withdrawal right a buyer has from
  a shop rather than from a private person, and where the guide's own limits
  are. Counterfeits and parcels from outside the EU are one sentence each,
  with a link to the article that covers them.

  The page reads no market data: a shop's stock and its delivery floors answer
  the buying guide's question, not this one. The platform rules, Cardmarket's
  spotting guide and UOKiK's consumer pages were read on 12 December 2026 and
  carry that day in the note.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  @description "Co sprawdzić przed zapłatą, jak chronią Allegro i OLX i kiedy masz " <>
                 "14 dni na zwrot karty kupionej w sklepie."

  @impl true
  def topic, do: :buying_safely

  @impl true
  def slug, do: "bezpieczne-kupowanie-kart-pokemon"

  @impl true
  def title(_data), do: "Bezpieczne kupowanie kart Pokémon"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      abroad_path: Paths.page_path(region, {:article, :buying_abroad}),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:chips, chips()},
      {:h2, "Trzy sprawdzenia przed zapłatą"},
      {:steps, steps()},
      {:h2, "Allegro i OLX"},
      {:compare, platforms()},
      {:p, "Rekompensatę Allegro przyznaje po analizie sprawy i nie zawsze w pełnej kwocie."},
      {:h2, "Sklep i osoba prywatna"},
      {:compare, sellers()},
      {:p, guide_text()},
      {:p, fakes_warning(data.fakes_path)},
      {:p, parcel_warning(data.abroad_path)},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
  end

  defp lead do
    "Przed zapłatą sprawdź sprzedawcę, płać tylko przez platformę i zachowaj dowody " <>
      "zakupu. Platformy, zwroty i to, czego ten przewodnik nie ocenia, są niżej."
  end

  # The two figures the page's own sections state: Allegro's cover and the
  # shop's withdrawal period. Neither is new; the chips put them first.
  defp chips do
    [
      %{
        label: "Ochrona Allegro",
        value: "do 20 000 zł",
        caption: "zwrotu, gdy sprzedający nie rozwiąże problemu",
        detail: nil
      },
      %{
        label: "Zwrot w sklepie",
        value: "14 dni",
        caption: "na odstąpienie, gdy kupujesz przez internet",
        detail: nil
      }
    ]
  end

  # The three checks a buyer makes before paying: the seller, the payment and
  # the evidence that carries a complaint or a return.
  defp steps do
    [
      %{
        title: "Sprawdź sprzedawcę",
        text: "Zobacz, kto sprzedaje, co publikuje w opisie i jakie ma oceny."
      },
      %{
        title: "Płać przez platformę",
        text: "Płać w serwisie: ochrona nie obejmuje zakupów zrobionych poza platformą."
      },
      %{
        title: "Zbierz dowody",
        text:
          "Zapisz zdjęcia z oferty, sfotografuj paczkę i sprawdź, jaki termin zwrotu obowiązuje."
      }
    ]
  end

  # The two marketplaces' own rules: what each offers, the conditions it sets
  # and the action that keeps the reader inside them.
  defp platforms do
    %{
      columns: ["Allegro", "OLX"],
      rows: [
        [
          "Ochrona",
          "zwrot do 20 000 zł, gdy sprzedający nie rozwiąże problemu",
          "ostrzeżenia przed ofertami zbyt pięknymi, by były prawdziwe"
        ],
        [
          "Wyłączenia",
          "nie obejmuje zakupów poza Allegro ani gotówki przy odbiorze osobistym",
          "rozmowa tylko przez czat, bez linków do płatności"
        ],
        [
          "Co robić",
          "kupuj i płać w Allegro",
          "zamów przesyłkę przez OLX albo odbierz osobiście"
        ]
      ]
    }
  end

  # The 14-day withdrawal right belongs to a shop's customer, not to someone
  # buying from a private person: the row on a used card says what that
  # changes before the payment.
  defp sellers do
    %{
      columns: ["Sklep (przedsiębiorca)", "Osoba prywatna"],
      rows: [
        [
          "Zwrot bez powodu",
          "14 dni na odstąpienie od umowy zawartej przez internet, liczone od " <>
            "otrzymania towaru",
          "brak; to nie jest zakup konsumencki (UOKiK)"
        ],
        [
          "Kto płaci za odesłanie",
          "ty, chyba że sprzedawca zgodził się ponieść koszt albo nie poinformował cię o nim",
          "nie dotyczy"
        ],
        [
          "Co to znaczy dla używanej karty",
          "możesz odesłać kartę bez podania przyczyny",
          "liczy się tylko opis i zdjęcia z oferty, więc sprawdź je przed zakupem"
        ]
      ]
    }
  end

  defp guide_text do
    "Przewodnik porównuje cenę z dostawą, progi darmowej dostawy i datę sprawdzenia " <>
      "oferty; nie ocenia stanu karty, sprzedawcy, autentyczności ani ofert z serwisów " <>
      "aukcyjnych."
  end

  defp fakes_warning(nil) do
    "Brak akcentu w „Pokémon” to niemal pewna podróbka. Jak ją rozpoznać, opisuje " <>
      "osobny artykuł."
  end

  defp fakes_warning(path) do
    "Brak akcentu w „Pokémon” to niemal pewna podróbka. Jak ją rozpoznać, opisuje " <>
      ArticleText.link("artykuł o podróbkach", path) <> "."
  end

  defp parcel_warning(nil) do
    "Paczka spoza Unii Europejskiej przechodzi odprawę celną; cło i VAT opisuje " <>
      "osobny artykuł."
  end

  defp parcel_warning(path) do
    "Paczka spoza Unii Europejskiej przechodzi odprawę celną; cło i VAT opisuje " <>
      ArticleText.link("artykuł o zakupach z zagranicy", path) <> "."
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Zasady Allegro i OLX, rady Cardmarketu i prawa konsumenta według UOKiK " <>
        "sprawdzone " <> Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Allegro: jak działa Ochrona Kupujących",
       "https://allegro.pl/pomoc/dla-kupujacych/allegro-ochrona-kupujacych/jak-dziala-allegro-ochrona-kupujacych-qzdAg2Klbsl"},
      {"OLX: porady bezpieczeństwa", "https://www.olx.pl/bezpieczenstwo"},
      {"Cardmarket: jak rozpoznać podróbkę", "https://help.cardmarket.com/en/Counterfeits"},
      {"UOKiK: kiedy jesteś konsumentem",
       "https://prawakonsumenta.uokik.gov.pl/pytania-i-odpowiedzi/zagadnienia-ogolne"},
      {"UOKiK: terminy odstąpienia od umowy",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/terminy-odstapienie/"},
      {"UOKiK: koszty odstąpienia od umowy",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/koszty/"}
    ]
  end
end
