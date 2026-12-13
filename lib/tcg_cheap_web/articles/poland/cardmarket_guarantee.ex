defmodule TcgCheapWeb.Articles.Poland.CardmarketGuarantee do
  @moduledoc """
  Poland's "Cardmarket: co chroni kupującego?": when the marketplace holds the
  seller's money, what happens when a tracked shipment does not arrive, and
  where the protection ends.

  The page answers with two timelines - a tracked parcel that does not arrive,
  and a parcel the buyer does not confirm - then with the two remedies side by
  side: a card whose grade is wrong and a return without a reason. It quotes no
  prices and shows no cards, so its date is the day the rules were read.

  The rules are Cardmarket's own, from the help pages linked in the sources and
  read on the day in the article's note; the Polish overlay on the 14-day
  withdrawal is UOKiK's, read the same day.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format}

  @facts_checked_on ~D[2026-12-12]

  # Cardmarket's help pages, which exist in English; the Polish address did not
  # answer when the rules were read, so the page sends the reader there.
  @help_url "https://help.cardmarket.com/en/"

  @impl true
  def topic, do: :cardmarket_guarantee

  @impl true
  def slug, do: "cardmarket-ochrona-kupujacego"

  @impl true
  def title(_data), do: "Cardmarket: co chroni kupującego?"

  @impl true
  def description(_data) do
    "Kiedy Cardmarket trzyma pieniądze sprzedawcy, co się dzieje, gdy paczka nie " <>
      "dotrze, i komu przysługuje prawo zwrotu w ciągu 14 dni."
  end

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(_region, _now) do
    %{facts_checked_on: @facts_checked_on}
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:chips, chips()},
      {:h2, "Gdy paczka nie dotrze"},
      {:timeline, lost_timeline()},
      {:h2, "Gdy nie potwierdzisz odbioru"},
      {:timeline, confirm_timeline()},
      {:h2, "Dwa powody zwrotu"},
      {:compare, remedies()},
      {:p, help_sentence()},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
  end

  defp lead do
    "Przy śledzonej przesyłce Cardmarket, z nielicznymi wyjątkami, trzyma pieniądze " <>
      "sprzedawcy, dopóki nie potwierdzisz odbioru; jeśli paczka zginie, dostajesz " <>
      "zwrot. Przesyłkę bez śledzenia system potwierdza sam."
  end

  # The two shipping rules a buyer can lean on; every other deadline is a step
  # of the timeline below and is not repeated here.
  defp chips do
    [
      %{
        label: "Śledzenie",
        value: "25 €",
        caption: "powyżej tej kwoty obowiązkowe",
        detail: nil
      },
      %{
        label: "Zgubione przesyłki",
        value: "2%",
        caption: "powyżej tego udziału śledzenie obowiązkowe",
        detail: nil
      }
    ]
  end

  # The lost tracked parcel's own calendar: Cardmarket keeps the buyer's money
  # through every step, so each step names the deadline it measures. The
  # deadlines that are not about a lost parcel are the next timeline's.
  defp lost_timeline do
    %{
      title: "Śledzona paczka, która nie dotarła",
      paths: [
        %{
          label: "Śledzona",
          steps: [
            %{when: "Start", text: "płacisz za śledzenie, sprzedawca potwierdza wysyłkę"},
            %{when: "14 dni po potwierdzeniu", text: "pojawia się „Did arrive? -> NO”"},
            %{
              when: "14 dni sprzedawcy",
              text: "na numer śledzenia i postępowanie pocztowe; inaczej zwrot całości"
            },
            %{when: "30 dni", text: "od wysyłki można wszcząć postępowanie pocztowe"},
            %{when: "Do 3 miesięcy", text: "trwa badanie, a Cardmarket czeka z rozstrzygnięciem"}
          ]
        }
      ]
    }
  end

  # The other situation: the parcel came and the buyer stayed silent. Both
  # parcels answer it with one deadline, so the two columns stand level.
  defp confirm_timeline do
    %{
      title: "Paczka bez potwierdzenia odbioru",
      paths: [
        %{
          label: "Śledzona",
          steps: [
            %{when: "7 dni", text: "na potwierdzenie odbioru, gdy pomoże Cardmarket"}
          ]
        },
        %{
          label: "Bez śledzenia",
          steps: [%{when: "40 dni", text: "system potwierdza odbiór sam"}]
        }
      ]
    }
  end

  # The two remedies, the aspects a buyer weighs before writing to the seller:
  # what can be asked for, by when, who pays the return, and when it applies.
  defp remedies do
    %{
      columns: ["Stan się nie zgadza", "Zwrot bez powodu"],
      rows: [
        [
          "Czego możesz żądać",
          "Zwrotu części ceny: Cardmarket proponuje 10% wartości produktu za każdy " <>
            "stopień różnicy w ocenie stanu. To **propozycja**, a nie należne " <>
            "uprawnienie, więc przy karcie „played” możesz jej nie przyjąć; gdy strony " <>
            "się nie zgodzą, sprawę przejmuje obsługa klienta.",
          "Zwrotu całej ceny, gdy odeślesz zakup."
        ],
        [
          "W jakim czasie",
          "Zasady nie podają terminu na zgłoszenie stanu: zgłoś różnicę, gdy ją zobaczysz.",
          "14 dni."
        ],
        [
          "Kto płaci za odesłanie",
          "Zasady stanu karty tego nie mówią; spór rozstrzyga obsługa klienta.",
          "Kupujący."
        ],
        [
          "Kiedy przysługuje",
          "Gdy stopień lub stan karty różni się od opisu w ofercie.",
          "Tylko gdy sprzedaje firma, kupuje osoba prywatna, a adres kupującego lub " <>
            "sprzedawcy jest w UE."
        ]
      ]
    }
  end

  defp help_sentence do
    "Pełne zasady opisują " <>
      ArticleText.link("strony pomocy Cardmarket po angielsku", @help_url) <> "."
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Zasady Cardmarketu i polskie prawa konsumenta sprawdzone " <>
        Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Cardmarket: koszty i czas dostawy", "https://help.cardmarket.com/en/ShippingCosts"},
      {"Cardmarket: paczka nie dotarła", "https://help.cardmarket.com/en/ArrivedOrders"},
      {"Cardmarket: kupujący nie potwierdził odbioru",
       "https://help.cardmarket.com/en/buyer-hasnt-confirmed-arrival"},
      {"Cardmarket: zły stan karty", "https://help.cardmarket.com/en/incorrect-card-grade"},
      {"Cardmarket: prawo do zwrotu", "https://help.cardmarket.com/en/right-of-withdrawal"},
      {"Cardmarket: zagubiona śledzona przesyłka",
       "https://help.cardmarket.com/en/postal-investigations"},
      {"UOKiK: kiedy jesteś konsumentem",
       "https://prawakonsumenta.uokik.gov.pl/pytania-i-odpowiedzi/zagadnienia-ogolne"}
    ]
  end
end
