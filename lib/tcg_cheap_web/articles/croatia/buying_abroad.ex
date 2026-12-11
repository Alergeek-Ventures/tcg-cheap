defmodule TcgCheapWeb.Articles.Croatia.BuyingAbroad do
  @moduledoc """
  Croatia's "Kupnja Pokémon karata iz inozemstva i carina": the customs
  answer for a parcel from outside the EU, what a buyer in Bosnia and
  Herzegovina pays instead, and where the delivery prices of the shops abroad
  are compared.

  The answer branches on the shops the guide reads: every shop abroad that
  delivers here is named with its country (`TcgCheap.Countries`), so the
  reader learns which of them sit outside the EU and pay the €3 duty and the
  €2 handling fee. Delivery prices stay on the `where_to_buy` page, which
  already compares them; this page prints only the cheapest.

  The customs and VAT sentences come from the checked research file for this
  task and from the pages in the sources block, dated apart from the prices.
  The carrier's clearance fee is Hrvatska pošta's own published charge, not a
  customs duty.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Checked on their own pages on this day, not read from the database.
  @facts_checked_on ~D[2026-12-11]

  # The EU member states, by ISO code: a shop abroad outside this list sends
  # from a third country, so its parcel pays the duty and the handling fee.
  @eu ~w(AT BE BG CY CZ DE DK EE ES FI FR GR HR HU IE IT LT LU LV MT NL PL PT RO SE SI SK)

  @impl true
  def topic, do: :buying_abroad

  @impl true
  def slug, do: "kupnja-iz-inozemstva-carina"

  @impl true
  def title(_data), do: "Kupnja Pokémon karata iz inozemstva i carina"

  @impl true
  def description(nil) do
    "Carina i PDV na Pokémon karte iz inozemstva: što se plaća na pošiljke izvan " <>
      "Europske unije i što vrijedi za kupce u Bosni i Hercegovini."
  end

  def description(%{non_eu: []}) do
    "Iz trgovina u Europskoj uniji carine nema. Što se plaća na pošiljke izvan Unije i " <>
      "uvoz u Bosnu i Hercegovinu."
  end

  def description(%{non_eu: _some}) do
    "Izvan Europske unije plaća se carina od 3 € za pošiljke do 150 € i naknada od 2 € " <>
      "po stavci. Što vrijedi za kupce u Hrvatskoj i Bosni i Hercegovini."
  end

  def description(_no_data), do: description(nil)

  # The page prints today's delivery prices; the day they were read is its date.
  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(%TcgCheapWeb.Region{} = region, _now) do
    directory = ShopDirectory.directory(region.market)

    foreign =
      directory.abroad
      |> Enum.map(&row/1)
      |> Enum.filter(&(&1.delivery? and &1.stocked?))
      |> Enum.sort_by(& &1.shipping, Decimal)

    %{
      today: directory.on,
      foreign: foreign,
      cheapest: List.first(foreign),
      non_eu: Enum.reject(foreign, &(&1.code in @eu)),
      products_path: Paths.page_path(region, :products),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy}),
      facts_checked_on: @facts_checked_on
    }
  end

  # A shop abroad may come with delivery nil (only listed, or no rate for its
  # currency); it is read as having no delivery price, never dereferenced.
  defp row(shop) do
    delivery = shop.delivery

    country = Countries.fetch!(shop.country)

    %{
      name: shop.name,
      code: shop.country,
      shipped_from: country.shipped_from(),
      delivered_from: country.delivered_from(),
      delivery?: delivery != nil,
      stocked?: shop.sealed.in_stock + shop.singles.in_stock > 0,
      shipping: delivery && delivery.shipping_from,
      free: delivery && delivery.free_shipping_from
    }
  end

  @impl true
  def blocks(%{foreign: []}) do
    [
      {:lead,
       "Trgovine iz Europske unije šalju bez carine i naknade za rukovanje; carina od 3 € " <>
         "za pošiljke do 150 € i naknada od 2 € po stavci plaćaju se na pošiljke izvan " <>
         "Unije. Danas nijedna trgovina iz inozemstva nema proizvoda na stanju uz " <>
         "objavljenu cijenu dostave u Hrvatsku."}
    ]
    |> Enum.concat(customs_blocks())
    |> Enum.concat(bosnia_block())
    |> Enum.concat([
      {:note, facts_note(@facts_checked_on)},
      {:h2, "Izvori"},
      {:sources, sources()}
    ])
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Dostava iz inozemstva"},
      {:p, "Najnižu dostavu u Hrvatsku ima " <> cheapest_sentence(data)},
      {:p,
       "U cijeni koju vodič pokazuje za proizvod u stranoj trgovini dostava je već " <>
         "uračunata. Cijene dostave po trgovinama usporedi u tekstu " <>
         where_to_buy_link(data) <> "."}
    ]
    |> Enum.concat(customs_blocks())
    |> Enum.concat(bosnia_block())
    |> Enum.concat([
      {:p,
       "Sve proizvode koje trgovine danas imaju na stanju vidiš na " <>
         ArticleText.link("popisu proizvoda", data.products_path) <> "."},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Izvori"},
      {:sources, sources()}
    ])
  end

  # The title's answer: which of the shops the guide reads are outside the EU,
  # and only then where the cheapest delivery is.
  defp lead(%{non_eu: non_eu}), do: customs_answer(non_eu)

  defp customs_answer([]) do
    "Među trgovinama iz inozemstva koje danas imaju proizvode na stanju nema nijedne " <>
      "izvan Europske unije, pa carine ni naknade za rukovanje nema."
  end

  defp customs_answer([one]) do
    "Iz trgovina u Europskoj uniji carine i naknade za rukovanje nema. Od trgovina iz " <>
      "inozemstva koje danas imaju proizvode na stanju, jedna je izvan Europske unije: " <>
      "#{one.name} #{one.shipped_from}. Na njezine pošiljke plaća se carina od 3 € (za " <>
      "pošiljke do 150 €) i naknada od 2 € po stavci."
  end

  defp customs_answer(many) do
    "Iz trgovina u Europskoj uniji carine i naknade za rukovanje nema. Od trgovina iz " <>
      "inozemstva koje danas imaju proizvode na stanju, izvan Unije su: " <>
      Enum.map_join(many, ", ", &"#{&1.name} (#{&1.shipped_from})") <>
      ". Na njihove se pošiljke plaća carina od 3 € (za pošiljke do 150 €) i naknada " <>
      "od 2 € po stavci."
  end

  defp cheapest_sentence(%{
         cheapest: %{name: name, shipping: shipping, shipped_from: shipped}
       }) do
    "#{name}, koji #{shipped}: #{Format.price(shipping)}."
  end

  defp where_to_buy_link(%{where_to_buy_path: path}) when is_binary(path) do
    ArticleText.link("Gdje kupiti Pokémon karte", path)
  end

  defp where_to_buy_link(_no_article), do: "Gdje kupiti Pokémon karte"

  # The customs rules come from the research file's checked acts and dates; a
  # sentence here must not extend them to another value or another fee.
  defp customs_blocks do
    [
      {:h2, "Carina i PDV na pošiljke izvan Europske unije"},
      {:p,
       "Od 1. srpnja 2026. pošiljka izvan Europske unije vrijedna do 150 € plaća " <>
         "carinu od 3 € po stavci, a ne po pošiljci: pet jednakih booster paketića je " <>
         "jedna stavka, a paketić i podloga za igru dvije. Koliko se stavki broji za " <>
         "više različitih karata, nismo mogli potvrditi. Iznad 150 € carina se računa " <>
         "po podrijetlu, vrsti robe i vrijednosti pošiljke. Fiksna carina vrijedi do " <>
         "1. srpnja 2028."},
      {:p,
       "Od 1. studenoga 2026. ista pošiljka plaća i naknadu Europske unije za " <>
         "rukovanje od 2 € po stavci. Ta naknada vrijedi i za pošiljke vrijedne više od " <>
         "150 €, a Carinska uprava naplaćuje je kao naknadu za rukovanje (F00). Na uvoz " <>
         "se plaća i hrvatski PDV od 25 %, ako ga trgovina nije već naplatila pri kupnji " <>
         "(IOSS)."},
      {:p,
       "Carinu i naknadu plaća prodavač ili uvoznik; do kupca stižu preko platforme, " <>
         "pošte ili kurira. Kad pošiljku carini Hrvatska pošta, za pošiljke do 150 € bez " <>
         "IOSS-a naplaćuje i troškove zastupanja od 2,46 €; uz IOSS ih nema."}
    ]
  end

  # A reader in Bosnia and Herzegovina pays that country's import rules, not
  # Croatia's; the only delivery figure our directory can support is the
  # Croatian shop that publishes one.
  defp bosnia_block do
    [
      {:h2, "Kupnja iz Bosne i Hercegovine"},
      {:p,
       "Prema američkoj trgovinskoj službi, na uvoz u Bosnu i Hercegovinu plaća se PDV " <>
         "od 17 %. Carinsku stopu za karte nismo mogli potvrditi."},
      {:p,
       "Dabas navodi dostavu u Bosnu i Hercegovinu za 23 €, rok je otprilike 5–10 radnih " <>
         "dana (može biti i dulji), a mogući dodatni troškovi carinjenja i poreza idu na " <>
         "teret kupca. Cijene u vodiču računaju dostavu u Hrvatsku, pa za narudžbu u " <>
         "Bosnu i Hercegovinu provjeri uvjete trgovine."}
    ]
  end

  defp facts_note(on) do
    Format.sentence(
      "Podaci o carini, naknadi, porezu, troškovima Hrvatske pošte i uvjetima Dabasa " <>
        "provjereni su " <> Format.date(on) <> "."
    )
  end

  defp sources do
    [
      {"Vijeće EU: Uredba (EU) 2026/382 o carini od 3 €",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
      {"Komisija: Delegirana uredba (EU) 2026/2152 o naknadi od 2 €",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
      {"Europska komisija: privremena carina na pošiljke niske vrijednosti",
       "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
      {"Carinska uprava: naknada za rukovanje (F00) od 1. studenoga 2026.",
       "https://carina.gov.hr/vijesti/novosti-u-e-trgovini-od-1-studenog-2026/20603"},
      {"Hrvatska pošta: carinski nadzor, troškovi zastupanja 2,46 €",
       "https://www.posta.hr/carinski-nadzor"},
      {"Zakon o porezu na dodanu vrijednost: stopa od 25 %",
       "https://www.zakon.hr/z/1455/zakon-o-porezu-na-dodanu-vrijednost"},
      {"US Commercial Service: uvoz u Bosnu i Hercegovinu, PDV 17 %",
       "https://www.trade.gov/country-commercial-guides/bosnia-and-herzegovina-import-tariffs"},
      {"Dabas: plaćanje i dostava, dostava u Bosnu i Hercegovinu",
       "https://dabas.hr/placanje-dostava/"}
    ]
  end
end
