defmodule TcgCheapWeb.Articles.Portugal.BoosterPrices do
  @moduledoc """
  Portugal's "Quanto custa um booster Pokémon?": the cheapest booster in stock
  for the market, the newest set's booster, Booster Bundle, Elite Trainer Box
  and Booster Box, one bar per expansion, and what each kind of box holds.

  Every figure is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. A domestic offer leads when one exists,
  otherwise the cheapest offer from a shop abroad with its delivery to
  Portugal included, as the product page prices it.

  The page carries no third-party claim: the prices, the shops and the set
  names all come from the guide's own read.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.BoosterGuide
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "quanto-custa-um-booster-pokemon"

  @impl true
  def title(_data), do: "Quanto custa um booster Pokémon?"

  @impl true
  def description(nil) do
    "Quanto custa um booster Pokémon em Portugal: a oferta mais baixa por " <>
      "expansão e o preço de cada formato da expansão mais recente."
  end

  def description(%{rows: %{cheapest: %{basis: :domestic, set: set, price: price}}}) do
    clip(
      "O booster mais barato das expansões recentes numa loja portuguesa é hoje o de #{set}: " <>
        "#{Format.price(price)} sem portes. Preços por expansão e por formato.",
      "O booster mais barato das expansões recentes numa loja portuguesa é hoje o de #{set}: " <>
        "#{Format.price(price)} sem portes."
    )
  end

  def description(%{rows: %{cheapest: %{set: set, price: price}}}) do
    clip(
      "O booster mais barato das expansões recentes para Portugal é hoje o de #{set}: " <>
        "#{Format.price(price)} com o envio. Preços por expansão e por formato.",
      "O booster mais barato das expansões recentes para Portugal é hoje o de #{set}: " <>
        "#{Format.price(price)} com o envio."
    )
  end

  def description(_no_offers) do
    "Quanto custa um booster Pokémon em Portugal: a oferta mais baixa por " <>
      "expansão e o preço de cada formato da expansão mais recente."
  end

  # The set and the price stay; a longer answer drops the general clause.
  defp clip(full, shorter) do
    if String.length(full) <= @description_limit, do: full, else: shorter
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's stock, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes, or no price when the market has none.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest)}

  @impl true
  def data(region, _now) do
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      rows: rows,
      cheapest: BoosterGuide.guide(region.market).cheapest
    }
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.booster_prices(rows, text(rows))

  # The page's words: the layout writes the sets, the prices and the shop
  # names into them.
  defp cheapest_label(%{basis: :abroad}),
    do: "Booster mais barato das expansões recentes, com envio"

  defp cheapest_label(_offer), do: "Booster mais barato das expansões recentes"

  defp text(rows) do
    %{
      lead:
        "O booster mais barato das expansões mais recentes que acompanhamos, hoje em " <>
          "loja portuguesa: %{set}, %{price} sem portes em %{shop}.",
      lead_both:
        "O booster mais barato das expansões mais recentes que acompanhamos, hoje em " <>
          "loja portuguesa: %{set}, %{price} sem portes em %{shop}. No estrangeiro, o " <>
          "mais barato com o envio para Portugal é %{abroad_set}, por %{abroad_price} " <>
          "em %{abroad_shop}.",
      lead_abroad:
        "O booster mais barato das expansões mais recentes com o envio para Portugal " <>
          "é hoje o %{set}: numa loja estrangeira fica a %{price} em %{shop}.",
      lead_none:
        "Hoje não há boosters em inglês em stock para Portugal. Os preços voltam quando as lojas tiverem stock.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "Preços das expansões mais recentes",
      sets_basis:
        "Preços em stock: loja portuguesa sem portes, loja estrangeira com o envio " <>
          "para Portugal incluído. Uma pré-venda não conta como stock.",
      sets_abroad: "Só do estrangeiro, com envio para Portugal",
      kinds_heading: "O que vem na caixa",
      kind_booster: "Uma saqueta com cartas de uma expansão.",
      kind_bundle: "Boosters numa caixa de cartão, sem extras.",
      kind_etb: "Boosters e acessórios de jogo; o que exatamente, diz a página do produto.",
      basis_domestic: "sem portes",
      basis_abroad: "com envio para Portugal",
      in_stock: "%{count} com stock em Portugal",
      in_stock_abroad: "%{count} com stock"
    }
  end
end
