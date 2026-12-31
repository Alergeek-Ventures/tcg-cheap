defmodule TcgCheapWeb.Articles.Sweden.WhereToBuy do
  @moduledoc """
  Sweden's "Var kan man köpa Pokémonkort i Sverige?": which Swedish shops
  have Pokémon products or single cards in stock today, what they charge for
  delivery, and which shops abroad deliver to Sweden.

  Every count, name and delivery figure is today's, from the guide's own reads
  in `TcgCheapWeb.Article.Rows.where_to_buy/2`; the layout writes them. A shop
  that states a free-delivery threshold and no rate under it says so in its
  delivery column rather than leaving it blank. Prices in Swedish shops
  exclude delivery; a shop abroad's price includes its delivery to Sweden.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Se vilka svenska butiker som har förseglade Pokémonprodukter i lager i dag, " <>
                 "vad frakten kostar och var du kan köpa löskort."

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "var-kopa-pokemon-kort"

  @impl true
  def title(_data), do: "Var kan man köpa Pokémonkort i Sverige?"

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      })
      when is_binary(shop) do
    clip(
      "#{cheapest_booster(basis)} i dag är #{product}: " <>
        "#{Format.price(price)} #{basis(basis)} hos #{Shops.name(shop)}.",
      "#{cheapest_booster(basis)} i dag är #{product}: " <>
        "#{Format.price(price)} #{basis(basis)}."
    )
  end

  def description(%{rows: %{stocked: 0, domestic: 0}}) do
    "I dag finns det inga svenska butiker på vår lista. På butikssidan finns " <>
      "fraktpriser och gränser för fri frakt."
  end

  def description(%{rows: %{stocked: 0, domestic: 1}}) do
    "Den svenska butiken vi följer har inga förseglade produkter i lager i dag. " <>
      "På butikssidan finns fraktpriser och gränser för fri frakt."
  end

  def description(%{rows: %{stocked: 0, domestic: domestic}}) do
    "Ingen av de #{Format.number(domestic)} svenska butikerna vi följer har " <>
      "förseglade produkter i lager i dag. På butikssidan finns fraktpriser och " <>
      "gränser för fri frakt."
  end

  def description(%{rows: %{stocked: 1, domestic: 1}}) do
    "Den svenska butiken vi följer har förseglade produkter i lager i dag. Se " <>
      "vad den har och vad frakten kostar."
  end

  def description(%{rows: %{stocked: 1, domestic: domestic}}) do
    "En av de #{Format.number(domestic)} svenska butikerna vi följer har " <>
      "förseglade produkter i lager i dag. Se vad den har och vad frakten kostar."
  end

  def description(%{rows: %{stocked: stocked, domestic: domestic}}) do
    "#{Format.number(stocked)} av de #{Format.number(domestic)} svenska " <>
      "butikerna vi följer har förseglade produkter i lager i dag. Se vilka " <>
      "butiker det gäller och vad frakten kostar."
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
  # and the links into them; the counted nouns follow their number, so one
  # shop reads "1 av 1 svensk butik" and one shop abroad delivers, singular.
  defp text(rows) do
    %{
      lead:
        cheapest_booster(rows.cheapest && rows.cheapest.basis) <>
          " i dag är %{product}: %{price} (%{basis}). Här ser du vilka " <>
          "svenska butiker som har förseglade produkter i lager och vad frakten " <>
          "kostar. " <> singles_lead(rows.singles_count),
      lead_none: lead_none(rows.domestic),
      stocked: "Butiker med förseglade produkter i lager",
      stocked_value: "%{stocked} av %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "flest produkter i lager: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Frakt från",
      delivery_caption: "lägsta frakt hos svenska butiker med förseglade produkter i lager",
      free_label: "Fri frakt från",
      free_caption: "lägsta gräns hos svenska butiker med förseglade produkter i lager",
      shops_heading: "Svenska butiker med förseglade produkter i lager",
      shops_empty_heading: "Svenska butiker",
      shops_empty: "Ingen svensk butik vi följer har förseglade produkter i lager i dag.",
      shops_basis: "%{shops}. Beloppet är butikens lägsta fraktpris.",
      singles_heading: "Löskort",
      singles_none:
        "Ingen av de svenska butikerna vi följer har löskort i lager. Om en " <>
          "butik utomlands säljer ett kort ser du priset på kortets sida.",
      singles_one:
        "En svensk butik har löskort i lager: %{name}. På kortets sida ser " <>
          "du priset och, när det är möjligt, vår prisbedömning.",
      singles_many:
        "De här svenska butikerna har löskort i lager: %{names}. På kortets " <>
          "sida ser du priset och, när det är möjligt, vår prisbedömning.",
      abroad_heading: "Butiker utomlands",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis: abroad_basis(rows.abroad),
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      basis_domestic: "utan frakt",
      basis_abroad: "med frakt till Sverige",
      in_stock: "Produkter i lager: %{count}",
      free_from: " · fri frakt från %{price}",
      delivery_from: "från %{price}",
      shops_more: "Visa fler (%{count})",
      delivery_unknown: "fraktpriset saknas"
    }
  end

  # "1 svenska butiker" reads wrong, so with fewer than two shops the sentence
  # names no count.
  defp singles_lead(0), do: "Ingen svensk butik vi följer har löskort i lager."
  defp singles_lead(1), do: "En svensk butik har löskort i lager."

  defp singles_lead(count),
    do: "#{Format.number(count)} svenska butiker har löskort i lager."

  defp lead_none(0),
    do: "I dag har vi inga svenska butiker på vår lista och inget pris på en engelsk booster."

  defp lead_none(1),
    do: "I dag har vi inget pris på en vanlig engelsk booster."

  defp lead_none(_domestic),
    do:
      "I dag har vi inget pris på en vanlig engelsk booster från någon av de " <>
        "%{shops} svenska butiker vi följer."

  defp domestic_shops(1), do: "svensk butik"
  defp domestic_shops(_count), do: "svenska butiker"

  defp abroad_basis(1) do
    "%{count} butik utomlands levererar också till Sverige och anger vad " <>
      "frakten kostar."
  end

  defp abroad_basis(_count) do
    "%{count} butiker utomlands levererar också till Sverige. Butikerna med " <>
      "lägst fraktkostnad står först."
  end

  # A shop's delivery price is unknown not only when it publishes none but also
  # when its currency has no rate to kronor, so the sentence names both.
  defp abroad_none(1) do
    "%{count} butik utomlands levererar också till Sverige. Vi vet inte vad " <>
      "frakten kostar, eller så kan vi inte räkna om den till kronor. Därför är " <>
      "butikens priser inte med i jämförelsen."
  end

  defp abroad_none(_count) do
    "%{count} butiker utomlands levererar också till Sverige. Vi vet inte vad " <>
      "frakten kostar, eller så kan vi inte räkna om den till kronor. Därför är " <>
      "butikernas priser inte med i jämförelsen."
  end

  defp abroad_unpriced(1) do
    "För ytterligare en butik vet vi inte vad frakten kostar, eller så kan vi inte räkna om " <>
      "den till kronor."
  end

  defp abroad_unpriced(_count) do
    "För ytterligare %{count} butiker vet vi inte vad frakten kostar, eller så " <>
      "kan vi inte räkna om den till kronor."
  end

  defp basis(:abroad), do: "med frakt till Sverige"
  defp basis(_domestic), do: "utan frakt"

  # The page prints the lowest Swedish offer whenever a Swedish shop has one;
  # an offer abroad is the lowest with delivery to Sweden.
  defp cheapest_booster(:abroad), do: "Den billigaste boostern från de nyaste seten"

  defp cheapest_booster(_domestic),
    do: "Den billigaste boostern från de nyaste seten i svenska butiker"

  defp cheapest_label(%{basis: :abroad}),
    do: "Billigast bland de nyaste seten, med frakt"

  defp cheapest_label(_offer), do: "Billigast bland de nyaste seten"

  # The shop is a detail: the answer keeps the product and its price.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end
end
