defmodule TcgCheapWeb.Articles.Poland.Grading do
  @moduledoc """
  Poland's "Grading kart Pokémon: czy warto?": what a slab is, how CGC grades a
  card, what its service levels cost and what to check before a card is sent
  away, with today's count of graded offers in the guide's shops.

  The slab diagram, the grade scale, the grading steps and the fees are CGC's
  own pages, read on @facts_checked_on and linked in "Źródła"; the fees are US
  direct-submission prices in dollars, not the guide's prices, and shipping
  both ways stays outside them. PSA's pages refused the read that day, so the
  page prints no PSA fee and no PSA turnaround.

  The page does not price a slab: the guide's list prices raw cards only, so
  the lead states when grading pays and the page shows the fee side (CGC's
  prices) and the raw side (the guide's), not a comparison it cannot draw.
  The one figure it reads, the count of graded offers, is today's, from
  `TcgCheapWeb.Article.Rows.expensive_cards/2` for the region's market.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  # CGC Cards' service levels, as its "Services & Fees" page listed them on
  # @facts_checked_on: fee per card, the highest declared value per card, the
  # shortest tier's minimum and the estimated turnaround in working days.
  @bulk_fee 17
  @bulk_value 500
  @bulk_min_cards 25
  @bulk_days 150
  @economy_fee 20
  @economy_value 1_000
  @economy_days 90
  @standard_fee 55
  @standard_value 3_000
  @standard_days 10

  @description "Co to jest slab, jak wygląda grading w CGC, ile kosztują jego " <>
                 "progi i co sprawdzić, zanim wyślesz kartę."

  @impl true
  def topic, do: :grading

  @impl true
  def slug, do: "grading-kart-pokemon"

  @impl true
  def title(_data), do: "Grading kart Pokémon: czy warto?"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region, limit: 1)

    %{
      today: rows.today,
      graded: rows.graded,
      cards_path: rows.cards_path,
      value_path: rows.card_value_path,
      graded_path: Paths.page_path(region, :graded_cards),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Co to jest slab"},
      {:diagram, slab_diagram()},
      {:h2, "Ile kosztuje grading"},
      {:table, fee_header(), fee_rows()},
      {:note, fee_note()},
      {:h2, "Jak wygląda grading"},
      {:steps, grading_steps()},
      {:h2, "Co sprawdzić przed gradingiem"},
      {:list, checks()},
      {:p, where_to_check(data)},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
  end

  defp lead(data) do
    "Grading zwraca się tylko wtedy, gdy karta w slabie jest droższa od karty surowej " <>
      "o więcej niż opłata za usługę i wysyłka w obie strony. Cen kart z gradingiem " <>
      "nie mamy, więc pokazujemy stronę opłaty w cenniku poniżej i stronę karty " <>
      "surowej w naszych cenach. " <> offer_sentence(data)
  end

  # The guide's list holds raw cards only; saying how many graded offers it has
  # and where keeps the lead from promising a comparison it cannot draw.
  defp offer_sentence(%{graded: 0}), do: "Dziś żaden sklep z listy nie ma karty z gradingiem."

  defp offer_sentence(%{graded: graded}) do
    "Dziś karty z gradingiem ma " <> Format.offers(graded) <> " w sklepach z listy."
  end

  # The drawing's spots, in its own order: the label, the card, the certificate
  # number at the foot and the sealed case.
  defp slab_diagram do
    %{
      kind: :slab,
      title: "Budowa slabu",
      description:
        "Rysunek slabu: etykieta z oceną, karta w środku, numer certyfikatu " <>
          "i zgrzewany pojemnik.",
      callouts: [
        "Etykieta: nazwa karty i ocena od 1 do 10, z ocenami połówkowymi.",
        "Karta w środku, widoczna przez tworzywo.",
        "Numer certyfikatu i kod QR do sprawdzenia w serwisie firmy.",
        "Zgrzewany pojemnik, odporny na próby otwarcia."
      ]
    }
  end

  defp fee_header, do: ["Usługa", "Opłata za kartę", "Limit wartości", "Czas (dni robocze)"]

  defp fee_rows do
    [
      fee_row("Bulk", @bulk_fee, @bulk_value, @bulk_days),
      fee_row("Economy", @economy_fee, @economy_value, @economy_days),
      fee_row("Standard", @standard_fee, @standard_value, @standard_days)
    ]
  end

  defp fee_row(name, fee, value, days), do: [name, usd(fee), usd(value), Format.number(days)]

  defp usd(amount), do: Format.number(amount) <> " USD"

  defp fee_note do
    "CGC liczy ten cennik w dolarach, dla przesyłek bezpośrednich do USA; wysyłka " <>
      "w obie strony jest poza nim. Bulk wymaga minimum " <>
      Format.number(@bulk_min_cards) <> " kart, a czasy są szacunkowe."
  end

  # The one figure that answers the title from our own data: whether anything
  # in the guide's shops already carries a grade.
  defp grading_steps do
    [
      %{
        title: "Zgłoszenie",
        text: "Przesyłkę otwiera personel pod kamerami i sprawdza ją z formularzem."
      },
      %{
        title: "Ocena",
        text: "Ocenia kilka osób, nie wiedząc, kto przysłał kartę."
      },
      %{
        title: "Zwrot",
        text: "Karta wraca w zgrzewanym pojemniku z etykietą i numerem certyfikatu."
      }
    ]
  end

  defp checks do
    [
      "Czy wartość karty mieści się w limicie.",
      "Czy stan karty da dobrą ocenę: rysa ją obniża.",
      "Czy kupujący płaci za pewność stanu, nie za kartę."
    ]
  end

  defp where_to_check(data) do
    "Zanim wyślesz kartę, znajdź ją w " <>
      link_if(data.cards_path, "liście kart") <>
      ": strona karty pokazuje trend Cardmarket i ceny sklepów." <> graded_sentence(data)
  end

  # The graded-cards page answers 404 when no shop lists a slab, so the page
  # names it only when it has something to show.
  defp graded_sentence(%{graded: 0}), do: ""

  defp graded_sentence(data) do
    " Slaby, które sklepy wystawiają na sprzedaż, zbiera osobna strona: " <>
      link_if(data.graded_path, "karty gradowane") <> "."
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    Format.sentence(
      "Opis slabu, kroki oceny i cennik CGC sprawdzone " <>
        Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"CGC Cards: usługi i opłaty", "https://www.cgccards.com/submit/services-fees/"},
      {"CGC Cards: przebieg oceny", "https://www.cgccards.com/card-grading/grading-process/"},
      {"CGC Cards: pojemnik i etykieta", "https://www.cgccards.com/card-grading/holder-label/"},
      {"CGC Cards: skala ocen", "https://www.cgccards.com/card-grading/grading-scale/"}
    ]
  end
end
