defmodule TcgCheapWeb.Articles.Netherlands.WhereToBuy do
  @moduledoc """
  The Netherlands' "Waar kun je Pokémon-kaarten kopen in Nederland?": which
  Dutch shops have Pokémon products or single cards in stock today, what they
  charge for delivery, and which shops abroad deliver to the Netherlands.

  Every count, name and delivery figure is today's, from the guide's own reads
  in `TcgCheapWeb.Article.Rows.where_to_buy/2`; the layout writes them. A shop
  that states a free-delivery threshold and no rate under it says so in its
  delivery column rather than leaving it blank. The EU return rule lives on the
  second-hand article, which is where a buyer meets it, not here.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Waar je Pokémon-kaarten koopt: de Nederlandse winkels in onze lijst, hun " <>
                 "verzendkosten en voorraad."

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "waar-pokemon-kaarten-kopen"

  @impl true
  def title(_data), do: "Waar kun je Pokémon-kaarten kopen in Nederland?"

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      })
      when is_binary(shop) do
    clip(
      "De goedkoopste booster van de nieuwste sets #{price_place(basis)} is vandaag #{product}: " <>
        "#{Format.price(price)} #{basis(basis)} bij #{Shops.name(shop)}.",
      "De goedkoopste booster van de nieuwste sets #{price_place(basis)} is vandaag #{product}: " <>
        "#{Format.price(price)}."
    )
  end

  def description(%{rows: %{stocked: 0, domestic: 0}}) do
    "Onze lijst heeft vandaag geen Nederlandse winkel. Bekijk de winkelpagina met " <>
      "verzendkosten en gratis drempels."
  end

  def description(%{rows: %{stocked: 0, domestic: 1}}) do
    "De Nederlandse winkel in onze lijst heeft vandaag geen voorraad. Bekijk de " <>
      "winkelpagina met verzendkosten en gratis drempels."
  end

  def description(%{rows: %{stocked: 0, domestic: domestic}}) do
    "Geen van de #{Format.number(domestic)} Nederlandse winkels in onze lijst heeft " <>
      "vandaag voorraad. Bekijk de winkelpagina met verzendkosten en gratis drempels."
  end

  def description(%{rows: %{stocked: 1, domestic: 1}}) do
    "De Nederlandse winkel in onze lijst heeft vandaag voorraad. Bekijk de " <>
      "verzendkosten en de voorraad."
  end

  def description(%{rows: %{stocked: 1, domestic: domestic}}) do
    "Eén van de #{Format.number(domestic)} Nederlandse winkels in onze lijst heeft " <>
      "vandaag voorraad. Bekijk de verzendkosten en de voorraad."
  end

  def description(%{rows: %{stocked: stocked, domestic: domestic}}) do
    "#{Format.number(stocked)} van de #{Format.number(domestic)} Nederlandse winkels in " <>
      "onze lijst hebben vandaag voorraad. Bekijk hun verzendkosten en voorraad."
  end

  def description(_no_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(data), do: Layouts.where_to_buy(data.rows, text(data.rows))

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them; the counted nouns and the verb follow their number,
  # so one shop reads "1 van 1 Nederlandse winkel" and one shop abroad "levert
  # ook 1 winkel in het buitenland".
  defp text(rows) do
    %{
      lead:
        "De goedkoopste booster van de nieuwste sets " <>
          price_place(rows.cheapest && rows.cheapest.basis) <>
          " is vandaag %{product}: %{price} (%{basis}). Hieronder de Nederlandse winkels " <>
          "met sealed producten of losse kaarten en hun verzendkosten.",
      lead_none:
        "Vandaag heeft geen Nederlandse winkel in onze lijst een Engelse booster op voorraad.",
      stocked: "Winkels met sealed op voorraad",
      stocked_value: "%{stocked} van %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "de meeste producten: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Verzending vanaf",
      delivery_caption: "laagste bij Nederlandse winkels met sealed op voorraad",
      free_label: "Gratis vanaf",
      free_caption: "laagste drempel bij Nederlandse winkels met sealed op voorraad",
      shops_heading: "Nederlandse winkels met voorraad",
      shops_empty_heading: "Nederlandse winkels",
      shops_empty:
        "Vandaag heeft geen Nederlandse winkel in onze lijst Pokémon-producten op voorraad.",
      shops_basis:
        "%{shops}, gesorteerd op aantal producten op voorraad; het bedrag is de " <>
          "laagste verzendkosten die de winkel noemt.",
      singles_heading: "Losse kaarten",
      singles_none: "In onze gegevens heeft geen Nederlandse winkel losse kaarten op voorraad.",
      singles_one:
        "Losse kaarten heeft één Nederlandse winkel op voorraad, %{name}; prijs " <>
          "en oordeel staan op de kaartpagina.",
      singles_many:
        "Losse kaarten hebben deze Nederlandse winkels op voorraad: %{names}. " <>
          "Prijs en oordeel staan op de kaartpagina.",
      abroad_heading: "Winkels in het buitenland",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis:
        "Naar Nederland " <>
          abroad_ships(rows.abroad) <>
          " ook %{count} " <>
          abroad_shops(rows.abroad) <> " met bekende verzendkosten; hieronder van laag naar hoog.",
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "btw en invoerrechten inbegrepen tot € 150"},
      basis_domestic: "zonder verzending",
      basis_abroad: "met verzending naar Nederland",
      in_stock: "Producten op voorraad: %{count}",
      free_from: " · gratis vanaf %{price}",
      delivery_from: "vanaf %{price}",
      shops_more: "Toon de overige winkels (%{count})",
      delivery_unknown: "verzendkosten niet bekend"
    }
  end

  # A counted noun and its verb take the form their number governs: one Dutch
  # shop, one shop abroad, and the verb agrees with the counted subject.
  defp domestic_shops(1), do: "Nederlandse winkel"
  defp domestic_shops(_count), do: "Nederlandse winkels"

  defp abroad_shops(1), do: "winkel in het buitenland"
  defp abroad_shops(_count), do: "winkels in het buitenland"

  defp abroad_ships(1), do: "levert"
  defp abroad_ships(_count), do: "leveren"

  defp abroad_possessive(1), do: "zijn"
  defp abroad_possessive(_count), do: "hun"

  # A shop's delivery price is unknown not only when it publishes none but also
  # when its currency has no rate to euro, so the sentence names both.
  defp abroad_none(count) do
    "Naar Nederland " <>
      abroad_ships(count) <>
      " ook %{count} " <>
      abroad_shops(count) <>
      "; " <>
      abroad_possessive(count) <>
      " verzendkosten kennen we niet of kunnen we niet naar euro omrekenen, dus " <>
      abroad_possessive(count) <> " prijzen tellen niet mee."
  end

  defp abroad_unpriced(1) do
    "Bij één andere winkel kennen we het verzendbedrag niet of kunnen we het niet naar " <>
      "euro omrekenen."
  end

  defp abroad_unpriced(_count),
    do:
      "Bij %{count} andere winkels kennen we het verzendbedrag niet of kunnen we het " <>
        "niet naar euro omrekenen."

  defp basis(:abroad), do: "met verzending naar Nederland"
  defp basis(_domestic), do: "zonder verzending"

  # The page prints the lowest Dutch offer whenever a Dutch shop has one; an
  # offer abroad is the lowest with delivery to the Netherlands.
  defp price_place(:abroad), do: "met verzending naar Nederland"
  defp price_place(_domestic), do: "in Nederlandse winkels"

  defp cheapest_label(%{basis: :abroad}), do: "Laagste prijs van de nieuwste sets, met verzending"
  defp cheapest_label(_offer), do: "Laagste prijs van de nieuwste sets"

  # The shop is a detail: the answer keeps the product and its price.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end
end
