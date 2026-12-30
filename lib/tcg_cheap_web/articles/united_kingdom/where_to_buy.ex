defmodule TcgCheapWeb.Articles.UnitedKingdom.WhereToBuy do
  @moduledoc """
  The United Kingdom: "Where to buy Pokémon cards in the UK": which UK shops
  have Pokémon products or single cards in stock today, what they charge for
  delivery, and which shops abroad deliver to the UK.

  Every count, name and delivery figure is today's, from the guide's own reads
  in `TcgCheapWeb.Article.Rows.where_to_buy/2`; the layout writes them. A shop
  that states a free-delivery threshold and no rate under it says so in its
  delivery column rather than leaving it blank. Prices in UK shops exclude
  delivery; a shop abroad's price includes its delivery to the UK. A parcel
  from outside the UK can arrive with import VAT, duty and a courier handling
  fee, as the guide's shops page already says; that sentence is printed only
  while a shop abroad is listed.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Where to buy Pokémon cards in the UK: the UK shops we check, which " <>
                 "have stock today, and each shop's delivery costs and free-delivery " <>
                 "thresholds."

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "where-to-buy-pokemon-cards-uk"

  @impl true
  def title(_data), do: "Where to buy Pokémon cards in the UK"

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      })
      when is_binary(shop) do
    clip(
      "#{cheapest_booster(basis)} today is the #{product}: " <>
        "#{Format.price(price)} #{basis(basis)} at #{Shops.name(shop)}.",
      "#{cheapest_booster(basis)} today is the #{product}: " <>
        "#{Format.price(price)} #{basis(basis)}."
    )
  end

  def description(%{rows: %{stocked: 0, domestic: 0}}) do
    "There is no UK shop on our list today. The shops page has delivery costs " <>
      "and free-delivery thresholds."
  end

  def description(%{rows: %{stocked: 0, domestic: 1}}) do
    "The UK shop on our list has no sealed Pokémon products in stock today. The shops page has " <>
      "delivery costs and free-delivery thresholds."
  end

  def description(%{rows: %{stocked: 0, domestic: domestic}}) do
    "None of the #{Format.number(domestic)} UK shops on our list has sealed products in " <>
      "stock today. The shops page has delivery costs and free-delivery thresholds."
  end

  def description(%{rows: %{stocked: 1, domestic: 1}}) do
    "The UK shop on our list has sealed Pokémon products in stock today. See " <>
      "what it has and what delivery costs."
  end

  def description(%{rows: %{stocked: 1, domestic: domestic}}) do
    "One of the #{Format.number(domestic)} UK shops on our list has sealed " <>
      "products in stock today. See what it has and what delivery costs."
  end

  def description(%{rows: %{stocked: stocked, domestic: domestic}}) do
    "#{Format.number(stocked)} of the #{Format.number(domestic)} UK shops on our " <>
      "list have sealed products in stock today. See which, and what delivery costs."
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
  def blocks(data) do
    Layouts.where_to_buy(data.rows, text(data.rows)) ++ abroad_note(data.rows)
  end

  # A parcel from outside the UK can arrive with import VAT, duty and a courier
  # handling fee: the guide's own words for a shop abroad's parcel, printed
  # only while such a shop is listed, as on the shops page.
  defp abroad_note(%{abroad_total: 0}), do: []

  defp abroad_note(_rows) do
    [
      {:p,
       "A parcel from outside the UK can arrive with import VAT, duty and a " <>
         "courier handling fee."}
    ]
  end

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them; the counted nouns and the verb follow their number,
  # so one shop reads "1 of 1 UK shop" and one shop abroad delivers.
  defp text(rows) do
    %{
      lead:
        cheapest_booster(rows.cheapest && rows.cheapest.basis) <>
          " today is the %{product}: %{price} (%{basis}). Below are the UK " <>
          "shops with sealed products in stock and what they charge for " <>
          "delivery, then the shops with single cards.",
      lead_none: lead_none(rows.domestic),
      stocked: "Shops with sealed stock",
      stocked_value: "%{stocked} of %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "most products in stock: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Delivery from",
      delivery_caption: "lowest at UK shops with sealed products in stock",
      free_label: "Free delivery from",
      free_caption: "lowest threshold at UK shops with sealed products in stock",
      shops_heading: "UK shops with sealed products in stock",
      shops_empty_heading: "UK shops",
      shops_empty: "No UK shop on our list has sealed Pokémon products in stock today.",
      shops_basis: "%{shops}. The amount is the shop's cheapest delivery.",
      singles_heading: "Single cards",
      singles_none:
        "No UK shop on our list has single cards in stock. When a shop abroad " <>
          "sells the card, its page shows that shop's price and delivery.",
      singles_one:
        "One UK shop has single cards in stock: %{name}. Each card's page " <>
          "shows the price and, where we can rate it, whether it is good.",
      singles_many:
        "These UK shops have single cards in stock: %{names}. Each card's " <>
          "page shows the price and, where we can rate it, whether it is good.",
      abroad_heading: "Shops abroad",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis: abroad_basis(rows.abroad),
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      basis_domestic: "without delivery",
      basis_abroad: "with delivery to the UK",
      in_stock: "Products in stock: %{count}",
      free_from: " · free delivery from %{price}",
      delivery_from: "from %{price}",
      shops_more: "Show the other shops (%{count})",
      delivery_unknown: "delivery cost not published"
    }
  end

  # "None of the 1 UK shops" reads wrong, so with fewer than two shops the
  # sentence names no count.
  defp lead_none(0),
    do: "There is no UK shop on our list today, and no price for an English booster."

  defp lead_none(1),
    do: "We found no price for a standard English booster today."

  defp lead_none(_domestic),
    do:
      "None of the %{shops} UK shops on our list has a price for a standard " <>
        "English booster today."

  defp domestic_shops(1), do: "UK shop"
  defp domestic_shops(_count), do: "UK shops"

  defp abroad_basis(1) do
    "%{count} shop abroad also delivers to the UK and says what it costs."
  end

  defp abroad_basis(_count) do
    "%{count} shops abroad also deliver to the UK. The cheapest delivery is first."
  end

  # A shop's delivery price is unknown not only when it publishes none but also
  # when its currency has no rate to pounds, so the sentence names both.
  defp abroad_none(1) do
    "%{count} shop abroad also delivers to the UK. We do not know what it " <>
      "charges for delivery, or cannot convert it to pounds, so we leave its " <>
      "prices out."
  end

  defp abroad_none(_count) do
    "%{count} shops abroad also deliver to the UK. We do not know what they " <>
      "charge for delivery, or cannot convert it to pounds, so we leave their " <>
      "prices out."
  end

  defp abroad_unpriced(1) do
    "For one more shop we do not know the delivery cost, or cannot convert " <>
      "it to pounds."
  end

  defp abroad_unpriced(_count) do
    "For %{count} more shops we do not know the delivery cost, or cannot " <>
      "convert it to pounds."
  end

  defp basis(:abroad), do: "with delivery to the UK"
  defp basis(_domestic), do: "without delivery"

  # The page prints the lowest UK offer whenever a UK shop has one; an offer
  # abroad is the lowest with delivery to the UK.
  defp cheapest_booster(:abroad), do: "The cheapest booster from the newest sets"
  defp cheapest_booster(_domestic), do: "The cheapest booster from the newest sets in UK shops"

  defp cheapest_label(%{basis: :abroad}),
    do: "Cheapest booster from the newest sets, with delivery"

  defp cheapest_label(_offer), do: "Cheapest booster from the newest sets"

  # The shop is a detail: the answer keeps the product and its price.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end
end
