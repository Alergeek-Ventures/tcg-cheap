defmodule TcgCheapWeb.Articles.Sweden.ExpensiveCards do
  @moduledoc """
  Sweden's "De dyraste Pokémonkorten just nu": the dearest ungraded English
  cards by Cardmarket's trend, the card's one price, each with the cheapest
  in-stock offer of the market's shops beside it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. Where the market's shops stock none of the ranked
  cards, the list keeps the trends and says there is no offer beside them.

  The shops behind the tiles are read from the ranking's own rows, not from the
  directory: a foreign shop's offer includes the delivery to the region while a
  home shop's does not (see `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "dyraste-pokemon-korten"

  @impl true
  def title(_data), do: "De dyraste Pokémonkorten just nu"

  @impl true
  def description(_data) do
    "De dyraste ograderade Pokémonkorten sedan Sword & Shield-eran (november 2019) " <>
      "enligt Cardmarkets trend, med butikernas billigaste erbjudande när det finns."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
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
        "Det dyraste ograderade engelska kortet sedan Sword & Shield-eran (november 2019) är " <>
          "enligt Cardmarkets trend %{name} från %{set}: %{price}. Billigaste erbjudandet i lager: %{shop}.",
      lead_no_offer:
        "Det dyraste ograderade engelska kortet sedan Sword & Shield-eran (november 2019) är " <>
          "enligt Cardmarkets trend %{name} från %{set}: %{price}. I dag har ingen av butikerna vi följer det i lager.",
      lead_empty: "I dag finns inga kortpriser att visa.",
      lead_cardmarket:
        "Ingen av butikerna vi följer har något ograderat Pokémonkort i lager, så listan " <>
          "visar bara Cardmarkets trend i kronor.",
      market_unknown: "utan Cardmarket-trend",
      no_offer: "inget butikserbjudande",
      photo_missing: "Ingen bild",
      cards_link: "Kortpriser",
      cards_prices: "Listan med kort och priser finns i %{cards}.",
      dearest: "Högsta trenden",
      singles: "Butiker med löskort",
      singles_caption: singles_caption(rows.shops_total),
      graded: "Graderade erbjudanden",
      graded_caption: nil,
      raw: "Ograderade erbjudanden",
      raw_caption: nil,
      delivery_domestic:
        "Under trenden står det billigaste erbjudandet i lager från en svensk butik, " <>
          "utan frakt.",
      delivery_mixed:
        "Under trenden står det billigaste erbjudandet i lager; hos en svensk butik utan " <>
          "frakt, hos en butik utomlands står det vid priset om frakten till Sverige ingår.",
      delivery_abroad:
        "Under trenden står det billigaste erbjudandet i lager; frakten till Sverige står " <>
          "på kortets sida.",
      delivery_included: "med frakt",
      delivery_separate: "frakt extra",
      basis_domestic: "utan frakt",
      delivery_labeled:
        "Under trenden står det billigaste erbjudandet i lager; hos en butik utomlands " <>
          "står det vid priset om frakten till Sverige ingår.",
      graded_note:
        "Graderade kort finns inte med i listan: antalet erbjudanden är %{graded} " <>
          "graderade och %{raw} ograderade.",
      read_note: "Hur du läser trenden och erbjudandet står i %{link}.",
      read_link: "Vad är ditt Pokémonkort värt?",
      reason_heading: "Så är listan gjord",
      reason_base:
        "Listan rangordnar engelska ograderade kort sedan Sword & Shield-eran (november " <>
          "2019), av varje namn bara det dyraste, efter Cardmarkets trend utan frakt; " <>
          "har en butik kortet i lager står dess billigaste erbjudande under trenden.",
      reason_one: "Bara en av de svenska butikerna vi följer har löskort i lager: %{name}.",
      reason_none:
        "Ingen av de svenska butikerna vi följer har löskort i lager; därför står " <>
          "bara Cardmarkets trend vid korten.",
      reason_many:
        "%{count} av de svenska butikerna vi följer %{verb} löskort i lager: " <>
          "%{names}.",
      reason_verbs: ["har", "har", "har"]
    }
  end

  defp singles_caption(1), do: "i lager av %{shops} svensk butik"
  defp singles_caption(_count), do: "i lager av %{shops} svenska butiker"
end
