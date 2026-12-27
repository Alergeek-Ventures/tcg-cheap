defmodule TcgCheapWeb.Articles.Portugal.WhereToBuy do
  @moduledoc """
  Portugal's "Onde comprar cartas Pokémon em Portugal": the shops the guide
  reads for the Portuguese market, which of them have Pokémon products in
  stock today, what they charge for delivery, and where single cards come
  from.

  Every row is today's, from the guide's own reads for the region's market, in
  `TcgCheapWeb.Article.Rows.where_to_buy/2`: the products a reader came to buy,
  the shops at home with their delivery, and the shops abroad that deliver to
  Portugal. Nothing comes from a shop's marketing page or a price list. A shop
  that publishes a free-delivery threshold and no rate says the rate is
  unknown, rather than leaving the column blank (PRODUCT.md).

  One hand-checked section follows the layout: what a parcel from outside the
  EU costs, with the acts and the postal operator's page it comes from. It is
  printed only while a shop that ships from outside the EU is listed, and it
  is dated separately from the day's prices.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  # The customs amounts were checked here; they do not change with today's
  # prices, so the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  # A shop sending from outside these countries makes a parcel cross customs.
  @eu_countries ~w(AT BE BG CY CZ DE DK EE ES FI FR GR HR HU IE IT LT LU LV MT NL PL PT RO SE SI SK)

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "onde-comprar-cartas-pokemon-portugal"

  @impl true
  def title(_data), do: "Onde comprar cartas Pokémon em Portugal"

  @impl true
  def description(_data) do
    "As lojas onde comprar cartas Pokémon em Portugal: as portuguesas e as " <>
      "estrangeiras que enviam para cá, com os portes e o envio grátis de cada uma."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The build calls this without data; the page is dated by the shops read.
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)
    directory = ShopDirectory.directory(region.market)

    %{
      today: rows.today,
      rows: rows,
      facts_checked_on: @facts_checked_on,
      non_eu_shop?: Enum.any?(directory.abroad, &(&1.country not in @eu_countries))
    }
  end

  @impl true
  def blocks(data) do
    Layouts.where_to_buy(data.rows, text(data.rows)) ++ customs_section(data)
  end

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them; the counted nouns are chosen by their number, so
  # one shop reads "1 de 1 loja portuguesa" and one shop abroad "também envia
  # para Portugal 1 loja estrangeira".
  defp text(rows) do
    %{
      lead:
        "Hoje há produtos em stock em %{stocked} de %{domestic} " <>
          domestic_shops(rows.domestic) <>
          "; o booster mais barato das expansões recentes " <>
          price_place(rows.cheapest && rows.cheapest.basis) <>
          " é %{product}, por %{price} (%{basis}).",
      lead_none: lead_none(rows.domestic),
      stocked: "Lojas com stock",
      stocked_value: "%{stocked} de %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "com mais produtos em stock: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Portes desde",
      delivery_caption: "nas lojas portuguesas com stock",
      free_label: "Grátis desde",
      free_caption: "o limite mais baixo das lojas portuguesas com stock",
      shops_heading: "Lojas portuguesas com stock",
      shops_empty_heading: "Lojas portuguesas",
      shops_empty: "Hoje nenhuma loja portuguesa que acompanhamos tem produtos em stock.",
      shops_basis:
        "%{shops} por número de produtos em stock; o valor é o porte mais baixo que " <>
          "a loja indica.",
      singles_heading: "Cartas individuais",
      singles_none:
        "Nos nossos dados, nenhuma loja portuguesa tem cartas individuais em stock; numa " <>
          "carta que uma loja estrangeira venda, a página da carta mostra o preço dessa loja e o envio.",
      singles_one:
        "As cartas individuais estão em stock numa só loja portuguesa, %{name}; " <>
          "o preço vê-se na página da carta.",
      singles_many:
        "As cartas individuais estão em stock em %{names}, lojas portuguesas que " <>
          "seguimos; o preço vê-se na página da carta.",
      abroad_heading: "Lojas estrangeiras",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis: abroad_basis(rows.abroad),
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "IVA e direitos aduaneiros incluídos até 150 €"},
      basis_domestic: "sem portes",
      basis_abroad: "com envio para Portugal",
      in_stock: "produtos em stock: %{count}",
      free_from: " · grátis desde %{price}",
      delivery_from: "desde %{price}",
      shops_more: "Ver as outras lojas (%{count})",
      delivery_unknown: "não sabemos o preço do envio"
    }
  end

  # The page prints the lowest Portuguese offer whenever a Portuguese shop has
  # one; an offer abroad is the lowest with delivery to Portugal.
  defp price_place(:abroad), do: "com envio para Portugal"
  defp price_place(_domestic), do: "nas lojas portuguesas"

  defp cheapest_label(%{basis: :abroad}),
    do: "Booster mais barato das expansões recentes, com envio"

  defp cheapest_label(_offer), do: "Booster mais barato das expansões recentes"

  # A counted noun takes the form its number governs: one shop is a singular,
  # two or more the plural, and the verb and the possessive follow the count.
  defp domestic_shops(1), do: "loja portuguesa"
  defp domestic_shops(_count), do: "lojas portuguesas"

  defp abroad_shops(1), do: "loja estrangeira"
  defp abroad_shops(_count), do: "lojas estrangeiras"

  defp abroad_verb(1), do: "envia"
  defp abroad_verb(_count), do: "enviam"

  defp abroad_possessive(1), do: "dela"
  defp abroad_possessive(_count), do: "delas"

  # "nenhuma das 1 lojas portuguesas" reads wrong, so the sentence names no
  # count until there are shops to count in the plural.
  defp lead_none(domestic) when domestic < 2,
    do:
      "Hoje nenhuma loja portuguesa que acompanhamos tem boosters em inglês em " <>
        "stock. Os preços voltam quando as lojas tiverem stock."

  defp lead_none(_domestic),
    do:
      "Hoje nenhuma das %{shops} lojas portuguesas que acompanhamos tem boosters em " <>
        "inglês em stock. Os preços voltam quando as lojas tiverem stock."

  defp abroad_basis(1) do
    "Conhecemos o preço do envio para Portugal de 1 loja estrangeira, indicada abaixo."
  end

  defp abroad_basis(count) do
    "Conhecemos o preço do envio para Portugal de %{count} " <>
      abroad_shops(count) <> "; abaixo, do envio mais barato ao mais caro."
  end

  defp abroad_none(count) do
    "Também " <>
      abroad_verb(count) <>
      " para Portugal %{count} " <>
      abroad_shops(count) <>
      "; não sabemos o preço do envio " <>
      abroad_possessive(count) <>
      ", ou não o conseguimos converter em euros, por isso não contamos com os preços " <>
      abroad_possessive(count) <> "."
  end

  defp abroad_unpriced(1),
    do: "Noutra loja não sabemos o preço do envio, ou não o conseguimos converter em euros."

  defp abroad_unpriced(_count),
    do:
      "Noutras %{count} lojas não sabemos o preço do envio, ou não o conseguimos converter em euros."

  # A parcel from outside the EU pays the duty and the handling fee; with no
  # such shop in the list there is nothing here to explain.
  defp customs_section(%{non_eu_shop?: false}), do: []

  defp customs_section(data) do
    [
      {:h2, "Comprar fora da União Europeia"},
      {:p, "Uma encomenda de fora da União Europeia pode custar mais do que o preço da loja:"},
      {:list, customs_items()},
      {:note, "Regras verificadas a " <> Format.date(data.facts_checked_on) <> "."},
      {:h2, "Fontes"},
      {:sources, sources()}
    ]
  end

  defp customs_items do
    [
      "Desde 1 de julho de 2026 e até 1 de julho de 2028, uma encomenda até 150 € paga " <>
        "3 € de direitos aduaneiros por unidade; cinco boosters iguais contam como uma " <>
        "unidade e um booster e um tapete como duas.",
      "Desde 1 de novembro de 2026, paga-se ainda 2 € de taxa de tratamento da União por " <>
        "artigo, sem limite de valor.",
      "Acima de 150 €, os direitos são calculados à taxa normal, e o IVA junta-se em " <>
        "qualquer caso.",
      "Pelo correio, os CTT cobram pelo desalfandegamento 7 € mais IVA até 150 € e 14 € " <>
        "de 150 € a 1 000 €; numa compra até 150 € com o IVA já pago, dizem os CTT que " <>
        "«a importação está isenta de custos com o serviço de desalfandegamento CTT»."
    ]
  end

  defp sources do
    [
      {"Regulamento (UE) 2026/382 — direito de 3 € por unidade",
       "https://eur-lex.europa.eu/legal-content/PT/TXT/?uri=CELEX:32026R0382"},
      {"Regulamento Delegado (UE) 2026/2152 — taxa de 2 € por artigo",
       "https://eur-lex.europa.eu/legal-content/PT/TXT/?uri=CELEX:32026R2152"},
      {"CTT — taxas e serviços de desalfandegamento",
       "https://www.ctt.pt/ajuda/particulares/importacoes-e-desalfandegamento/taxas-e-servicos-cobrados/servicos-cobrados"}
    ]
  end
end
