defmodule TcgCheapWeb.Articles.Netherlands.ShippingCards do
  @moduledoc """
  Nederland: "Verzendkosten van Pokémon-kaarten: zo lees je ze" — de
  winkelpagina als bron voor verzending: wat Nederlandse winkels rekenen, wat
  winkels in het buitenland naar Nederland vragen, en hoe de kaartpagina de
  verzending bij een prijs telt.

  De bedragen en tellingen komen bij elke render uit
  ShopDirectory.directory/1 en dragen de dag van die read. De gids noemt de
  tarieven van PostNL niet; het enige vaste feit hier is dat het Verenigd
  Koninkrijk de EU op 31 januari 2020 heeft verlaten, met een eigen datum in de
  notitie.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  @impl true
  def topic, do: :shipping_cards

  @impl true
  def slug, do: "pokemon-kaarten-verzendkosten"

  @impl true
  def title(_data), do: "Verzendkosten van Pokémon-kaarten: zo lees je ze"

  @impl true
  def description(%{shops: 0}) do
    "De gids heeft vandaag geen Nederlandse winkel in de lijst. Zo lees je op de " <>
      "winkelpagina wat verzending kost en vanaf welk bedrag ze gratis is."
  end

  def description(%{stocked: [_only], shops: 1}) do
    "De Nederlandse winkel in onze lijst heeft vandaag voorraad. Zo lees je de " <>
      "verzendkosten en de gratis drempel, ook bij winkels in het buitenland."
  end

  def description(%{stocked: [_only], shops: shops}) do
    "Eén van de #{Format.number(shops)} Nederlandse winkels in onze lijst heeft " <>
      "vandaag voorraad. Zo lees je de verzendkosten en de gratis drempel, ook bij " <>
      "winkels in het buitenland."
  end

  def description(%{stocked: [], shops: shops}) do
    "Geen van de #{Format.number(shops)} Nederlandse winkels in onze lijst heeft " <>
      "vandaag voorraad. Zo lees je op de winkelpagina wat verzending kost en " <>
      "wanneer ze gratis is."
  end

  def description(%{stocked: stocked, shops: shops}) do
    "#{Format.number(length(stocked))} van de #{Format.number(shops)} Nederlandse " <>
      "winkels in onze lijst hebben vandaag voorraad. Zo lees je hun verzendkosten " <>
      "en de drempel voor gratis verzending."
  end

  def description(_no_data) do
    "Zo lees je de verzendkosten op de winkelpagina: wat Nederlandse winkels " <>
      "rekenen en wat winkels in het buitenland naar Nederland vragen."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)
    shops = directory.shops
    abroad = directory.abroad
    stocked = Enum.filter(shops, &(&1.sealed.in_stock > 0 or &1.singles.in_stock > 0))
    with_delivery = Enum.filter(abroad, &(&1.delivery != nil))
    cheapest = cheapest_abroad(with_delivery)

    %{
      today: directory.on,
      shops: length(shops),
      shipped: Enum.count(shops, &(&1.shipping_from != nil)),
      free_count: Enum.count(shops, &(&1.free_shipping_from != nil)),
      lowest_ship: lowest(shops, :shipping_from),
      lowest_free: lowest(shops, :free_shipping_from),
      stocked: Enum.map(stocked, &stocked_row/1),
      abroad: length(abroad),
      with_delivery: length(with_delivery),
      cheapest_abroad: cheapest,
      uk: uk_shop(abroad),
      other_countries: other_countries(abroad, cheapest),
      shops_path: Paths.page_path(region, :shops),
      cards_path: Paths.page_path(region, :cards),
      facts_checked_on: @facts_checked_on
    }
  end

  defp lowest(shops, key) do
    shops
    |> Enum.filter(&(&1[key] != nil))
    |> Enum.min_by(&Decimal.to_float(&1[key]), fn -> nil end)
  end

  defp stocked_row(shop) do
    %{
      name: shop.name,
      shipping: shop.shipping_from,
      free: shop.free_shipping_from
    }
  end

  defp cheapest_abroad([]), do: nil

  defp cheapest_abroad(rows) do
    rows
    |> Enum.min_by(&Decimal.to_float(&1.delivery.shipping_from), fn -> nil end)
    |> case do
      nil ->
        nil

      shop ->
        %{
          name: shop.name,
          ship: Format.ships_from(shop.key),
          price: shop.delivery.shipping_from,
          free: shop.delivery.free_shipping_from
        }
    end
  end

  defp uk_shop(abroad) do
    abroad
    |> Enum.filter(&(&1.country == "GB"))
    |> List.first()
    |> case do
      nil -> nil
      shop -> %{name: shop.name, ship: Format.ships_from(shop.key), delivery: shop.delivery}
    end
  end

  defp other_countries(abroad, cheapest) do
    abroad
    |> Enum.reject(&(&1.country == "GB" or (cheapest != nil and &1.name == cheapest.name)))
    |> Enum.map(&Format.ships_from(&1.key))
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&strip_from/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp strip_from("uit " <> country), do: country
  defp strip_from(other), do: other

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Wat de winkelpagina laat zien"},
      {:p, column_text(data)},
      {:h2, "Binnen Nederland"},
      {:p, domestic_text(data)},
      {:h2, "Buitenland"},
      {:p, abroad_text(data)},
      {:h2, "Zo telt de kaartpagina de verzending"},
      {:p, method_text()},
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{shops: 0}) do
    "We kennen vandaag geen Nederlandse winkels in de lijst, dus over hun " <>
      "verzendkosten kunnen we je niets zeggen. De winkelpagina noemt wat er wel is."
  end

  defp lead(%{stocked: []} = data) do
    "Vandaag heeft geen van de #{Format.number(data.shops)} Nederlandse winkels in onze " <>
      "lijst voorraad, dus er is geen artikel om te versturen. De " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " noemt per winkel de verzendkosten en het bedrag waarboven verzending gratis is."
  end

  defp lead(%{stocked: stocked, shops: 1} = data) do
    "Vandaag heeft de Nederlandse winkel in onze lijst voorraad: " <>
      stocked_names(stocked) <>
      ". De " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " noemt per winkel de verzendkosten en het bedrag waarboven verzending gratis is."
  end

  defp lead(%{stocked: stocked} = data) do
    "Vandaag #{stocked_verb(stocked)} #{stocked_count(stocked, data.shops)} " <>
      "Nederlandse #{shop_word(data.shops)} in onze lijst voorraad: " <>
      stocked_names(stocked) <>
      ". De " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " noemt per winkel de verzendkosten en het bedrag waarboven verzending gratis is."
  end

  defp stocked_verb([_only]), do: "heeft"
  defp stocked_verb(_stocked), do: "hebben"

  defp stocked_count([_only], shops), do: "één van de " <> Format.number(shops)

  defp stocked_count(stocked, shops),
    do: "#{Format.number(length(stocked))} van de #{Format.number(shops)}"

  defp shop_word(1), do: "winkel"
  defp shop_word(_shops), do: "winkels"

  defp stocked_names(stocked) do
    stocked
    |> Enum.take(3)
    |> Enum.map(fn row -> "#{row.name} (#{shipping_phrase(row)})" end)
    |> join_names()
  end

  defp shipping_phrase(%{shipping: nil}), do: "noemt geen verzendbedrag"

  defp shipping_phrase(%{shipping: shipping, free: nil}),
    do: "verzendt vanaf #{Format.price(shipping)}"

  defp shipping_phrase(%{shipping: shipping, free: free}),
    do: "verzendt vanaf #{Format.price(shipping)}, gratis vanaf #{Format.price(free)}"

  defp join_names([only]), do: only

  defp join_names(names) do
    [last | rest] = Enum.reverse(names)
    rest |> Enum.reverse() |> Enum.join(", ") |> then(&(&1 <> " en " <> last))
  end

  defp column_text(data) do
    "Op de " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " staat per winkel hoeveel sealed producten en losse kaarten er op voorraad zijn, " <>
      "en wat de verzending kost. Prijzen staan niet in die tabel: per set in het stuk " <>
      "Sets in de winkels op dezelfde pagina, per kaart op de " <>
      link_or_text("kaartenlijst", data.cards_path) <> "."
  end

  defp domestic_text(%{shops: 0}), do: "De lijst heeft vandaag geen Nederlandse winkels."

  defp domestic_text(%{shops: 1} = data) do
    "De Nederlandse winkel in onze lijst " <>
      shipped_single(data) <>
      " " <>
      free_single(data)
  end

  defp domestic_text(data) do
    "Van de #{Format.number(data.shops)} Nederlandse winkels in onze lijst " <>
      shipped_clause(data) <>
      " " <>
      free_clause(data) <>
      " Welke winkel welk bedrag " <>
      "vraagt, staat op de " <> link_or_text("winkelpagina", data.shops_path) <> "."
  end

  defp shipped_single(%{shipped: 0}), do: "noemt geen verzendbedrag."

  defp shipped_single(%{lowest_ship: shop}),
    do: "noemt één verzendbedrag; dat is #{Format.price(shop.shipping_from)}."

  defp free_single(%{free_count: 0}),
    do: "Een bedrag waarboven verzending gratis is, noemt de winkel niet."

  defp free_single(%{lowest_free: shop}),
    do: "Vanaf #{Format.price(shop.free_shipping_from)} is verzending gratis."

  defp shipped_clause(%{shipped: 0}), do: "noemt geen van hen een verzendbedrag."

  defp shipped_clause(%{shipped: 1, lowest_ship: shop}),
    do: "noemt er één een verzendbedrag; dat is #{Format.price(shop.shipping_from)}."

  defp shipped_clause(data) do
    "noemen er #{Format.number(data.shipped)} een verzendbedrag#{lowest_ship_part(data)}."
  end

  defp free_clause(%{free_count: 0}),
    do: "Geen enkele noemt een bedrag waarboven verzending gratis is."

  defp free_clause(%{free_count: 1, lowest_free: shop}) do
    "Eén noemt een bedrag waarboven verzending gratis is; dat is " <>
      "#{Format.price(shop.free_shipping_from)}."
  end

  defp free_clause(data) do
    "#{Format.number(data.free_count)} noemen een bedrag waarboven verzending gratis " <>
      "is#{lowest_free_part(data)}."
  end

  defp lowest_ship_part(%{lowest_ship: nil}), do: ""

  defp lowest_ship_part(%{lowest_ship: shop}),
    do: "; het laagste is #{Format.price(shop.shipping_from)}"

  defp lowest_free_part(%{lowest_free: nil}), do: ""

  defp lowest_free_part(%{lowest_free: shop}),
    do: "; de laagste drempel is #{Format.price(shop.free_shipping_from)}"

  defp abroad_text(%{abroad: 0}), do: "De lijst heeft vandaag geen winkels in het buitenland."

  defp abroad_text(%{with_delivery: 0, abroad: abroad}) do
    "De lijst noemt #{Format.number(abroad)} winkels in het buitenland, maar geen " <>
      "daarvan noemt verzendkosten naar Nederland. Zonder dat bedrag kunnen we hun " <>
      "prijs niet met een Nederlandse prijs vergelijken."
  end

  defp abroad_text(%{cheapest_abroad: nil} = data) do
    "De lijst noemt #{Format.number(data.abroad)} winkels in het buitenland; " <>
      "#{Format.number(data.with_delivery)} daarvan noemen voorwaarden voor levering " <>
      "aan Nederland, maar geen bedrag dat we kunnen tonen."
  end

  defp abroad_text(data) do
    cheapest = data.cheapest_abroad
    uk = if data.uk && data.uk.name != cheapest.name, do: data.uk
    countries = data.other_countries

    reference =
      "De lijst noemt #{Format.number(data.abroad)} winkels in het buitenland; " <>
        delivery_clause(data) <>
        " De laagste zijn #{Format.price(cheapest.price)} bij " <>
        cheapest.name <> shop_from(cheapest) <> free_from(cheapest) <> "."

    [reference, uk_part(uk), countries_part(countries)]
    |> Enum.reject(&(&1 in ["", nil]))
    |> Enum.join(" ")
  end

  defp delivery_clause(%{with_delivery: count, abroad: count}),
    do: "alle noemen verzendkosten naar Nederland."

  defp delivery_clause(%{with_delivery: count}),
    do: "#{Format.number(count)} daarvan noemen verzendkosten naar Nederland."

  defp shop_from(%{ship: nil}), do: ""
  defp shop_from(%{ship: ship}), do: " " <> ship

  defp free_from(%{free: nil}), do: ""
  defp free_from(%{free: free}), do: ", met gratis verzending vanaf #{Format.price(free)}"

  defp uk_part(nil), do: ""

  defp uk_part(%{name: name, ship: nil, delivery: delivery}),
    do: "#{name} zit in het Verenigd Koninkrijk" <> uk_delivery(delivery) <> uk_left_eu()

  defp uk_part(%{name: name, ship: ship, delivery: delivery}) do
    "#{name} zit " <> in_country(ship) <> uk_delivery(delivery) <> uk_left_eu()
  end

  # Sourced from the European Commission page; the note carries the date it was
  # read.
  defp uk_left_eu,
    do: ". Het Verenigd Koninkrijk is sinds 31 januari 2020 geen lid meer van de EU."

  defp in_country("uit " <> country), do: "in " <> country
  defp in_country(other), do: other

  defp uk_delivery(nil), do: ""

  defp uk_delivery(%{shipping_from: shipping, free_shipping_from: nil}),
    do: " en vraagt #{Format.price(shipping)}"

  defp uk_delivery(%{shipping_from: shipping, free_shipping_from: free}),
    do: " en vraagt #{Format.price(shipping)}, gratis vanaf #{Format.price(free)}"

  defp countries_part([]), do: ""

  defp countries_part(countries) do
    "De andere winkels zitten in " <> join_names(countries) <> "."
  end

  defp method_text do
    "De kaartpagina vergelijkt de goedkoopste aanbieding met de Cardmarket-prijs " <>
      "inclusief verzending: daarop baseren winkels hun kaartprijzen. Een goede prijs " <>
      "ligt minstens 5% onder die prijs en onder de Cardmarket-prijs zonder verzending, " <>
      "normaal is hooguit 10% boven de prijs inclusief verzending, hoger is duur. " <>
      "Prijzen van Nederlandse winkels zijn zonder verzending, die van buitenlandse " <>
      "winkels inclusief verzending naar Nederland."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "Dat het Verenigd Koninkrijk de EU op 31 januari 2020 heeft verlaten, is " <>
      "gecontroleerd op " <> Format.date(date) <> "."
  end

  defp sources do
    {:sources,
     [
       {"Europese Commissie: betrekkingen met het Verenigd Koninkrijk",
        "https://commission.europa.eu/strategy-and-policy/relations-united-kingdom_en"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
