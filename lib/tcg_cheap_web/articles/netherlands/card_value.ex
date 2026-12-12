defmodule TcgCheapWeb.Articles.Netherlands.CardValue do
  @moduledoc """
  Nederland: "Oude Pokémon-kaarten gevonden: wat zijn ze waard?" — hoe je een
  kaart opzoekt, wat de Nederlandse kaartpagina laat zien, en hoeveel kaarten
  in elke prijsband van de kaartenlijst vallen.

  De prijsbanden en hun aantallen komen bij elke render uit
  `TcgCheap.Cards.Guide.browse/3`, dezelfde read als de kaartenlijst. De
  mediaan en de verdeling van de goedkoopste winkelprijs komen uit
  `TcgCheap.Cards.Value.guide/1`. De uitleg van de kaartpagina volgt wat
  `single_live.ex` en de Nederlandse methode-tekst daarvan schrijven; de
  verkoopregel van Cardmarket is op één dag gecontroleerd en heeft een eigen
  datum in de notitie.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Bands, Graded, Guide, Priciest, Value}
  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "oude-pokemon-kaarten-waarde"

  @impl true
  def title(_data), do: "Oude Pokémon-kaarten gevonden: wat zijn ze waard?"

  @impl true
  def description(%{spread: %{median: median, count: count}}) when count > 0 do
    "De kaartpagina noemt de Cardmarket-trend, de winkelprijzen en een oordeel. " <>
      "De helft van de #{Format.number(count)} kaarten bij Nederlandse winkels kost " <>
      "#{Format.price(median)} of minder."
  end

  def description(_no_prices) do
    "Zoek een Pokémon-kaart op in de kaartenlijst: de kaartpagina noemt de " <>
      "Cardmarket-trend, de aanbiedingen van winkels en een oordeel over de prijs."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    market = region.market
    value = Value.guide(market)
    priciest = Priciest.market(market, limit: 100)
    graded = Graded.graded(market, limit: 1)
    bands = bands(market)

    {_rows, _more, list_total} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: nil}, 0, market)

    %{
      today: (value.spread && value.spread.on) || priciest.on,
      spread: value.spread,
      bands: bands,
      band_total: bands |> Enum.map(& &1.count) |> Enum.sum(),
      list_total: list_total,
      top: top(region, market, priciest),
      priced_on: priciest.priced_on,
      graded: graded.graded,
      cards_path: Paths.page_path(region, :cards),
      scanner_path: Paths.page_path(region, :scanner),
      bulk_path: Paths.page_path(region, {:article, :bulk}),
      grading_path: Paths.page_path(region, {:article, :grading}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The card list's own bands and their counts, each linked to the filtered
  # list, so a reader can check the number on the page.
  defp bands(market) do
    market
    |> Bands.all()
    |> Enum.with_index()
    |> Enum.map(fn {band, index} ->
      {_cards, _more, count} =
        Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

      %{
        label: band_label(band),
        path: Paths.cards_in_band(index),
        count: count
      }
    end)
  end

  defp band_label({from, nil}), do: "vanaf " <> Format.band_price(from)

  defp band_label({from, to}) do
    if Decimal.compare(from, Decimal.new("0")) == :eq,
      do: "onder " <> Format.band_price(to),
      else: Format.band_range(from, to)
  end

  # The dearest cards whose cheapest offer is at a Dutch shop: one basis, the
  # shop's item price without delivery.
  defp top(region, market, priciest) do
    priciest.cards
    |> Enum.filter(&(&1.shop != nil and Shops.domestic?(&1.shop, market)))
    |> Enum.take(5)
    |> Enum.map(fn row ->
      %{
        path:
          Paths.localize(
            region,
            Guide.path(row.card, row.set.name, row.set.cardmarket_expansion_id)
          ),
        card: row.card.name,
        set: row.set.name,
        number: row.card.number,
        price: row.price,
        shop: Shops.name(row.shop),
        trend: row.cardmarket
      }
    end)
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      page_section(data),
      identify_section(),
      band_section(data),
      median_section(data),
      top_section(data),
      doing_section(data),
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{spread: %{median: median, count: count}}) when count > 0 do
    "Zoek een kaart op in de kaartenlijst en open hem: de kaartpagina noemt de " <>
      "Cardmarket-trend, de aanbiedingen van winkels en een oordeel. De helft van de " <>
      "#{Format.number(count)} kaarten bij Nederlandse winkels kost " <>
      "#{Format.price(median)} of minder."
  end

  defp lead(%{top: []}) do
    "Zoek een kaart op in de kaartenlijst en open hem: de kaartpagina noemt de " <>
      "Cardmarket-trend, de aanbiedingen van winkels en een oordeel. Vandaag heeft " <>
      "geen enkele winkel die we volgen een losse kaart met een prijs."
  end

  defp lead(_no_prices) do
    "Zoek een kaart op in de kaartenlijst en open hem: de kaartpagina noemt de " <>
      "Cardmarket-trend, de aanbiedingen van winkels en een oordeel over de prijs."
  end

  defp page_section(%{cards_path: cards_path, scanner_path: scanner_path}) do
    [
      {:h2, "Zo lees je de kaartpagina"},
      {:p,
       "Op de " <>
         ArticleText.link("kaartenlijst", cards_path) <>
         " zoek je de kaart op zijn Engelse naam. Weet je de naam niet, dan herkent de " <>
         link_or_text("scanner", scanner_path) <>
         " hem met de camera of vanaf een foto. Open je de kaart, dan staat de " <>
         "Cardmarket-trend er, zonder verzending, voor alle talen en kaartstaten."},
      {:p,
       "Daaronder staat Aanbod van winkels: per winkel de prijs van de kaart zonder " <>
         "verzending en de verzending van die winkel ernaast. De pagina zet de " <>
         "goedkoopste winkelprijs naast de Cardmarket-prijs met verzending naar " <>
         "Nederland en geeft een oordeel: Goede prijs, Normale prijs of Duur. Zonder " <>
         "Cardmarket-prijs staat er Geen Cardmarket-prijs."},
      {:p,
       "Onder Hoe berekenen we dit? staat de regel: een goede prijs ligt minstens 5% " <>
         "onder de Cardmarket-prijs met verzending en onder de prijs zonder verzending, " <>
         "normaal is hooguit 10% boven de prijs met verzending, hoger is duur. Prijzen " <>
         "van Nederlandse winkels zijn zonder verzending, die van buitenlandse winkels " <>
         "incl. verzending naar Nederland."},
      {:p,
       "Onder Cardmarket-prijsgeschiedenis zie je de laatste 90 dagen, maar alleen de " <>
         "dagen dat we de prijs hebben opgeslagen. Met minder dan zeven dagen staat er " <>
         "een zin in plaats van de grafiek; vanaf zeven dagen tekent de pagina de grafiek."}
    ]
  end

  defp identify_section do
    [
      {:h2, "Welke kaart heb je?"},
      {:p,
       "Kijk onderaan de kaart naar het nummer en het setlogo ernaast. Let ook op de " <>
         "taal en op een stempel met 1st Edition: winkels zetten die editie apart in de " <>
         "titel. De kaarten in deze gids zijn Engels; de Cardmarket-trend geldt voor " <>
         "alle talen en kaartstaten."}
    ]
  end

  defp band_section(%{bands: []}), do: []
  defp band_section(%{list_total: 0}), do: []

  defp band_section(%{band_total: 0, list_total: list_total}) do
    [
      {:h2, "Wat kaarten in de kaartenlijst kosten"},
      {:p,
       "De kaartenlijst prijst elke kaart op de Cardmarket-trend, zonder verzending, " <>
         "en groepeert kaarten met een trend in prijsbanden. De lijst telt vandaag " <>
         "#{Format.number(list_total)} kaarten; geen daarvan heeft een trend, dus er " <>
         "zijn geen prijsbanden."}
    ]
  end

  defp band_section(%{bands: bands, band_total: band_total, list_total: list_total}) do
    [
      {:h2, "Wat kaarten in de kaartenlijst kosten"},
      {:p,
       "De kaartenlijst prijst elke kaart op de Cardmarket-trend, zonder verzending, " <>
         "en groepeert kaarten met een trend in prijsbanden. De lijst telt vandaag " <>
         "#{Format.number(list_total)} kaarten, ook die alleen bij een winkel in het " <>
         "buitenland liggen; #{Format.number(band_total)} daarvan hebben een trend en " <>
         "vallen in een band. De link opent de lijst met die band."},
      {:table, ["Prijsband", "Kaarten"],
       bands
       |> Enum.reject(&(&1.count == 0))
       |> Enum.map(fn band ->
         [ArticleText.link(band.label, band.path), Format.number(band.count)]
       end)}
    ]
  end

  defp median_section(%{spread: nil}), do: []
  defp median_section(%{spread: %{count: 0}}), do: []

  defp median_section(%{spread: spread}) do
    [
      {:p,
       "Kijken we naar de goedkoopste aanbieding bij een Nederlandse winkel, dan is " <>
         "de mediaan #{Format.price(spread.median)} over " <>
         "#{Format.number(spread.count)} kaarten. Negen op de tien kaarten kosten " <>
         "#{Format.price(spread.ninetieth)} of minder" <>
         over_sentence(spread) <> "."}
    ]
  end

  defp over_sentence(%{over_count: 0, over: over}),
    do: "; geen enkele kost meer dan " <> Format.whole_price(over)

  defp over_sentence(spread) do
    "; #{Format.number(spread.over_count)} van de #{Format.number(spread.count)} kosten " <>
      "meer dan " <> Format.whole_price(spread.over)
  end

  defp top_section(%{top: []}), do: []

  defp top_section(%{top: top, priced_on: priced_on}) do
    [
      {:h2, "De duurste kaarten met een aanbieding in Nederland"},
      {:p,
       "De lijst rangschikt elke kaart op zijn goedkoopste aanbieding en toont de " <>
         "duurste kaarten waar die aanbieding bij een Nederlandse winkel is. De prijs is " <>
         "zonder verzending. De Cardmarket-trend, zonder verzending, staat ernaast ter " <>
         "vergelijking."},
      {:list, top_items(top)},
      priced_note(priced_on)
    ]
  end

  defp priced_note(%Date{} = date),
    do: {:note, "De Cardmarket-prijzen zijn van " <> Format.date(date) <> "."}

  defp priced_note(_no_date), do: nil

  defp top_items(top) do
    Enum.map(top, fn row ->
      ArticleText.link(row.card, row.path) <>
        ", #{row.set} #{row.number}: #{Format.price(row.price)} bij #{row.shop}" <>
        trend_part(row.trend)
    end)
  end

  defp trend_part(%Decimal{} = trend),
    do: "; Cardmarket-trend, zonder verzending #{Format.price(trend)}"

  defp trend_part(_no_trend), do: "; geen Cardmarket-trend"

  defp doing_section(data) do
    [
      {:h2, "Wat je met een kaart kunt doen"},
      {:p,
       "Wil je verkopen, dan houdt Cardmarket bij een verkoop het geld van de verkoper " <>
         "vast tot de koper de aankomst bevestigt. Voor een partij gewone kaarten is er " <>
         "de pagina over " <>
         link_or_text("bulk", data.bulk_path) <>
         "; voor een dure kaart de pagina over " <>
         link_or_text("kaarten laten graden", data.grading_path) <> "."},
      {:p, graded_sentence(data)}
    ]
  end

  defp graded_sentence(%{graded: 0} = data) do
    "Vandaag staan er geen Engelse gegradeerde aanbiedingen bij de winkels in de " <>
      "lijst. Op de pagina " <>
      link_or_text("Pokémon-kaarten laten graden", data.grading_path) <>
      " staat wat een slab is en wat je op de kaartpagina ziet."
  end

  defp graded_sentence(%{graded: graded} = data) do
    "Vandaag staan er #{Format.number(graded)} Engelse gegradeerde aanbiedingen bij de " <>
      "winkels in de lijst. Op de pagina " <>
      link_or_text("Pokémon-kaarten laten graden", data.grading_path) <>
      " staat wat een slab is en wat je op de kaartpagina ziet."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "De verkoopregel van Cardmarket is gecontroleerd op " <> Format.date(date) <> "."
  end

  defp sources do
    {:sources, [{"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"}]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
