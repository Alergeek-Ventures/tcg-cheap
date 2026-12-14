defmodule TcgCheapWeb.Articles.Poland.CardmarketGuarantee do
  @moduledoc """
  Poland's "Cardmarket: co chroni kupującego?": when the marketplace holds the
  seller's money, what happens when a tracked shipment does not arrive, and
  where the protection ends.

  The page opens on the money's path - buyer, Cardmarket, seller - drawn as
  three coloured panels, then answers with two timelines and the two remedies
  side by side. The colours are the page's own key: navy while the money waits
  somewhere, orange for a deadline the buyer has to meet, green when the money
  comes back or moves on; every block names its colours in words, and the
  drawing and the panels carry no colour alone. It quotes no prices and shows
  no cards, so its date is the day the rules were read.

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
      {:flow, money_path()},
      {:lead, lead()},
      {:chips, chips()},
      {:diagram, parcel_pair()},
      {:h2, "Gdy paczka nie dotrze"},
      {:timeline, lost_timeline()},
      {:h2, "Gdy nie potwierdzisz odbioru"},
      {:timeline, confirm_timeline()},
      {:h2, "Dwa powody zwrotu"},
      {:cases, remedies()},
      {:p, help_sentence()},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
  end

  # The page's opening picture: who holds the money between the payment and
  # the confirmation. The closing line is the lead's own promise, drawn as the
  # fourth state rather than a fourth panel.
  defp money_path do
    %{
      title: "Droga pieniędzy: kupujący, Cardmarket, sprzedawca",
      steps: [
        %{
          label: "Płacisz",
          text: "Cena karty i dostawa trafiają do Cardmarketu, nie do sprzedawcy.",
          state: :pay
        },
        %{
          label: "Cardmarket trzyma",
          text: "Pieniądze czekają u Cardmarketu, dopóki nie potwierdzisz odbioru.",
          state: :hold
        },
        %{
          label: "Sprzedawca dostaje",
          text: "Po potwierdzeniu Cardmarket przekazuje pieniądze sprzedawcy.",
          state: :receive
        }
      ],
      note: "Gdy paczka nie dotrze, pieniądze wracają do ciebie, a sprzedawca ich nie dostaje."
    }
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

  # The two parcels the page's thresholds are about, drawn side by side: the
  # tracked one carries its barcode label, the untracked one an empty outline.
  # The legend states the difference in words, so nothing is left to the label
  # on the envelope alone.
  defp parcel_pair do
    %{
      kind: :parcel_pair,
      title: "Dwie paczki: śledzona i bez śledzenia",
      description:
        "Dwie koperty obok siebie: lewa z naklejką i kodem kreskowym, prawa z pustym " <>
          "konturem naklejki.",
      labels: ["śledzona", "bez śledzenia"],
      callouts: [
        "Śledzona: numer na naklejce pozwala sprawdzić, gdzie jest paczka.",
        "Bez śledzenia: bez numeru, więc po 40 dniach system potwierdza odbiór sam."
      ]
    }
  end

  # The lost tracked parcel's own calendar: Cardmarket keeps the buyer's money
  # through every step, so each step names the deadline it measures, and the
  # one step that returns the money is green.
  defp lost_timeline do
    %{
      title: "Śledzona paczka, która nie dotarła",
      legend: [
        %{state: :hold, label: "pieniądze czekają u Cardmarketu"},
        %{state: :act, label: "twój termin"},
        %{state: :back, label: "pieniądze wracają do ciebie"}
      ],
      paths: [
        %{
          label: "Śledzona",
          steps: [
            %{
              when: "Start",
              text: "płacisz za śledzenie, sprzedawca potwierdza wysyłkę",
              state: :hold
            },
            %{
              when: "14 dni po potwierdzeniu",
              text: "pojawia się „Did arrive? -> NO”",
              state: :act
            },
            %{
              when: "14 dni sprzedawcy",
              text: "na numer śledzenia i postępowanie pocztowe",
              state: :hold
            },
            %{when: "Brak dowodu wysyłki", text: "zwrot całości do ciebie", state: :back},
            %{
              when: "30 dni",
              text: "od wysyłki można wszcząć postępowanie pocztowe",
              state: :act
            },
            %{
              when: "Do 3 miesięcy",
              text: "trwa badanie, a Cardmarket czeka z rozstrzygnięciem",
              state: :hold
            }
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
      legend: [
        %{state: :act, label: "twój termin"},
        %{state: :receive, label: "pieniądze przechodzą do sprzedawcy"}
      ],
      paths: [
        %{
          label: "Śledzona",
          steps: [
            %{when: "7 dni", text: "na potwierdzenie odbioru, gdy pomoże Cardmarket", state: :act}
          ]
        },
        %{
          label: "Bez śledzenia",
          steps: [%{when: "40 dni", text: "system potwierdza odbiór sam", state: :receive}]
        }
      ]
    }
  end

  # The two remedies, the aspects a buyer weighs before writing to the seller:
  # what can be asked for, by when, who pays the return, and when it applies.
  # Each case keeps its colour: orange where the card's condition is the
  # question, green where the 14-day right is.
  defp remedies do
    %{
      cases: [
        %{
          title: "Stan się nie zgadza",
          tone: :warn,
          lines: [
            %{
              label: "Czego możesz żądać",
              text:
                "Zwrotu części ceny: Cardmarket proponuje 10% wartości produktu za każdy " <>
                  "stopień różnicy w ocenie stanu. To **propozycja**, a nie należne " <>
                  "uprawnienie, więc przy karcie „played” możesz jej nie przyjąć; gdy " <>
                  "strony się nie zgodzą, sprawę przejmuje obsługa klienta."
            },
            %{
              label: "W jakim czasie",
              text:
                "Zasady nie podają terminu na zgłoszenie stanu: zgłoś różnicę, gdy ją zobaczysz."
            },
            %{
              label: "Kto płaci za odesłanie",
              text: "Zasady stanu karty tego nie mówią; spór rozstrzyga obsługa klienta."
            },
            %{
              label: "Kiedy przysługuje",
              text: "Gdy stopień lub stan karty różni się od opisu w ofercie."
            }
          ]
        },
        %{
          title: "Zwrot bez powodu",
          tone: :right,
          lines: [
            %{label: "Czego możesz żądać", text: "Zwrotu całej ceny, gdy odeślesz zakup."},
            %{label: "W jakim czasie", text: "14 dni."},
            %{label: "Kto płaci za odesłanie", text: "Kupujący."},
            %{
              label: "Kiedy przysługuje",
              text:
                "Tylko gdy sprzedaje firma, kupuje osoba prywatna, a adres kupującego lub " <>
                  "sprzedawcy jest w UE."
            }
          ]
        }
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
