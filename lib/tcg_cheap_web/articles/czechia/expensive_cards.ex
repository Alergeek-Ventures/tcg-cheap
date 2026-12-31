defmodule TcgCheapWeb.Articles.Czechia.ExpensiveCards do
  @moduledoc """
  Czechia's "Nejdražší Pokémon karty": the dearest single cards by Cardmarket's
  trend, the one price of a card, each with the cheapest in-stock offer of the
  market's shops beside it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. Where the market's shops stock none of the ranked
  cards, the shelf keeps the trends and says there is no offer beside them.

  The shops behind the tiles are read from the ranking's own rows, not from the
  directory: a foreign shop's offer includes the delivery to the region while a
  home shop's does not (see `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "nejdrazsi-pokemon-karty"

  @impl true
  def title(_data), do: "Nejdražší Pokémon karty v našich datech"

  # The rule every description must keep.
  @description_limit 160

  @description "Nejdražší Pokémon karty od éry Sword & Shield (listopad 2019) podle " <>
                 "trendu Cardmarketu: ceny, sety a obchody, které je mají skladem."

  @impl true
  def description(nil), do: @description

  # A row's price is the Cardmarket trend, the card's one price, on every
  # basis: a shop offer sits beside it and is no part of it.
  def description(%{rows: %{cards: [%{price: %Decimal{} = price} = first | _]}}) do
    full =
      "Nejdražší karta od éry Sword & Shield (listopad 2019) je podle trendu Cardmarketu " <>
        "#{first.name} za #{Format.price(price)}. Žebříček karet s cenami a sety."

    if String.length(full) <= @description_limit, do: full, else: @description
  end

  def description(_no_cards), do: @description

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.expensive_cards(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.expensive_cards(rows, text(rows))

  # The page's words: the layout writes the numbers, the shop names and the
  # links into them.
  defp text(rows) do
    %{
      lead:
        "Nejdražší karta od éry Sword & Shield (listopad 2019) je podle trendu Cardmarketu " <>
          "%{name} ze setu %{set}: %{price}. " <>
          "Nejlevnější nabídka skladem: %{shop}.",
      lead_no_offer:
        "Nejdražší karta od éry Sword & Shield (listopad 2019) je podle trendu Cardmarketu " <>
          "%{name} ze setu %{set}: %{price}. " <>
          "Dnes ji nemá skladem žádný sledovaný obchod.",
      lead_empty: "Dnes nemá v našich datech trend žádná anglická karta.",
      lead_cardmarket:
        "Nejdražší karta od éry Sword & Shield (listopad 2019) je podle trendu Cardmarketu " <>
          "%{name} ze setu %{set}: %{price}. " <>
          "Žádný sledovaný obchod ji dnes nemá skladem, proto u karet není nabídka.",
      market_unknown: "bez trendu Cardmarket",
      no_offer: "žádná nabídka obchodu",
      photo_missing: "Bez fotky",
      cards_link: "na stránce karet",
      cards_prices: "Seznam karet %{cards}.",
      dearest: "Nejvyšší cena",
      singles: "Obchody s kusovkami",
      singles_caption: singles_caption(rows.shops_total),
      graded: "Nabídky gradovaných karet",
      graded_caption: nil,
      raw: "Nabídky negradovaných karet",
      raw_caption: nil,
      delivery_domestic: "Pod trendem je nejlevnější nabídka českého obchodu, bez dopravy.",
      delivery_mixed:
        "Pod trendem je nejlevnější nabídka skladem; u českého obchodu bez dopravy, " <>
          "u zahraničního říká řádek, jestli je doprava do Česka v ceně.",
      delivery_abroad:
        "Pod trendem je nejlevnější nabídka skladem; dopravu do Česka uvádí stránka karty.",
      delivery_included: "s dopravou",
      delivery_separate: "+ doprava",
      basis_domestic: "bez dopravy",
      delivery_labeled:
        "Pod trendem je nejlevnější nabídka skladem; u zahraničního obchodu říká " <>
          "řádek, jestli je doprava do Česka v ceně.",
      graded_note:
        "Gradované karty v tabulce nejsou: nabídek gradovaných karet je ve skladech " <>
          "%{graded}, negradovaných %{raw}.",
      read_note: "Jak cenu včetně trendu číst, popisuje %{link}.",
      read_link: "článek o zjištění ceny",
      reason_heading: "Jak je žebříček sestavený",
      reason_base:
        "Žebříček řadí anglické karty od éry Sword & Shield (listopad 2019), od každého " <>
          "jména jen nejdražší, podle trendu Cardmarketu bez dopravy; " <>
          "u karty, kterou obchod má skladem, uvádí i jeho nejlevnější nabídku.",
      reason_one: "Kusové karty z českých obchodů má skladem jediný obchod, %{name}.",
      reason_none:
        "V našich datech nemá kusové karty skladem žádný český obchod; u karet je proto jen " <>
          "trend Cardmarketu.",
      reason_many: "Z českých obchodů %{verb} kusové karty skladem %{shops} (%{names}).",
      reason_verbs: ["má", "mají", "má"]
    }
  end

  defp singles_caption(1), do: "skladem z %{shops} českého obchodu"
  defp singles_caption(_count), do: "skladem z %{shops} českých obchodů"
end
