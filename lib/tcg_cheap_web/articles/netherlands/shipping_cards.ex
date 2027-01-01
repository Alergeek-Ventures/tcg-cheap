defmodule TcgCheapWeb.Articles.Netherlands.ShippingCards do
  @moduledoc """
  Nederland: "Verzendkosten van Pokémon-kaarten: zo lees je ze" — wat
  Nederlandse winkels met voorraad aan verzending rekenen, wat de verzending
  naar Nederland bij winkels in het buitenland kost en hoe de kaartpagina de
  verzending in haar oordeel meeweegt. Een winkel die een gratis drempel noemt
  zonder het bedrag eronder zegt dat in haar kolom.

  De bedragen en tellingen komen bij elke render uit
  `TcgCheapWeb.Article.Rows.where_to_buy/2` en
  `TcgCheapWeb.Article.Rows.delivery_abroad/2`, op één basis per bedrag. De
  pagina noemt geen tarievenlijst van een vervoerder en geen enkel feit van
  buiten de gids: elke regel is een bedrag dat een winkel vandaag zelf vraagt.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{Format, Paths, ShopsText}

  # The same two wordings the where-to-buy page passes to the shared layout, so
  # a shop's blank delivery column reads the same on both pages.
  @delivery_text %{delivery_from: "vanaf %{price}", delivery_unknown: "verzendkosten niet bekend"}

  @shops_more "Toon de overige winkels (%{count})"

  @impl true
  def topic, do: :shipping_cards

  @impl true
  def slug, do: "pokemon-kaarten-verzendkosten"

  @impl true
  def title(_data), do: "Verzendkosten van Pokémon-kaarten: zo lees je ze"

  @impl true
  def description(%{domestic: 0}) do
    "Zo lees je op de winkelpagina wat verzending kost en vanaf welk bedrag ze " <>
      "gratis is, ook bij winkels in het buitenland."
  end

  def description(%{delivery_from: %Decimal{} = price}) do
    "Nederlandse winkels met voorraad verzenden vanaf #{Format.price(price)}. " <>
      "Zo lees je de verzendkosten en de gratis drempel."
  end

  def description(_no_data) do
    "Zo lees je de verzendkosten op de winkelpagina: wat Nederlandse winkels " <>
      "rekenen en wat winkels in het buitenland naar Nederland vragen."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region, stock: :any)
    abroad = Rows.delivery_abroad(region)
    directory = ShopDirectory.directory(region.market)
    read = Rows.read_shops(directory.shops, :any)

    %{
      today: rows.today,
      domestic: length(read),
      shipped: Enum.count(read, &(&1.shipping_from != nil)),
      shops: rows.shops,
      delivery_from: rows.delivery_from,
      free_from: rows.free_from,
      abroad_count: abroad.count,
      abroad_total: abroad.count + abroad.unpriced,
      abroad_cheapest: abroad.cheapest,
      uk: uk_shop(directory.abroad),
      shops_path: Paths.page_path(region, :shops)
    }
  end

  defp uk_shop(abroad) do
    case Enum.find(abroad, &(&1.country == "GB")) do
      nil -> nil
      shop -> %{key: shop.key, name: shop.name, delivery: shop.delivery}
    end
  end

  # The home page's cover: a parcel, the page's own subject, never a shop logo.
  @impl true
  def cover(_data), do: %{schematic: %{kind: :parcel, description: ""}}

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:chips, chips(data)},
      domestic_section(data),
      abroad_section(data),
      method_section()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{domestic: 0} = data) do
    "We kennen vandaag geen Nederlandse winkels in de lijst, dus over hun " <>
      "verzendkosten kunnen we je niets zeggen. De " <>
      link_or_text("winkelpagina", data.shops_path) <> " noemt wat er wel is."
  end

  defp lead(data) do
    "Wat verzending kost, staat op de winkelpagina: per winkel het bedrag en de " <>
      "drempel waarboven ze gratis is. Bestel je in het buitenland, dan komt de " <>
      "verzending naar Nederland erbij; de " <>
      link_or_text("winkelpagina", data.shops_path) <> " noemt beide."
  end

  # Only the figures we know: a chip with a missing amount would be a blank.
  defp chips(data) do
    [
      chip(
        "Verzending vanaf",
        price_chip(data.delivery_from),
        "laagste bij Nederlandse winkels met voorraad"
      ),
      chip(
        "Gratis vanaf",
        price_chip(data.free_from),
        "laagste drempel bij Nederlandse winkels met voorraad"
      ),
      chip(
        "Nederlandse winkels",
        data.domestic > 0 && "#{Format.number(data.shipped)} van #{Format.number(data.domestic)}",
        "met een verzendbedrag"
      ),
      chip(
        abroad_label(data.abroad_count),
        count_chip(data.abroad_count),
        "met een verzendbedrag"
      )
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp chip(_label, nil, _caption), do: nil

  defp chip(label, value, caption),
    do: %{label: label, value: value, caption: caption, detail: nil}

  defp price_chip(nil), do: nil
  defp price_chip(%Decimal{} = price), do: Format.price(price)

  defp count_chip(0), do: nil
  defp count_chip(count), do: Format.number(count)

  # The chip's label agrees with the number of shops it heads.
  defp abroad_label(1), do: "Levert aan Nederland"
  defp abroad_label(_count), do: "Leveren aan Nederland"

  defp domestic_section(%{shops: []}), do: []

  defp domestic_section(%{shops: shops}) do
    [
      {:h2, "Nederlandse winkels"},
      {:p,
       "Per winkel de verzendkosten en de drempel voor gratis verzending; hier " <>
         "staan de winkels die vandaag voorraad hebben. De chip hierboven telt alle " <>
         "Nederlandse winkels die we lezen en hoeveel ervan een verzendbedrag noemen."},
      {:shops, Enum.map(shops, &shop_row/1), %{more: @shops_more}}
    ]
  end

  defp shop_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      note: free_note(shop.free_from),
      delivery: Layouts.delivery_price(shop, @delivery_text),
      delivery_known?: shop.delivery_from != nil
    }
  end

  defp free_note(nil), do: nil
  defp free_note(%Decimal{} = free), do: "gratis vanaf " <> Format.price(free)

  defp abroad_section(%{abroad_total: 0}), do: []

  defp abroad_section(%{abroad_cheapest: nil} = data) do
    [
      {:h2, "Uit het buitenland"},
      {:p,
       "Naar Nederland " <>
         abroad_ships(data.abroad_total) <>
         " #{Format.number(data.abroad_total)} " <>
         abroad_shops(data.abroad_total) <>
         "; " <>
         abroad_possessive(data.abroad_total) <> " verzendkosten kennen we niet."}
    ]
  end

  defp abroad_section(data) do
    cheapest = data.abroad_cheapest

    [
      {:h2, "Uit het buitenland"},
      {:p,
       "Naar Nederland " <>
         abroad_ships(data.abroad_total) <>
         " #{Format.number(data.abroad_total)} " <>
         abroad_shops(data.abroad_total) <>
         "; de laagste bekende verzending is " <>
         Format.price(cheapest.delivery) <>
         " bij " <>
         cheapest.name <> free_part(cheapest.free_from) <> import_part(cheapest.key) <> "."},
      uk_paragraph(data.uk, cheapest)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp free_part(nil), do: ""
  defp free_part(%Decimal{} = free), do: ", gratis vanaf " <> Format.price(free)

  defp uk_paragraph(nil, _cheapest), do: nil
  defp uk_paragraph(%{name: name}, %{name: name}), do: nil

  defp uk_paragraph(%{name: name, delivery: delivery} = shop, _cheapest) do
    {:p,
     "#{name} verstuurt uit het Verenigd Koninkrijk" <>
       uk_delivery(delivery) <> import_part(shop.key) <> "."}
  end

  defp import_part(key) do
    case ShopsText.import_note(key) do
      nil -> ""
      note -> ", " <> note
    end
  end

  defp uk_delivery(nil), do: ""

  defp uk_delivery(%{shipping_from: shipping, free_shipping_from: nil}),
    do: " en vraagt " <> Format.price(shipping)

  defp uk_delivery(%{shipping_from: shipping, free_shipping_from: free}),
    do: " en vraagt " <> Format.price(shipping) <> ", gratis vanaf " <> Format.price(free)

  # A counted noun and its verb take the form their number governs.
  defp abroad_shops(1), do: "winkel in het buitenland"
  defp abroad_shops(_count), do: "winkels in het buitenland"

  defp abroad_ships(1), do: "levert"
  defp abroad_ships(_count), do: "leveren"

  defp abroad_possessive(1), do: "zijn"
  defp abroad_possessive(_count), do: "hun"

  defp method_section do
    [
      {:h2, "Zo telt de kaartpagina de verzending"},
      {:p,
       "De kaartpagina vergelijkt de goedkoopste aanbieding met de Cardmarket-prijs: " <>
         "die telt verzending mee waar een Nederlandse winkel de kaart ook verkoopt, " <>
         "anders is het de trend zonder verzending. Een goede prijs ligt minstens 5% " <>
         "onder de Cardmarket-prijs zonder verzending; meer dan 10% boven de prijs " <>
         "waarmee de pagina vergelijkt, is duur. Bij een Nederlandse winkel is de " <>
         "prijs zonder verzending; bij een winkel in het buitenland staat de verzending " <>
         "erbij of zit ze in de prijs."}
    ]
  end

  defp link_or_text(label, path) when is_binary(path),
    do: TcgCheapWeb.ArticleText.link(label, path)

  defp link_or_text(label, _no_path), do: label
end
