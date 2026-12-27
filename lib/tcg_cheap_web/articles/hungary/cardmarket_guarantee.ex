defmodule TcgCheapWeb.Articles.Hungary.CardmarketGuarantee do
  @moduledoc """
  Hungary's "Mit garantál a Cardmarket?": when the marketplace holds the
  seller's money, what happens when a tracked parcel does not arrive, and the
  two remedies a buyer has.

  The page answers with two timelines, one for a tracked parcel and one for an
  untracked one, then compares the two remedies side by side: a card whose
  grade is wrong and a return without a reason. It quotes no prices and shows
  no cards, so its date is the day the rules were read.

  The rules are Cardmarket's own, from the help pages linked in "Források" and
  read on the day in the page's note. The help is English; the Hungarian
  address did not answer when the rules were read, so the page sends the reader
  to the English pages.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format}

  @facts_checked_on ~D[2026-12-11]

  # Cardmarket's help pages, which exist in English; the Hungarian address did
  # not answer when the rules were read, so the page sends the reader there.
  @help_url "https://help.cardmarket.com/en/"

  @impl true
  def topic, do: :cardmarket_guarantee

  @impl true
  def slug, do: "cardmarket-garancia"

  @impl true
  def title(_data), do: "Mit garantál a Cardmarket?"

  @impl true
  def description(_data) do
    "Mikor tartja vissza a Cardmarket az eladó pénzét, mi történik, ha a csomag " <>
      "nem érkezik meg, és mi a két visszatérítési eset."
  end

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(_region, _now) do
    %{facts_checked_on: @facts_checked_on}
  end

  # The home page's cover: no picture and no drawing on this page, so the two
  # figures it opens with stand in for one.
  @impl true
  def cover(_data) do
    %{
      figures: [
        %{value: "25 €", label: "e felett kötelező a követett szállítás"},
        %{value: "2%", label: "elveszett küldemény felett kötelező a követés"}
      ]
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:chips, chips()},
      {:h2, "Ha nem érkezik meg a csomag"},
      {:timeline, lost_timeline()},
      {:h2, "Ha nem igazolod az érkezést"},
      {:timeline, confirm_timeline()},
      {:h2, "Két visszatérítési eset"},
      {:compare, remedies()},
      {:p, help_sentence()},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Források"},
      {:sources, sources()}
    ]
  end

  defp lead do
    "Követett küldeménynél a Cardmarket magánál tartja az eladó pénzét, amíg nem " <>
      "igazolod az érkezést; ha a csomag nem kerül elő, visszakapod az árat."
  end

  # The two shipping rules a buyer can lean on; every other deadline is a step
  # of the timeline below and is not repeated here.
  defp chips do
    [
      %{
        label: "Követett szállítás",
        value: "25 €",
        caption: "e felett kötelező",
        detail: nil
      },
      %{
        label: "Elveszett küldemény",
        value: "2%",
        caption: "az eladó elveszett küldeményeinek aránya; felette kötelező a követés",
        detail: nil
      }
    ]
  end

  # The lost tracked parcel's own calendar: Cardmarket keeps the buyer's money
  # through every step, so each step names the deadline it measures. The
  # confirmation deadline is another situation, with a timeline of its own.
  defp lost_timeline do
    %{
      title: "Követett küldemény, amely nem érkezett meg",
      paths: [
        %{
          label: "Követett",
          steps: [
            %{when: "Indulás", text: "kifizeted a követést, az eladó igazolja a feladást"},
            %{when: "14 nappal a feladás után", text: "megjelenik a „Did arrive? → NO” gomb"},
            %{
              when: "14 nap",
              text:
                "ennyi ideje van az eladónak követési számot adni és postai vizsgálatot " <>
                  "indítani; különben teljes visszatérítés"
            },
            %{when: "30 nappal a feladás után", text: "postai vizsgálat kérhető"},
            %{
              when: "Akár 3 hónapig",
              text: "tart a vizsgálat, a Cardmarket addig vár a döntéssel"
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
      title: "A csomag megérkezett, de nem igazoltad",
      paths: [
        %{
          label: "Követett",
          steps: [
            %{when: "7 nap", text: "az érkezés igazolására, amikor a Cardmarket kéri"}
          ]
        },
        %{
          label: "Követés nélküli",
          steps: [%{when: "40 nap", text: "a rendszer magától igazoltnak veszi"}]
        }
      ]
    }
  end

  # The two remedies, the aspects a buyer weighs before writing to the seller:
  # what can be asked for, by when, who pays the return, and when it applies.
  defp remedies do
    %{
      columns: ["Az állapot nem egyezik", "Elállás indok nélkül"],
      rows: [
        [
          "Mit kérhetsz",
          "Fokozatonként 10% az ajánlat, nem szabály; vitánál az ügyfélszolgálat dönt.",
          "A vételár teljes visszatérítését, ha visszaküldöd a kártyát."
        ],
        [
          "Mennyi időn belül",
          "Nincs határidő: jelezd, amint látod.",
          "14 nap."
        ],
        [
          "Ki fizeti a visszaküldést",
          "A szabály nem rendelkezik róla; vitánál az ügyfélszolgálat dönt.",
          "A vevő."
        ],
        [
          "Mikor jár",
          "Ha a kártya fokozata vagy állapota eltér a hirdetéstől.",
          "Ha magánszemélyként EU-s cégtől rendelsz."
        ]
      ]
    }
  end

  defp help_sentence do
    "A teljes szabályokat a " <>
      ArticleText.link("Cardmarket angol nyelvű súgóoldalai", @help_url) <> " írják le."
  end

  defp facts_note(checked_on) do
    Format.sentence("A Cardmarket szabályainak ellenőrzése: " <> Format.date(checked_on))
  end

  defp sources do
    [
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Cardmarket: szállítási díjak és határidők",
       "https://help.cardmarket.com/en/ShippingCosts"},
      {"Cardmarket: a csomag nem érkezett meg", "https://help.cardmarket.com/en/ArrivedOrders"},
      {"Cardmarket: a vevő nem igazolta az érkezést",
       "https://help.cardmarket.com/en/buyer-hasnt-confirmed-arrival"},
      {"Cardmarket: elveszett követett küldemény",
       "https://help.cardmarket.com/en/postal-investigations"},
      {"Cardmarket: hibás kártyaállapot", "https://help.cardmarket.com/en/incorrect-card-grade"},
      {"Cardmarket: elállási jog", "https://help.cardmarket.com/en/right-of-withdrawal"}
    ]
  end
end
