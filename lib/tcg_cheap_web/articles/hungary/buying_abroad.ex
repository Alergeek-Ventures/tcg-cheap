defmodule TcgCheapWeb.Articles.Hungary.BuyingAbroad do
  @moduledoc """
  Hungary's "Külföldi kártyarendelés: mennyi vám jön rá 2026-ban?": which
  foreign orders reach the reader duty-free and which do not, what the two
  charges of 2026 are and what they are not, and what delivery costs at the
  shops abroad the guide already knows.

  The shops, their countries and their delivery prices are today's, from
  `TcgCheap.Sealed.ShopDirectory.directory/1` for the region's market. The
  customs facts (the €3 duty, its per-item reading and its end date, the €2
  handling fee, the EU's member states) are law, not data: they were read from
  the sources below and carry the day they were checked in a note, so the page
  dates them apart from the delivery prices.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Customs and the EU handling fee were checked here and are not read from
  # the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @vowels ~w(a á e é i í o ó ö ő u ú ü ű)

  # The EU's member states, whose parcels cross no customs border into
  # Hungary. The guide's shops abroad are in some of them, and one is not.
  @eu ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE)

  # The country in a table cell and the adjective a Hungarian sentence needs:
  # "a cseh Varázslatos Játékok", not "a Csehország Varázslatos Játékok".
  @countries %{
    "GB" => {"Egyesült Királyság", "brit"},
    "NL" => {"Hollandia", "holland"},
    "CZ" => {"Csehország", "cseh"},
    "PL" => {"Lengyelország", "lengyel"},
    "DE" => {"Németország", "német"},
    "SE" => {"Svédország", "svéd"},
    "DK" => {"Dánia", "dán"},
    "HR" => {"Horvátország", "horvát"},
    "PT" => {"Portugália", "portugál"}
  }

  @impl true
  def topic, do: :buying_abroad

  @impl true
  def slug, do: "kulfoldi-kartyarendeles-vam"

  @impl true
  def title(_data), do: "Külföldi kártyarendelés: mennyi vám jön rá 2026-ban?"

  @impl true
  def description(nil), do: fallback_description()

  def description(%{cheapest: %{} = cheapest}) do
    "Az EU-n kívülről rendelt csomagra 2026-ban tételenként 3 euró vám és 2 euró " <>
      "kezelési díj jön; az uniós boltokból nem. A legolcsóbb szállítás " <>
      Format.price(cheapest.price) <> "-tól."
  end

  def description(_no_data), do: fallback_description()

  defp fallback_description do
    "Külföldi kártyarendelés 2026-ban: mikor jön rá vám és uniós kezelési díj, és " <>
      "mennyi a szállítás a guide külföldi boltjaiból."
  end

  @impl true
  def updated_on(%{today: nil}), do: @facts_checked_on

  # The sitemap reads no data; the page reads today's delivery prices and
  # stock, so it changes daily.
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)

    rows =
      directory.abroad
      |> Enum.filter(& &1.delivery)
      |> Enum.map(&row/1)

    eu = Enum.filter(rows, & &1.in_eu)
    outside = Enum.reject(rows, & &1.in_eu)

    %{
      today: directory.on,
      abroad: length(rows),
      eu: length(eu),
      outside: outside,
      cheapest: cheapest(eu),
      free: Enum.filter(rows, &(&1.free_from != nil)),
      free_count: Enum.count(rows, &(&1.free_from != nil)),
      where_path: Paths.page_path(region, {:article, :where_to_buy}),
      products_path: Paths.page_path(region, :products),
      facts_checked_on: @facts_checked_on
    }
  end

  defp row(shop) do
    {country, adjective} = Map.get(@countries, shop.country, {shop.country, shop.country})

    %{
      name: shop.name,
      country: country,
      country_adj: adjective,
      in_eu: shop.country in @eu,
      shipping: shop.delivery.shipping_from,
      free_from: shop.delivery.free_shipping_from
    }
  end

  defp cheapest([]), do: nil

  defp cheapest(rows) do
    row = Enum.sort_by(rows, & &1.shipping, Decimal) |> List.first()
    %{name: row.name, country: row.country_adj, price: row.shipping, count: length(rows)}
  end

  @impl true
  def blocks(data), do: [{:lead, lead(data)} | rest(data)]

  defp lead(%{cheapest: nil}) do
    "A guide ma nem ismer olyan külföldi boltot az EU-ban, amelynek a " <>
      "Magyarországra szállítási díja ismert lenne, ezért a szállítás költségét nem " <>
      "tudjuk megmutatni. A vám " <>
      "szabálya enélkül is él: az EU-n kívülről rendelt, 150 eurónál kisebb értékű " <>
      "csomagra 2026. július 1. óta tételenként 3 euró vámot kell fizetni."
  end

  defp lead(data) do
    "A guide " <>
      Format.number(data.abroad) <>
      " külföldi boltot ismer, amely Magyarországra szállít; ebből " <>
      Format.number(data.eu) <>
      " uniós országban van, és a legolcsóbb szállítás " <>
      Format.price(data.cheapest.price) <>
      "-tól. Az EU-n kívülről rendelt csomagra viszont 2026. július 1. óta tételenként " <>
      "3 euró vám, november 1. óta pedig tételenként 2 euró uniós kezelési díj is jön."
  end

  @spec rest(map()) :: [TcgCheapWeb.Article.block()]
  defp rest(data) do
    charges_section() ++
      payer_section() ++
      eu_section(data) ++
      delivery_section(data) ++
      myths_section(data) ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp charges_section do
    [
      {:h2, "Mi változott 2026-ban"},
      {:p,
       "A NAV tájékoztatása szerint 2026. július 1-jétől a webáruházból rendelt, EU-n " <>
         "kívülről érkező, 150 eurónál kisebb értékű csomagokban lévő áruk után " <>
         "tételenként 3 euró átalányvámot kell fizetni. A Bizottság szerint ez a " <>
         "korábbi, június 30-ig érvényes vámmentességet váltja fel."},
      {:p,
       "A 3 euró nem csomagonként, hanem tételenként számít: a Bizottság példája " <>
         "szerint öt póló egy tétel, egy póló és egy óra viszont kettő. A Bizottság " <>
         "példája alapján ez a boosterekre is áll: öt egyforma booster egy tétel, de ha " <>
         "mellé egy playmat kerül a csomagba, az már két tétel."},
      {:p,
       "A 3 euró 2028. július 1-jéig él, utána ismét a normál vám szabálya él. A 150 euró " <>
         "feletti csomagra nem ez a 3 euró jár: ott a rendes vámot számolják ki."},
      {:p,
       "2026. november 1. óta tételenként 2 euró uniós kezelési díj is van. Ez nem " <>
         "vám, hanem a vámkezelés díja, és a csomag értékétől függetlenül jár."}
    ]
  end

  defp payer_section do
    [
      {:h2, "Ki fizeti be, és hogyan"},
      {:p,
       "A NAV tájékoztatása szerint a rendelőnek nincs külön tennivalója: a vámkezelést " <>
         "az árut szállító cég végzi el. A Bizottság szerint a vámot a bevallást tevő " <>
         "fél fizeti be, és csak nagyon ritka esetben kell a vevőnek magának bevallania. " <>
         "A két díj így a webshopon, a postán vagy a futáron keresztül jut el hozzád, " <>
         "jellemzően a rendelésnél vagy a kézbesítéskor."}
    ]
  end

  defp eu_section(data) do
    [
      {:h2, "Melyik rendelésre nem vonatkozik"},
      {:p,
       "Az EU-n belüli rendelésre nem jön vám: a csomag a belső piacon belül marad. A " <>
         "guide uniós boltjainál ezért csak a szállítási díjjal kell számolnod. Japánból " <>
         "vagy az USA-ból rendelt csomagra viszont a behozatal szabályai vonatkoznak, " <>
         "mert egyik sem uniós tagállam." <>
         outside_sentence(data.outside)}
    ]
  end

  defp outside_sentence([]), do: ""

  defp outside_sentence([row]) do
    " Ugyanez áll " <>
      article(row.country_adj) <>
      " " <>
      row.country_adj <>
      " " <>
      row.name <>
      " csomagjára is."
  end

  defp outside_sentence(rows) do
    " Ugyanez áll a következő boltok csomagjaira, mert országuk nem uniós tagállam: " <>
      Enum.map_join(rows, ", ", fn row -> row.country_adj <> " " <> row.name end) <> "."
  end

  defp delivery_section(%{cheapest: nil}) do
    [
      {:h2, "Mennyi a szállítás a guide adatában"},
      {:p,
       "A guide ma nem ismer olyan külföldi boltot az EU-ban, amelynek a Magyarországra " <>
         "szállítási díja ismert lenne, ezért itt nincs mit összevetni. A vám ettől " <>
         "még a fenti szabály szerint számít."}
    ]
  end

  defp delivery_section(data) do
    [
      {:h2, "Mennyi a szállítás a guide adatában"},
      {:p,
       "A legolcsóbb ismert szállítás " <>
         Format.price(data.cheapest.price) <>
         "-tól, " <>
         article(data.cheapest.country) <>
         " " <>
         data.cheapest.country <>
         " " <>
         data.cheapest.name <>
         " boltjánál. A " <>
         Format.number(data.abroad) <>
         " külföldi bolt közül " <>
         Format.number(data.free_count) <>
         " ad meg ingyenes szállítási határt; ezeket mutatja a táblázat. A szállítási " <>
         "díj a bolt saját ára, a vámot nem tartalmazza."},
      {:table, ["Bolt", "Ország", "Szállítás ettől", "Ingyenesen ettől"], free_rows(data.free)}
    ]
  end

  defp free_rows(rows) do
    rows
    |> Enum.sort_by(& &1.free_from, Decimal)
    |> Enum.map(fn row ->
      [
        row.name,
        row.country,
        Format.price(row.shipping),
        Format.price(row.free_from) <> " felett"
      ]
    end)
  end

  defp myths_section(data) do
    [
      {:h2, "Amit ne hidd el"},
      {:list,
       [
         "A 3 euró nem csomagonként jár: tételenként számít, tehát egy csomagban több " <>
           "tétel után több 3 eurót kell fizetni.",
         "A 150 euró feletti csomagra nem a 3 eurós átalány jár; ott a rendes vám " <>
           "szerint számolnak.",
         "A Bizottság szerint az áfa rendelésnél történő kifizetése nem törli a vámot: " <>
           "a 3 euró attól is jár, ha a webshop az IOSS-on keresztül már beszedte az áfát."
       ]},
      {:p,
       "A magyar boltok kínálatát a " <>
         ArticleText.link("hol vegyél Pokémon kártyát", data.where_path) <>
         " című cikkünk mutatja, a külföldi boltok ajánlatait pedig a " <>
         ArticleText.link("termékkínálat", data.products_path) <> "."}
    ]
  end

  defp facts_note(checked_on) do
    "A vámra, az uniós kezelési díjra és az uniós tagállamokra vonatkozó adatok " <>
      "ellenőrzése: " <> Format.date(checked_on)
  end

  defp article(name) do
    if String.downcase(String.first(name)) in @vowels, do: "az", else: "a"
  end

  defp sources do
    [
      {"NAV: Az új, három eurós vámszabály leggyakoribb kérdései",
       "https://nav.gov.hu/sajtoszoba/hirek/Az_uj_harom_euros_vamszabaly_leggyakoribb_kerdesei"},
      {"Európai Bizottság: Guidance on the temporary flat fee on low-value imports",
       "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
      {"Carinska uprava: Novosti u e-trgovini od 1. studenog 2026.",
       "https://carina.gov.hr/vijesti/novosti-u-e-trgovini-od-1-studenog-2026/20603"},
      {"Európai Unió: tagállamok",
       "https://european-union.europa.eu/principles-countries-history/eu-countries_en"}
    ]
  end
end
