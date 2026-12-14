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
      "dotrze, i komu przysługuje prawo odstąpienia w ciągu 14 dni."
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
      {:intro, %{lead: lead(), chips: chips(), opening: [{:flow, money_path()}]}},
      {:h2, "Gdy paczka nie dotrze"},
      {:timeline, lost_timeline()},
      {:h2, "Gdy nie potwierdzisz odbioru"},
      {:deadlines, confirm_deadlines()},
      {:h2, "Zwrot pieniędzy: zły stan albo 14 dni na odstąpienie"},
      {:cases, remedies()},
      {:p, help_sentence()},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
  end

  # The page's opening picture: who holds the money between the payment and
  # the confirmation - a hand with the banknote, the market's hold, a hand
  # taking it - under Cardmarket's own mark, which names the path.
  defp money_path do
    %{
      title: "Droga pieniędzy: kupujący, Cardmarket, sprzedawca",
      brand: %{src: "/images/brands/cardmarket.png", name: "Cardmarket"},
      steps: [
        %{
          label: "Płacisz",
          text: "Kartę i dostawę opłacasz Cardmarketowi, nie sprzedawcy.",
          state: :pay,
          drawing: :hand_pay
        },
        %{
          label: "Cardmarket trzyma",
          text: "Pieniądze czekają u Cardmarketu, dopóki nie potwierdzisz odbioru.",
          state: :hold,
          drawing: :safe
        },
        %{
          label: "Sprzedawca dostaje",
          text: "Po potwierdzeniu Cardmarket przekazuje pieniądze sprzedawcy.",
          state: :neutral,
          drawing: :hand_receive
        }
      ]
    }
  end

  defp lead do
    "Przy śledzonej przesyłce Cardmarket trzyma pieniądze sprzedawcy, dopóki nie " <>
      "potwierdzisz odbioru, poza nielicznymi wyjątkami. Gdy paczka zginie, " <>
      "a sprzedawca nie ma dowodu wysyłki, dostajesz zwrot całości. Przesyłkę bez " <>
      "śledzenia system po 40 dniach potwierdza sam."
  end

  # The two shipping rules a buyer can lean on; every other deadline is a step
  # of the timeline below and is not repeated here.
  defp chips do
    [
      %{
        label: "Przesyłka śledzona",
        value: "25 €",
        caption: "obowiązkowa, gdy zamówienie kosztuje więcej",
        detail: nil
      },
      %{
        label: "Zgubione przesyłki",
        value: "2%",
        caption: "gdy ginie ich więcej, śledzenie staje się obowiązkowe",
        detail: nil
      }
    ]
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
              when: "Zamówienie",
              text: "płacisz za śledzenie, a sprzedawca potwierdza wysyłkę",
              state: :hold
            },
            %{
              when: "14 dni po potwierdzeniu",
              text: "przy zamówieniu pojawia się „Did arrive?\u00A0→\u00A0NO”",
              state: :act
            },
            %{
              when: "14 dni dla sprzedawcy",
              text: "na numer śledzenia i postępowanie pocztowe",
              state: :hold
            },
            %{when: "Bez dowodu wysyłki", text: "dostajesz zwrot całości", state: :back},
            %{
              when: "30 dni od wysyłki",
              text: "dopiero wtedy można wszcząć postępowanie pocztowe",
              state: :act
            },
            %{
              when: "Do 3 miesięcy",
              text: "trwa postępowanie, a Cardmarket czeka z decyzją",
              state: :hold
            }
          ]
        }
      ]
    }
  end

  # The other situation: the parcel came and the buyer stayed silent. Each
  # parcel answers it with one deadline, so each is one tile, and the tracked
  # envelope with its barcode and the bare one carry the difference in the
  # picture as well as in the words.
  defp confirm_deadlines do
    %{
      title: "Paczka bez potwierdzenia odbioru",
      paths: [
        %{
          label: "Śledzona",
          drawing: :envelope_tracked,
          steps: [
            %{
              when: "7 dni",
              text: "tyle masz na potwierdzenie odbioru, gdy w sprawę włączy się Cardmarket",
              state: :act
            }
          ]
        },
        %{
          label: "Bez śledzenia",
          drawing: :envelope_plain,
          steps: [
            %{when: "40 dni", text: "po tym czasie system sam potwierdza odbiór", state: :neutral}
          ]
        }
      ]
    }
  end

  # The two remedies, the aspects a buyer weighs before writing to the seller:
  # what can be asked for, by when, who pays the return, and when it applies.
  # The condition case is not a right, so it stays in ink; the green belongs
  # to the 14-day right alone. The long answer about the 10 % offer is the
  # sentence under the cards, not a row a phone would scroll.
  defp remedies do
    %{
      explanation:
        "10% za stopień różnicy to **propozycja**, a nie twoje prawo. Przy karcie " <>
          "„played” możesz jej nie przyjąć. Jeśli się nie dogadacie, sprawę przejmuje " <>
          "obsługa klienta. Zasady nie mówią, ile masz czasu na zgłoszenie stanu karty.",
      cases: [
        %{
          title: "Stan się nie zgadza",
          tone: :neutral,
          lines: [
            %{
              label: "Czego możesz żądać",
              text:
                "Zwrotu części ceny. Propozycja to 10% wartości produktu za każdy " <>
                  "stopień różnicy w ocenie stanu."
            },
            %{label: "W jakim czasie", text: "Zgłoś różnicę, gdy ją zauważysz."},
            %{
              label: "Kto płaci za odesłanie",
              text: "Zasady o stanie karty tego nie mówią. W sporze decyduje obsługa klienta."
            },
            %{
              label: "Kiedy przysługuje",
              text: "Gdy stan karty jest inny niż w ofercie."
            }
          ]
        },
        %{
          title: "Zwrot bez podania przyczyny",
          tone: :right,
          lines: [
            %{label: "Czego możesz żądać", text: "Zwrotu całej ceny, gdy odeślesz zakup."},
            %{label: "W jakim czasie", text: "14 dni na odstąpienie od otrzymania."},
            %{label: "Kto płaci za odesłanie", text: "Ty."},
            %{
              label: "Kiedy przysługuje",
              text:
                "Tylko gdy sprzedaje firma, ty kupujesz jako osoba prywatna, a ty albo " <>
                  "sprzedawca macie adres w UE."
            }
          ]
        }
      ]
    }
  end

  defp help_sentence do
    "Pełne zasady przeczytasz " <>
      ArticleText.link("na stronach pomocy Cardmarket po angielsku", @help_url) <> "."
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "Zasady Cardmarketu i polskie prawa konsumenta sprawdziliśmy " <>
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
