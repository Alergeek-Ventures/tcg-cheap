defmodule TcgCheapWeb.Articles.Hungary.BuyingAbroad do
  @moduledoc """
  Hungary's "Külföldi kártyarendelés: mennyi vám jön rá 2026-ban?": which
  foreign orders reach the reader duty-free and which do not, what the two
  charges of 2026 are, and what delivery costs at the shops abroad the guide
  already knows.

  The shops, their countries and their delivery prices are today's, from
  `TcgCheapWeb.Article.Rows.delivery_abroad/2`; the layout writes them. The
  customs facts (the €3 duty, its per-item reading and its end date, the €2
  handling fee) are law, not data: they were read from the sources below and
  carry the day they were checked in a note, so the page dates them apart from
  the delivery prices.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # Customs and the EU handling fee were checked here and are not read from
  # the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :buying_abroad

  @impl true
  def slug, do: "kulfoldi-kartyarendeles-vam"

  @impl true
  def title(_data), do: "Külföldi kártyarendelés: mennyi vám jön rá 2026-ban?"

  @impl true
  def description(nil), do: fallback_description()

  def description(%{rows: %{cheapest: %{delivery: delivery}}}) do
    "EU-n kívülről rendelt csomagra 27% áfa, tételenként 2 euró kezelési díj és vám jön, " <>
      "utóbbi 150 euróig 3 euró. A legolcsóbb szállítás " <>
      Format.price(delivery) <> "-tól."
  end

  def description(_no_data), do: fallback_description()

  defp fallback_description do
    "Külföldi kártyarendelés 2026-ban: mikor jön rá vám és uniós kezelési díj, és " <>
      "mennyi a szállítás az útmutató külföldi boltjaiból."
  end

  @impl true
  def updated_on(%{today: nil}), do: @facts_checked_on

  # The sitemap reads no data; the page reads today's delivery prices and
  # stock, so it changes daily.
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.delivery_abroad(region)

    %{today: rows.today, rows: rows, facts_checked_on: @facts_checked_on}
  end

  @impl true
  def blocks(%{rows: rows} = data), do: Layouts.delivery_abroad(rows, text(data))

  # The counts are written before the layout fills the text, so one shop reads
  # as "Egy ..." instead of "1 ...".
  defp text(data) do
    text()
    |> Map.put(:note, note(data))
    |> Map.put(:basis, basis(data.rows.count))
    |> Map.put(:unpriced, unpriced(data.rows.unpriced))
  end

  # The page's words: the layout writes the delivery prices, the counts and
  # the shop names into them.
  defp text do
    %{
      lead:
        "Az EU-n kívülről rendelt csomagra 27% áfa és 2026. november 1. óta tételenként 2 euró " <>
          "uniós kezelési díj jön, 150 euróig pedig július 1. óta tételenként 3 euró " <>
          "átalányvám is; az uniós boltokból nincs vám.",
      heading: "Szállítás külföldről",
      none: "Ma nincs olyan külföldi bolt, amelynek ismernénk a Magyarországra szállítás díját.",
      cheapest_label: "Legolcsóbb szállítás",
      shops_label: "Szállítási díjjal",
      shops_caption: "külföldi bolt",
      free_label: "Ingyenes szállítás",
      free_caption: "a legkisebb összeghatár",
      stock_label: "Ajánlatok",
      stock_caption: "termék és kártya a szállítást megadó boltokban",
      shops_more: "További %{count} bolt megjelenítése",
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "áfa és vám az árban 150 euróig"},
      customs_heading: "Vám és kezelési díj",
      customs: [
        "A 3 euró nem csomagonként, hanem tételenként számít: a Bizottság példája " <>
          "szerint öt póló egy tétel, egy póló és egy óra viszont kettő. A 3 euró " <>
          "2028. július 1-jéig él, utána ismét a normál vám szabálya él; a 150 euró " <>
          "feletti csomagra nem ez a 3 euró jár, ott a rendes vámot számolják ki.",
        "2026. november 1. óta tételenként 2 euró uniós kezelési díj is van. Ez nem " <>
          "vám, hanem a vámkezelés díja, és a csomag értékétől függetlenül jár. A " <>
          "Bizottság szerint az áfa rendelésnél történő kifizetése nem törli a vámot: " <>
          "a 3 euró attól is jár, ha a webshop az IOSS-on keresztül már beszedte az " <>
          "áfát."
      ],
      sources_heading: "Források",
      sources: sources()
    }
  end

  defp basis(1), do: "Egy külföldi bolt adja meg a Magyarországra szállítás díját."

  defp basis(count) do
    Format.number(count) <> " külföldi bolt adja meg a Magyarországra szállítás díját."
  end

  defp unpriced(1) do
    "Egy boltnál nem ismerjük a szállítási díjat, vagy nem tudjuk forintra váltani."
  end

  defp unpriced(count) do
    Format.number(count) <>
      " boltnál nem ismerjük a szállítási díjat, vagy nem tudjuk forintra váltani."
  end

  defp note(%{facts_checked_on: checked_on}) do
    Format.sentence(
      "A vámra és az uniós kezelési díjra vonatkozó adatok ellenőrzése: " <>
        Format.date(checked_on)
    )
  end

  defp sources do
    [
      {"A Tanács (EU) 2026/382 rendelete: 3 eurós átalányvám",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
      {"A Bizottság (EU) 2026/2152 felhatalmazáson alapuló rendelete: 2 eurós kezelési díj",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
      {"Európai Bizottság: útmutató a 3 eurós átalányvámhoz",
       "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
      {"NAV: az új, három eurós vámszabály leggyakoribb kérdései",
       "https://nav.gov.hu/sajtoszoba/hirek/Az_uj_harom_euros_vamszabaly_leggyakoribb_kerdesei"},
      {"Magyar Posta: áfa, vám és uniós kezelési díj az EU-n kívülről érkező küldeményekre",
       "https://www.posta.hu/vam2021"}
    ]
  end
end
