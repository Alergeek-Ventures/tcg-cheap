defmodule TcgCheapWeb.Articles.UnitedKingdom.BoosterPrices do
  @moduledoc """
  The United Kingdom: "How much does a Pokémon booster cost?" - today's
  cheapest loose booster, the newest set's Booster Bundle, Elite Trainer Box
  and Booster Box, one bar a set, and what each kind of box holds.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. A UK shop's price is its item price:
  delivery and the free-delivery threshold stand on the shops page and are
  never added here. A shop abroad's price includes its delivery to the UK,
  and the page says so where it prints one.

  The layout's lead and the table's basis name the scope of "the cheapest":
  the sets whose booster a shop we check has in stock, as many as the read
  returns. The page names no count it did not read.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format
  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "how-much-does-a-pokemon-booster-cost"

  @impl true
  def title(_data), do: "How much does a Pokémon booster cost?"

  @impl true
  def description(nil) do
    "What a Pokémon booster costs in the UK today: the cheapest loose booster of each " <>
      "set, and the newest set's Booster Bundle, Elite Trainer Box and Booster Box."
  end

  def description(%{rows: %{cheapest: %{basis: :domestic} = offer}}) do
    clip(
      "The cheapest loose booster of the newest sets we price is " <>
        "#{Format.price(offer.price)} at #{Shops.name(offer.shop)}, without delivery. " <>
        "Every set's price is on the page.",
      "The cheapest loose booster of the newest sets we price is " <>
        "#{Format.price(offer.price)}, without delivery."
    )
  end

  def description(%{rows: %{cheapest: %{basis: :abroad} = offer, sets: sets}}) do
    clip(
      "The cheapest loose booster of #{set_scope(sets)} is #{Format.price(offer.price)} " <>
        "at #{Shops.name(offer.shop)}, from abroad with delivery to the UK. Every " <>
        "set's price is on the page.",
      "The cheapest loose booster of #{set_scope(sets)} is #{Format.price(offer.price)}, " <>
        "from abroad with delivery to the UK."
    )
  end

  def description(_no_offers) do
    "What a Pokémon booster costs in the UK today: the cheapest loose booster of each " <>
      "set, and the newest set's Booster Bundle, Elite Trainer Box and Booster Box."
  end

  # The price stays; a longer answer drops the shop and the general clause.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  # The sets the read prices: the newest whose booster a shop we check has in
  # stock, as many as the read returns. The count is the table's, never typed.
  defp set_scope([_one]), do: "the newest set with a booster in stock"
  defp set_scope(sets), do: "the #{Format.number(length(sets))} newest sets we price"

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet, from the same read the page makes.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cheapest: page.cheapest
    }
  end

  @impl true
  def blocks(data) do
    Layouts.booster_prices(data.rows, text(data.rows), method_note())
  end

  # The page's words: the layout writes the numbers, the shop names and the
  # links into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Cheapest of the newest sets, with delivery"

  defp cheapest_label(_offer), do: "Cheapest booster of the newest sets"

  defp text(rows) do
    %{
      lead:
        "The cheapest booster of the newest sets we price in a UK shop today: " <>
          "%{set} Booster, %{price} at %{shop}, without delivery.",
      lead_abroad:
        "No UK shop we check has a loose booster of the newest sets in stock today; " <>
          "the cheapest from abroad, with delivery to the UK, is the %{set} Booster: " <>
          "%{price} at %{shop}.",
      lead_both:
        "The cheapest booster of the newest sets we price in a UK shop today: " <>
          "%{set} Booster, %{price} at %{shop}, without delivery. From abroad, with " <>
          "delivery to the UK: %{abroad_set} Booster, %{abroad_price} at " <>
          "%{abroad_shop}.",
      lead_none:
        "No shop we check has a loose booster in stock today. When stock returns, the " <>
          "price is here.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "What a loose booster costs per set",
      sets_basis:
        "One loose booster of each set: a UK shop's lowest price without delivery, or " <>
          "a shop abroad's with delivery to the UK. Each bar names the shop it prices.",
      sets_abroad: "From abroad only, with delivery to the UK",
      kinds_heading: "What each box holds",
      kind_booster: "A pack of cards from one set.",
      kind_bundle: "Boosters in a cardboard box, with no extras.",
      kind_etb: "Boosters and game bits; the product page says exactly what.",
      basis_domestic: "without delivery",
      basis_abroad: "with delivery to the UK",
      in_stock: "UK shops with it in stock: %{n}",
      in_stock_abroad: "%{count} in stock"
    }
  end

  # The one method line the figures need: a daily read, and the delivery a shop
  # publishes, which the page never adds to its price.
  defp method_note do
    [
      {:note,
       "Prices and stock are checked once a day on each shop's site; delivery terms " <>
         "are recorded by hand."}
    ]
  end
end
