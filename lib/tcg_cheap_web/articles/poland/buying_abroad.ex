defmodule TcgCheapWeb.Articles.Poland.BuyingAbroad do
  @moduledoc """
  Poland's "Zakupy z zagranicy: cło i VAT": a parcel from a European Union shop
  crosses no border clearance, and a parcel from outside the EU pays the flat
  duty and VAT, with the post's own fee.

  The page keeps the two apart. The EU section names the shops that ship from
  the Union and their delivery prices to Poland, all of them today's, from
  `TcgCheapWeb.Article.Rows.delivery_abroad/2`; the delivery figures sit in the
  chips above it. The non-EU section carries the customs figures, which are law
  rather than a daily read: the flat 3 EUR duty per item line and its two-year
  term, the 2 EUR handling fee per item line, the customs debtor, the 23% VAT with IOSS and Poczta Polska's postal
  fee, read on the Treasury's and the post's own pages on 12 December 2026 and
  carrying that day in the note.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format}

  # Customs, VAT and the post's fee are checked on their own pages, not read
  # from the database.
  @facts_checked_on ~D[2026-12-12]

  # The countries of the app's shops that are in the European Union: a parcel
  # from one of them crosses no border clearance, so the customs rules below
  # must be kept away from those examples. The United Kingdom is not in it.
  @eu_countries MapSet.new(~w(BE CZ DE DK HR HU NL PL PT SI SE))
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @impl true
  def topic, do: :buying_abroad

  @impl true
  def slug, do: "zakupy-z-zagranicy-clo"

  @impl true
  def title(_data), do: "Zakupy z zagranicy: cło i VAT na karty Pokémon"

  @impl true
  def description(nil) do
    "Paczka z UE bez odprawy i cła; spoza UE VAT 23%, od pozycji 2 EUR opłaty i 3 EUR cła " <>
      "(do 150 EUR)."
  end

  def description(%{rows: %{cheapest: %{delivery: delivery}}}) do
    "Paczka z UE bez odprawy i cła; spoza UE VAT 23%, od pozycji 2 EUR opłaty i 3 EUR cła " <>
      "(do 150 EUR). Najniższa dostawa z UE: " <> Format.price(delivery) <> "."
  end

  def description(_no_shops), do: description(nil)

  # The page prints today's delivery prices, so the day they were read is its
  # date; the customs facts keep their own day in the note.
  @impl true
  def cover(_no_data), do: nil

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.delivery_abroad(region)

    %{
      today: rows.today,
      rows: rows,
      eu_only: eu_only?(rows.shops),
      facts_checked_on: @facts_checked_on
    }
  end

  # Whether every shop on the list ships from the European Union; only then may
  # the chips and the section call them EU shops.
  defp eu_only?([]), do: false
  defp eu_only?(shops), do: Enum.all?(shops, &MapSet.member?(@eu_countries, &1.country))

  @impl true
  def blocks(%{rows: rows} = data) do
    [
      {:lead, lead()},
      chips(rows, data.eu_only),
      eu_section(rows, data.eu_only),
      non_eu_section(),
      {:note, note(data.facts_checked_on)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false, []]))
  end

  # The answer: which parcel crosses the border and which does not.
  defp lead do
    "Paczka z unijnego sklepu nie przechodzi odprawy celnej i nie płaci cła ani " <>
      "VAT-u importowego. Przesyłka spoza UE płaci 3 EUR cła od pozycji towarowej " <>
      "w przesyłce do 150 EUR, 2 EUR opłaty manipulacyjnej od każdej pozycji oraz 23% VAT."
  end

  # The delivery figures belong to the EU shops: a reader sees what an EU parcel
  # costs without any customs in it.
  defp chips(rows, eu_only) do
    chips =
      [
        cheapest_chip(rows.cheapest),
        shops_chip(rows, eu_only),
        free_chip(rows.free_from, eu_only)
      ]
      |> Enum.reject(&is_nil/1)

    if chips == [], do: [], else: [{:chips, chips}]
  end

  defp cheapest_chip(nil), do: nil

  defp cheapest_chip(row) do
    %{
      label: "Najniższa dostawa",
      value: Format.price(row.delivery),
      caption: row.name,
      detail: delivered_from(row)
    }
  end

  defp shops_chip(%{count: 0}, _eu_only), do: nil

  defp shops_chip(rows, eu_only) do
    %{
      label: shops_label(eu_only),
      value: Format.number(rows.count),
      caption: "z ceną dostawy do Polski",
      detail: unpriced_detail(rows.unpriced)
    }
  end

  defp unpriced_detail(0), do: nil

  defp unpriced_detail(count),
    do: "u #{Format.number(count)} ceny dostawy nie znamy"

  defp free_chip(nil, _eu_only), do: nil

  defp free_chip(free_from, eu_only) do
    %{
      label: "Darmowa dostawa od",
      value: Format.price(free_from),
      caption: free_caption(eu_only),
      detail: nil
    }
  end

  defp shops_label(true), do: "Sklepy w UE"
  defp shops_label(false), do: "Sklepy z zagranicy"

  defp free_caption(true), do: "najniższy próg sklepów z UE"
  defp free_caption(false), do: "najniższy próg sklepów z zagranicy"

  # A parcel from an EU shop stays inside the single market: no clearance, no
  # duty and no import VAT, and the only cost beside the product is delivery.
  defp eu_section(rows, eu_only) do
    [
      {:h2, eu_heading(eu_only)},
      {:p, eu_basis(rows, eu_only)},
      shops_block(rows.shops)
    ]
  end

  defp eu_heading(true), do: "Przesyłki z Unii Europejskiej"
  defp eu_heading(false), do: "Przesyłki z zagranicy"

  defp eu_basis(%{count: 0} = _rows, eu_only) do
    eu_rule(eu_only) <> " Dziś żaden z nich nie podaje ceny dostawy do Polski."
  end

  defp eu_basis(rows, eu_only) do
    eu_rule(eu_only) <> " " <> eu_count_sentence(rows)
  end

  defp eu_rule(true) do
    "Sklepy z listy wysyłają z Unii Europejskiej: paczka idzie w ramach " <>
      "jednolitego rynku, bez odprawy celnej, cła i VAT-u importowego. Płacisz " <>
      "produkt i dostawę."
  end

  defp eu_rule(false) do
    "Sklepy z listy wysyłają z zagranicy; unijna paczka nie przechodzi odprawy " <>
      "celnej i nie płaci cła ani VAT-u importowego, a zasady dla przesyłek spoza " <>
      "UE są niżej."
  end

  # The count names every shop with a delivery price; the rows below are only
  # the cheapest few, so the sentence says how many they are.
  defp eu_count_sentence(%{count: count} = rows) do
    verb = ArticleText.plural(count, ["podaje", "podają", "podaje"])
    shown = length(rows.shops)

    base = "#{Format.number(count)} z nich #{verb} cenę dostawy do Polski"

    base =
      case rows.unpriced do
        0 -> base
        unpriced -> base <> ", u #{Format.number(unpriced)} ceny nie znamy"
      end

    base =
      if shown < count,
        do: base <> "; poniżej " <> cheapest_words(shown),
        else: base

    base <> "."
  end

  defp cheapest_words(1), do: "najtańszy z nich"
  defp cheapest_words(2), do: "dwa najtańsze"
  defp cheapest_words(3), do: "trzy najtańsze"
  defp cheapest_words(count), do: "najtańsze z nich (#{Format.number(count)})"

  defp shops_block([]), do: []

  defp shops_block(shops) do
    [
      {:shops,
       Enum.map(shops, fn row ->
         %{
           key: row.key,
           name: row.name,
           url: row.url,
           note: delivered_from(row),
           delivery: Format.price(row.delivery)
         }
       end), %{more: @shops_more}}
    ]
  end

  # https://unicorncards.co.uk/international_shipping (2026-12-26): orders to
  # the EU come with VAT and duties prepaid (IOSS, so up to 150 EUR).
  defp delivered_from(%{key: "unicorncards"} = row),
    do: Countries.fetch!(row.country).shipped_from() <> " · VAT i cło w cenie do 150 €"

  defp delivered_from(row), do: Countries.fetch!(row.country).shipped_from()

  # The customs rules, for parcels from outside the EU only: the flat duty and
  # what an item line is, then the three questions a buyer asks, each answered
  # in two short sentences.
  defp non_eu_section do
    [
      {:h2, "Przesyłki spoza Unii Europejskiej"},
      {:compare, customs_compare()},
      {:p, duty_note()},
      {:steps, answers()}
    ]
  end

  # The figures the paragraphs below explain, side by side: an EU parcel
  # crosses no border, and the rest is what a parcel from outside pays.
  defp customs_compare do
    %{
      columns: ["Z UE", "Spoza UE"],
      rows: [
        ["Cło", "brak", "3 EUR od pozycji towarowej w przesyłce do 150 EUR"],
        [
          "Opłata manipulacyjna UE",
          "brak",
          "2 EUR od pozycji towarowej, bez względu na wartość, od 1 listopada 2026 r."
        ],
        ["VAT importowy", "brak", "23%"],
        ["Odprawa celna", "nie przechodzi", "przechodzi każda przesyłka"],
        [
          "Opłata pocztowa",
          "brak",
          "Poczta dolicza za zgłoszenie stałą opłatę " <>
            Format.price(Decimal.new("11.50"))
        ]
      ]
    }
  end

  # The duty the compare's first row states: its term and what an item line is,
  # the one detail a buyer needs to count the 3 EUR.
  defp duty_note do
    "Cło 3 EUR obowiązuje od 1 lipca 2026 r. do 1 lipca 2028 r. i liczy się od " <>
      "pozycji towarowej, a nie od paczki: dwie koszulki to jedna pozycja, koszulka " <>
      "i etui to dwie. Droższą przesyłkę rozlicza się według zwykłych zasad celnych."
  end

  # The three questions the compare leaves open, each answered in two sentences
  # from the same sources.
  defp answers do
    [
      %{
        title: "Kiedy zapłacisz VAT?",
        text:
          "VAT wynosi 23%. Sprzedawca rozliczający go przez IOSS ma go w cenie " <>
            "przesyłki do 150 EUR i wiesz o tym przy zakupie, a nie przy odbiorze."
      },
      %{
        title: "Kto rozlicza cło?",
        text:
          "Dłużnikiem celnym jest sprzedawca, platforma albo ich przedstawiciel, " <>
            "który zgłasza towar. Cło może być wliczone w cenę lub dostawę, a zwrot " <>
            "towaru nie zwraca cła ani VAT."
      },
      %{
        title: "Ile dolicza poczta?",
        text:
          "Poczta dolicza stałą opłatę " <>
            Format.price(Decimal.new("11.50")) <>
            " za zgłoszenie celno-podatkowe, przez które przechodzi każda przesyłka. " <>
            "Do 150 EUR Poczta zgłasza ją za odbiorcę, a od 150 do 1000 EUR potrzebuje " <>
            "pełnomocnictwa i dolicza VAT oraz cło."
      }
    ]
  end

  defp note(checked_on) do
    Format.sentence("Cło, VAT i opłatę pocztową sprawdziliśmy " <> Format.date(checked_on) <> ".")
  end

  defp sources do
    [
      {"KAS: zmiany w e-commerce od 1 lipca 2026 r.",
       "https://www.gov.pl/web/kas/zmiany-w-e-commerce-od-1-lipca-2026-r"},
      {"KAS: rozporządzenie (UE) 2026/1022 – cło 3 EUR przez dwa lata",
       "https://www.gov.pl/web/kas/nowe-rozporzadzenie-komisji-ue-20261022-i-aktualizacja-wyjasnien-komisji-europejskiej-dotyczacych-pobierania-tymczasowej-oplaty-celnej-3-eur-od-przesylek-o-niskiej-wartosci"},
      {"KAS: unijna opłata manipulacyjna 2 EUR od 1 listopada 2026 r.",
       "https://www.gov.pl/web/kas/nowa-unijna-oplata-manipulacyjna-zwiazana-z-obsluga-zgloszen-celnych-przesylek-w-sprzedazy-na-odleglosc"},
      {"podatki.gov.pl: podstawowa stawka VAT 23%",
       "https://www.podatki.gov.pl/vat/stawki-podatkowe"},
      {"podatki.gov.pl: OSS i IOSS, przesyłki do 150 EUR",
       "https://podatki.gov.pl/pozostale/tax-free-vat-refund-vap-oss-i-ioss/punkt-kompleksowej-obslugi-oss-i-ioss"},
      {"Poczta Polska: zgłoszenia celno-podatkowe i opłata 11,50 zł",
       "https://www.poczta-polska.pl/news/przypomnienie-oraz-zmiany-dotyczace-procesu-i-kosztow-obslugi-zgloszen-celno-podatkowych"}
    ]
  end
end
