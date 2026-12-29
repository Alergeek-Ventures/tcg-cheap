defmodule TcgCheapWeb.Articles.Portugal.CardValue do
  @moduledoc """
  Portugal's "Como saber quanto vale a tua carta Pokémon": where a reader finds
  a card and what its page prints - the Cardmarket trend, the one price of a
  card, the cheapest in-stock shop offer and the price verdict - and how
  today's shop offers spread across the English cards in stock for the market.

  Every figure comes from the guide's market-aware read,
  `TcgCheap.Cards.Value.guide/1`, for the region's market, in the rows
  `TcgCheapWeb.Article.Rows.card_value/1` builds; the layout writes them. The
  spread counts each card at its cheapest in-stock shop offer, which the page
  names as the shop's price; the example tiles print those same offers.

  An abroad basis has no examples in the value read, so the rows take the
  dearest-cards ranking's cards there; where the ranking has no offer to price
  either, they take the spread's own cards at those offers.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}

  @description "O preço de uma carta é a tendência do Cardmarket, sem portes; na página " <>
                 "da carta vês a oferta mais barata da versão normal, se houver stock, e a avaliação do preço."

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "quanto-vale-a-tua-carta-pokemon"

  @impl true
  def title(_data), do: "Como saber quanto vale a tua carta Pokémon"

  @impl true
  def description(_data), do: @description

  # The spread's own day; the page reads today's prices, so it changes daily.
  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's cards, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region, examples: :rule)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.card_value(rows, text(rows))

  # The page's words: the layout writes the prices, the counts and the links
  # into them.
  defp text(rows) do
    %{
      lead: lead(),
      lead_empty:
        "Hoje não há preços de cartas individuais para Portugal. Os preços voltam quando as lojas tiverem stock.",
      lead_cardmarket:
        "Hoje não há cartas individuais em stock nas lojas que acompanhamos para Portugal, " <>
          "por isso a página de cada carta mostra só a tendência do Cardmarket, em euros e " <>
          "sem portes.",
      cards_link: "na lista de cartas",
      cards_trends: "As cartas com a tendência do Cardmarket estão %{cards}.",
      cards_prices: "As cartas com preços estão %{cards}.",
      median: "Mediana",
      median_caption: "metade de %{cards}",
      ninetieth: "Nove em cada dez",
      ninetieth_caption: "custam isto ou menos",
      dearest_max: "A mais cara",
      max_caption: "entre as cartas em stock",
      over_detail: "%{cards} acima de %{price}",
      count: "Cartas em stock",
      count_caption: "cartas em inglês",
      where_shops: "à venda em lojas portuguesas",
      where_abroad: "à venda em lojas estrangeiras",
      prices_heading: "Quanto custam as cartas",
      prices_basis:
        "Os preços mais baixos em stock de %{count} cartas em inglês %{where}; é o preço " <>
          "da loja, não uma avaliação da tua carta.",
      band_from: "desde %{price}",
      band_to: "até %{price}",
      examples_heading: "Exemplos de cartas",
      market_unknown: "sem tendência do Cardmarket",
      no_offer: "sem oferta de loja",
      delivery_included: "com envio para Portugal",
      delivery_separate: "envio na página da carta",
      basis_domestic: "sem portes",
      read_heading: "Como ler o preço na página da carta",
      read_shops:
        "No topo está a oferta mais barata da versão normal, se houver stock, e a avaliação do preço; o preço de " <>
          "uma loja portuguesa é sem portes, e a oferta de uma loja estrangeira é com " <>
          "envio quando a carta também é vendida por uma loja portuguesa, e sem envio " <>
          "quando não é. A referência do Cardmarket é com envio quando a carta também é " <>
          "vendida por uma loja portuguesa; quando só as lojas estrangeiras a têm, é sem " <>
          "envio.",
      read_abroad:
        "No topo está a oferta mais barata da versão normal numa loja estrangeira, se houver stock, e a " <>
          "avaliação do preço. Nos nossos dados, a carta só se vende em lojas " <>
          "estrangeiras, por isso o preço da oferta e a referência do Cardmarket são sem " <>
          "envio; o envio paga-se à parte.",
      good_price: good_price(rows.basis),
      scanner: "Também podes ler a carta com o %{link}.",
      scanner_link: "leitor pela câmara",
      where: "Os portes e as cartas individuais estão %{link}.",
      where_link: "no guia de compras"
    }
  end

  # The card's price is the trend, so the lead names it first; the shop's
  # asking price for one copy is the offer the tiles and the bars print. How a
  # card's page reads the two is the read section's own words.
  defp lead do
    "O preço de uma carta é a tendência do Cardmarket, em euros e sem portes; o " <>
      "que uma loja pede por um exemplar é a oferta dela. Quando nenhuma a tem, " <>
      "fica só a tendência."
  end

  defp good_price(:shops) do
    "Um bom preço fica pelo menos 5 % abaixo da referência do Cardmarket; quando a " <>
      "carta também é vendida por uma loja portuguesa, fica ainda pelo menos 5 % abaixo " <>
      "do preço da carta sem envio. Padrões especiais, primeiras " <>
      "edições, cartas anteriores à era Sword & Shield e cartas sem preço do Cardmarket não têm avaliação de preço."
  end

  defp good_price(_abroad) do
    "Um bom preço fica pelo menos 5 % abaixo do preço do Cardmarket, que é sem " <>
      "envio, tal como o preço da oferta. Padrões especiais, " <>
      "primeiras edições, cartas anteriores à era Sword & Shield e cartas sem preço do Cardmarket não têm avaliação de preço."
  end
end
