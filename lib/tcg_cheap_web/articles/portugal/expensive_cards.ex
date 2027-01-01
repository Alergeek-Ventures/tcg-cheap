defmodule TcgCheapWeb.Articles.Portugal.ExpensiveCards do
  @moduledoc """
  Portugal's "As cartas Pokémon mais caras nos nossos dados": the dearest
  single cards by Cardmarket's trend, the one price of a card, each with the
  cheapest in-stock offer of the market's shops beside it.

  The rows are `TcgCheapWeb.Article.Rows.expensive_cards/2` - the ranking of
  `TcgCheap.Cards.Priciest.trend_market/2` for the region's market, the graded
  and raw offer counts of `TcgCheap.Cards.Graded.graded/2` and the shops of
  `TcgCheap.Sealed.ShopDirectory.directory/1` that sell singles at all - and
  the layout writes them. Where the market's shops stock none of the ranked
  cards, the shelf keeps the trends and says there is no offer beside them.

  The shops behind the tiles are read from the ranking's own rows, not from the
  directory: a Portuguese shop's offer is its item price without delivery, a
  shop abroad's carries the delivery to Portugal when a Portuguese shop also
  stocks the card and leaves it to the card's page otherwise (see
  `TcgCheap.Cards.Guide.compared_query/2`).
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  @description "As cartas Pokémon mais caras desde a era Sword & Shield (novembro de " <>
                 "2019) pela tendência do Cardmarket, com a oferta mais barata em stock."

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "cartas-pokemon-mais-caras"

  @impl true
  def title(_data), do: "As cartas Pokémon mais caras nos nossos dados"

  @impl true
  def description(nil), do: @description

  # A row's price is the trend, never a shop's price, so the answer only gives
  # its figure: a shop offer stays the line under it.
  def description(%{rows: %{basis: :shops, cards: [%{price: %Decimal{} = price} = first | _]}}) do
    clip(
      "A carta mais cara desde a era Sword & Shield (novembro de 2019), pela tendência do " <>
        "Cardmarket, é #{first.name}, por #{Format.price(price)}.",
      "A carta mais cara desde a era Sword & Shield (novembro de 2019), pela tendência do " <>
        "Cardmarket, custa hoje #{Format.price(price)}."
    )
  end

  def description(_no_rows), do: @description

  # A long card name drops out before the rule is broken.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's cards, so it changes daily.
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
        "A carta mais cara desde a era Sword & Shield (novembro de 2019), pela tendência do " <>
          "Cardmarket, é %{name}, da expansão %{set}: %{price}. A oferta mais barata em stock: %{shop}.",
      lead_no_offer:
        "A carta mais cara desde a era Sword & Shield (novembro de 2019), pela tendência do " <>
          "Cardmarket, é %{name}, da expansão %{set}: %{price}. Hoje nenhuma loja a tem em stock.",
      lead_empty: "Hoje nenhuma carta em inglês tem tendência do Cardmarket nos nossos dados.",
      lead_cardmarket:
        "A carta mais cara desde a era Sword & Shield (novembro de 2019), pela tendência do " <>
          "Cardmarket, é %{name}, da expansão %{set}: %{price}. Nenhuma loja que acompanhamos a tem hoje em stock, por isso " <>
          "as cartas ficam sem oferta ao lado.",
      market_unknown: "sem tendência do Cardmarket",
      no_offer: "sem oferta de loja",
      photo_missing: "Sem foto",
      cards_link: "na lista de cartas",
      cards_prices: "Todas as cartas estão %{cards}.",
      dearest: "Preço mais alto",
      singles: "Lojas com cartas individuais",
      singles_caption: singles_caption(rows.shops_total),
      graded: "Ofertas com classificação",
      graded_caption: nil,
      raw: "Ofertas sem classificação",
      raw_caption: nil,
      delivery_domestic:
        "Sob a tendência está a oferta mais barata de uma loja portuguesa, sem portes.",
      delivery_mixed:
        "Sob a tendência está a oferta mais barata em stock; o preço de uma loja " <>
          "portuguesa é sem portes, e a linha de uma estrangeira diz se o envio para " <>
          "Portugal está incluído.",
      delivery_abroad:
        "Sob a tendência está a oferta mais barata em stock; o envio está indicado na " <>
          "página da carta.",
      delivery_included: "com envio",
      delivery_separate: "envio à parte",
      basis_domestic: "sem portes",
      delivery_labeled:
        "Sob a tendência está a oferta mais barata em stock; a linha de uma estrangeira " <>
          "diz se o envio para Portugal está incluído.",
      graded_note:
        "As cartas classificadas ficam fora da lista: %{graded} com classificação, " <>
          "%{raw} sem classificação.",
      read_note: "O preço e a tendência estão explicados em %{link}.",
      read_link: "Como saber quanto vale a tua carta Pokémon",
      reason_heading: "Como a lista é feita",
      reason_base:
        "A lista ordena as cartas em inglês desde a era Sword & Shield (novembro de 2019), " <>
          "de cada nome só a mais cara, pela tendência do Cardmarket, sem portes; " <>
          "numa carta que uma loja tem em stock mostra também a oferta mais barata.",
      reason_one:
        "Das lojas portuguesas que seguimos, só uma tem cartas individuais em " <>
          "stock: %{name}.",
      reason_none:
        "Nenhuma loja portuguesa que seguimos tem cartas individuais em stock; a " <>
          "oferta, quando existe, vem de uma loja estrangeira.",
      reason_many:
        "Das lojas portuguesas que seguimos, %{shops} %{verb} cartas individuais " <>
          "em stock: %{names}.",
      reason_verbs: ["tem", "têm"]
    }
  end

  # Read on from the number of shops with cards in stock above it: "1 loja
  # portuguesa com stock", "2 com stock, de 3 lojas portuguesas".
  defp singles_caption(1), do: "loja portuguesa com stock"
  defp singles_caption(_count), do: "com stock, de %{shops} lojas portuguesas"
end
