defmodule TcgCheapWeb.Articles.UnitedKingdom.ExpensiveCards do
  @moduledoc """
  The United Kingdom: "The most expensive Pokémon cards in the UK" - the dearest
  single cards by Cardmarket's trend, the one price of a card, each with the
  cheapest in-stock offer of the market's shops beside it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. Where the market's shops stock none of the ranked
  cards, the tiles keep the trends and say there is no offer beside them.

  The shops behind the tiles are read from the ranking's own rows, not from the
  directory: a foreign shop's offer includes the delivery to the UK while a
  home shop's does not (see `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "most-expensive-pokemon-cards"

  @impl true
  def title(_data), do: "The most expensive Pokémon cards in the UK"

  @impl true
  def description(nil) do
    "The dearest Pokémon cards since the Sword & Shield era (November 2019) by " <>
      "Cardmarket's trend in pounds, with the cheapest shop offer in stock."
  end

  # The trend is the card's price, so the answer quotes it; the shop offer is
  # the second line and never the answer.
  def description(%{rows: %{cards: [%{price: %Decimal{} = price} = top | _]}}) do
    clip(
      "The dearest card since the Sword & Shield era (November 2019) is #{top.name} at " <>
        "#{Format.price(price)}, its Cardmarket trend. With the cheapest shop offer, if any.",
      "The dearest card since the Sword & Shield era (November 2019) is #{top.name} at " <>
        "#{Format.price(price)}, its Cardmarket trend."
    )
  end

  def description(_no_cards), do: description(nil)

  # The price stays; a longer answer drops the general clause.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: %{cards: []} = rows}), do: Layouts.expensive_cards(rows, text())

  def blocks(%{rows: rows}) do
    [lead | rest] = Layouts.expensive_cards(rows, text())

    [lead, {:p, trend_note()} | rest]
  end

  # The one thing the lead's pounds do not say: they are Cardmarket's trend in
  # euros, converted here at the latest NBP rate, not a price paid in a UK shop.
  defp trend_note do
    "The ranking's prices are Cardmarket's trend in euros, converted to pounds at " <>
      "the latest NBP rate."
  end

  # The page's words: the layout writes the numbers, the shop names and the
  # links into them.
  defp text do
    %{
      lead:
        "The dearest card since the Sword & Shield era (November 2019) by Cardmarket's trend " <>
          "is %{name} (%{set}): %{price}. " <>
          "Cheapest offer in stock: %{shop}.",
      lead_no_offer:
        "The dearest card since the Sword & Shield era (November 2019) by Cardmarket's trend " <>
          "is %{name} (%{set}): %{price}. " <>
          "No shop we check has it in stock today.",
      lead_empty: "No English card in our data has a Cardmarket trend today.",
      lead_cardmarket:
        "The dearest card since the Sword & Shield era (November 2019) by Cardmarket's trend " <>
          "is %{name} (%{set}): %{price}. " <>
          "No shop we check has one in stock, so no shop price is shown.",
      market_unknown: "no Cardmarket trend",
      no_offer: "no shop offer",
      photo_missing: "No image",
      cards_link: "the card list",
      cards_prices: "The whole list is in %{cards}.",
      dearest: "Dearest card",
      singles: "Single-card shops",
      singles_caption: "with singles in stock, out of %{shops} in the UK",
      graded: "Graded",
      graded_caption: "offers in a slab",
      raw: "Raw",
      raw_caption: "offers without a slab",
      delivery_domestic:
        "Under the trend is the cheapest offer from a UK shop, without delivery.",
      delivery_mixed:
        "Under the trend is the cheapest offer in stock; a UK shop's price is without " <>
          "delivery, a shop abroad's line says whether delivery to the UK is included.",
      delivery_abroad:
        "Under the trend is the cheapest offer in stock; the card's page gives the " <>
          "delivery to the UK.",
      delivery_included: "with delivery",
      delivery_separate: "+ delivery",
      basis_domestic: "without delivery",
      delivery_labeled:
        "Under the trend is the cheapest offer in stock; a shop abroad's line says " <>
          "whether delivery to the UK is included.",
      graded_note:
        "Graded cards are not in the ranking: the shops have %{graded} graded offers " <>
          "beside %{raw} raw offers.",
      read_note: "How to read a card's price and trend is in %{link}.",
      read_link: "the guide to a card's value",
      reason_heading: "Why the list is short",
      reason_base:
        "The ranking orders English cards since the Sword & Shield era (November 2019), only " <>
          "the dearest print of each name, by Cardmarket's trend, without delivery; " <>
          "where a shop has the card in stock, its cheapest offer is beside it.",
      reason_one: "One UK shop has single cards in stock: %{name}.",
      reason_none:
        "No UK shop we check has single cards in stock, so the cards carry only " <>
          "Cardmarket's trend.",
      reason_many: "%{count} UK shops %{verb} single cards in stock (%{names}).",
      reason_verbs: ["has", "have", "have"]
    }
  end
end
