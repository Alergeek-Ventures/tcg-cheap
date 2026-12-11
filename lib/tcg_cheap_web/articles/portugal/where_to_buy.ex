defmodule TcgCheapWeb.Articles.Portugal.WhereToBuy do
  @moduledoc """
  Portugal's "Onde comprar cartas Pokémon em Portugal": the shops at home and
  the shops abroad that deliver there, how many of them have stock today,
  each with the delivery it publishes, plus the hand-checked facts a buyer
  needs before paying — what the chains list, what language the Portuguese
  print is, how a fake shop looks and what a parcel from outside the EU costs.

  The shops, their stock counts, their delivery and the free-delivery
  thresholds come from `TcgCheap.Sealed.ShopDirectory.directory/1` for the
  region's market at request time; which side of the border a shop is on is
  that directory's own split by `TcgCheap.Sealed.Shops.domestic?/2`. Delivery
  terms are recorded by hand from what each shop publishes, so they can lag the
  shop's page; only prices and stock are read daily.
  Everything else was read from the linked page on `@facts_checked_on` and is
  worded as that day's observation, not as a live figure.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format}

  @facts_checked_on ~D[2026-12-11]
  @pcc_posted_on ~D[2026-11-08]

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
    directory = ShopDirectory.directory(region.market)
    shops = directory.shops |> Enum.map(&home_row/1) |> by_delivery()
    abroad = directory.abroad |> Enum.map(&abroad_row/1) |> by_delivery()

    %{
      today: directory.on,
      facts_checked_on: @facts_checked_on,
      shops: shops,
      abroad: abroad,
      in_stock: Enum.filter(shops, &(&1.sealed_in_stock + &1.singles_in_stock > 0)),
      singles_shops: Enum.filter(shops, &(&1.singles_in_stock > 0)),
      abroad_with_stock: Enum.filter(abroad, &(&1.sealed_in_stock + &1.singles_in_stock > 0)),
      abroad_singles: Enum.count(abroad, &(&1.singles_in_stock > 0)),
      uk_shop: Enum.find(abroad, &(&1.country == "GB"))
    }
  end

  defp home_row(shop) do
    %{
      name: shop.name,
      url: shop.url,
      country: nil,
      origin: nil,
      shipping: shop.shipping_from,
      free: shop.free_shipping_from,
      city: shop.pickup_city,
      sealed_in_stock: shop.sealed.in_stock,
      singles_in_stock: shop.singles.in_stock
    }
  end

  defp abroad_row(shop) do
    delivery = shop.delivery

    %{
      name: shop.name,
      url: shop.url,
      country: shop.country,
      origin: origin(shop.country),
      shipping: delivery && delivery.shipping_from,
      free: delivery && delivery.free_shipping_from,
      city: nil,
      sealed_in_stock: shop.sealed.in_stock,
      singles_in_stock: shop.singles.in_stock
    }
  end

  # The phrase the product page prints for where a shop ships from, e.g. "envio
  # da Suécia"; nil when the country has no module.
  defp origin(country) when is_binary(country) do
    case Countries.fetch(country) do
      {:ok, module} -> module.shipped_from()
      :error -> nil
    end
  end

  defp origin(_no_country), do: nil

  # The cheapest delivery first; shops whose delivery we do not know last.
  defp by_delivery(rows) do
    Enum.sort_by(rows, fn row ->
      {is_nil(row.shipping), amount(row.shipping), row.name}
    end)
  end

  defp amount(nil), do: 0.0
  defp amount(%Decimal{} = value), do: Decimal.to_float(value)

  @impl true
  def blocks(%{shops: []}) do
    [
      {:lead, "Hoje não há lojas para mostrar para Portugal. A lista volta quando houver."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "As lojas portuguesas"},
      {:p,
       "As lojas estão pela ordem do envio mais barato; as que não publicam um valor ficam " <>
         "no fim. «Portes» é o valor mais baixo que a loja publica e «Grátis» é o valor a " <>
         "partir do qual o envio não se paga; um traço quer dizer que não temos esse valor. " <>
         "As lojas sem stock ficam na lista, com os portes " <>
         "que publicam, para quando voltarem a ter."},
      shops_table(data.shops),
      cities_block(data.shops),
      {:h2, "As lojas de fora"},
      {:p,
       "O valor é o envio de um produto embalado que cada loja cobra para Portugal; a " <>
         "coluna diz a loja e o país de onde envia."},
      abroad_table(data.abroad),
      {:h2, "Supermercados e grandes superfícies"},
      chains_block(),
      {:h2, "A língua das cartas"},
      {:p,
       "Em 2024, a Pokémon anunciou que nos Campeonatos Regionais, Especiais, " <>
         "Internacionais e Mundiais se podem usar cartas em inglês e na língua do país do " <>
         "jogador; confirma as regras em vigor com o organizador. Segundo o guia de " <>
         "línguas da TCYM, uma loja britânica, as cartas em português vêm do Brasil."},
      {:h2, "Lojas falsas"},
      {:p,
       "A #{Format.date(@pcc_posted_on)}, o PCC-Grading publicou uma lista com 104 sites " <>
         "denunciados como fraudulentos pela comunidade (PokeGourou/Pokescam, atualizada a " <>
         "21 de setembro de 2026); a maioria dos sites visa compradores francófonos. Segundo " <>
         "a mesma página, as lojas falsas anunciam preços 40 a 70 % abaixo do mercado e " <>
         "pré-vendas de expansões que ainda não saíram, sem nenhuma empresa identificável " <>
         "por trás do site."},
      customs_blocks(data.uk_shop),
      facts_note(data),
      {:h2, "Fontes"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer is where: how many Portuguese shops we read, how many have
  # stock, and then the delivery of the shops that have something to sell.
  defp lead(data) do
    [
      "Hoje, " <> stock_sentence(data),
      cards_sentence(data),
      delivery_sentence(data)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp stock_sentence(%{shops: [_only], in_stock: []}) do
    "a única loja portuguesa da nossa lista não tem produtos em stock."
  end

  defp stock_sentence(%{shops: [_only], in_stock: [one]}) do
    "a única loja portuguesa da nossa lista tem produtos em stock: " <> one.name <> "."
  end

  defp stock_sentence(%{shops: shops, in_stock: []}) do
    "nenhuma das #{Format.shops(length(shops))} portuguesas da nossa lista tem produtos em stock."
  end

  defp stock_sentence(%{shops: shops, in_stock: [one]}) do
    "uma das #{Format.shops(length(shops))} portuguesas da nossa lista tem produtos em stock: " <>
      one.name <> "."
  end

  defp stock_sentence(%{shops: shops, in_stock: many}) do
    "das #{Format.shops(length(shops))} portuguesas da nossa lista, " <>
      Format.shops(length(many)) <> " têm produtos em stock: #{names(many)}."
  end

  defp cards_sentence(%{singles_shops: [], abroad_singles: 0}) do
    "Não há cartas individuais em stock para Portugal."
  end

  defp cards_sentence(%{singles_shops: [], abroad_singles: count}) do
    "Nenhuma loja portuguesa da nossa lista tem cartas individuais em stock: as que há vêm de " <>
      Format.shops(count) <> " de fora."
  end

  defp cards_sentence(%{singles_shops: shops, abroad_singles: 0}) do
    "Com cartas individuais em stock: #{names(shops)}."
  end

  defp cards_sentence(%{singles_shops: shops, abroad_singles: count}) do
    "Com cartas individuais em stock: #{names(shops)}; as de fora vêm de " <>
      Format.shops(count) <> "."
  end

  # One definition per figure: a home shop's "from" rate, and a boxed
  # product's rate from a shop abroad. Both read only shops with stock, and
  # with nothing in stock there is no figure to give.
  defp delivery_sentence(%{in_stock: [], abroad_with_stock: []}), do: nil

  defp delivery_sentence(data) do
    case {cheapest(data.in_stock), cheapest(data.abroad_with_stock)} do
      {nil, nil} ->
        "Nenhuma loja com stock publica um valor de portes."

      {nil, abroad} ->
        "Um produto embalado paga #{abroad} de envio numa loja de fora." <>
          free_sentence(data)

      {home, nil} ->
        "Os portes que registámos começam em #{home} nas lojas portuguesas com stock." <>
          free_sentence(data)

      {home, abroad} ->
        "Os portes que registámos começam em #{home} nas lojas portuguesas com stock, e um produto " <>
          "embalado " <>
          "paga #{abroad} de envio numa loja de fora." <> free_sentence(data)
    end
  end

  defp free_sentence(data) do
    case cheapest_free(data.in_stock) do
      nil -> ""
      {price, shop} -> " Os portes são grátis a partir de #{price} em #{shop}."
    end
  end

  # At most three names, then a count: the table has the rest.
  defp names(rows) do
    case Enum.split(rows, 3) do
      {first, []} ->
        first |> Enum.map(& &1.name) |> join_and()

      {first, rest} ->
        Enum.map_join(first, ", ", & &1.name) <> " e mais " <> Format.shops(length(rest))
    end
  end

  # The lowest published delivery with the shop that publishes it.
  defp cheapest(rows) do
    case rows
         |> Enum.map(& &1.shipping)
         |> Enum.reject(&is_nil/1)
         |> Enum.min(Decimal, fn -> nil end) do
      nil -> nil
      price -> Format.shop_price(price)
    end
  end

  defp cheapest_free(rows) do
    rows
    |> Enum.filter(& &1.free)
    |> Enum.min_by(& &1.free, Decimal, fn -> nil end)
    |> case do
      nil -> nil
      shop -> {Format.shop_price(shop.free), shop.name}
    end
  end

  defp shops_table(rows) do
    {:table, ["Loja", "Portes", "Grátis"],
     Enum.map(rows, fn row ->
       [ArticleText.link(row.name, row.url), money(row.shipping), money(row.free)]
     end)}
  end

  defp abroad_table([]), do: nil

  defp abroad_table(rows) do
    {:table, ["Loja", "Envio", "Grátis"],
     Enum.map(rows, fn row ->
       [shop_cell(row), money(row.shipping), money(row.free)]
     end)}
  end

  defp shop_cell(%{origin: nil} = row),
    do: ArticleText.link(row.name, row.url) <> " (estrangeira)"

  defp shop_cell(row),
    do: ArticleText.link(row.name, row.url) <> ", " <> row.origin

  defp money(%Decimal{} = value), do: Format.shop_price(value)
  defp money(_unknown), do: "—"

  # Shops that publish a pickup city: four in the Portuguese list today.
  defp cities_block(rows) do
    cities = for row <- rows, row.city, do: "#{row.name} (#{row.city})"

    case cities do
      [] ->
        nil

      _some ->
        {:p,
         "Há #{Format.shops(length(cities))} com cidade de recolha: " <>
           join_and(cities) <> "."}
    end
  end

  defp join_and([only]), do: only

  defp join_and(items) do
    {last, rest} = List.pop_at(items, -1)
    Enum.join(rest, ", ") <> " e " <> last
  end

  # What the chains list, as one dated observation; neither is a shop we read,
  # so their prices never enter the comparison.
  defp chains_block do
    {:p,
     "A #{Format.date(@facts_checked_on)}, a pesquisa «pokemon» da Auchan tinha à venda " <>
       "um booster de Delta Reign a 5,99 €, em promoção, e a do Continente mostrava a " <>
       "Elite Trainer Box de Delta Reign a 69,99 €, a de 30 Anos a 79,99 € e o Sleeved " <>
       "Booster de Delta Reign a 5,99 € — os três do Continente estavam «Indisponível». " <>
       "Não são lojas que lemos: estes preços são a observação daquele dia."}
  end

  # Only a non-EU shop in the list makes a parcel cross customs; without one
  # there is nothing here to explain.
  defp customs_blocks(nil), do: []

  defp customs_blocks(%{name: name}) do
    [
      {:h2, "Comprar fora da União Europeia"},
      {:p,
       "A #{name} envia do Reino Unido, que deixou a União Europeia a 31 de janeiro de " <>
         "2020. Uma encomenda de fora da União Europeia pode custar mais do que o preço da " <>
         "loja."},
      {:list, customs_items()}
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
        "de 150 € a 1 000 €. Numa compra até 150 € com o IVA já pago, dizem os CTT que " <>
        "«a importação está isenta de custos com o serviço de desalfandegamento CTT»."
    ]
  end

  defp facts_note(%{facts_checked_on: on}) do
    {:note,
     "As observações sobre supermercados, lojas falsas, línguas e alfândega foram " <>
       "verificadas a #{Format.date(on)}. Os preços e o stock das lojas são lidos a cada " <>
       "dia; os portes e o valor a partir do qual são grátis são os que cada loja publica, " <>
       "registados por nós à mão, e podem estar desatualizados em relação à página da loja."}
  end

  defp sources do
    [
      {"Auchan — pesquisa «pokemon», #{Format.date(@facts_checked_on)}",
       "https://www.auchan.pt/pt/pesquisa?q=pokemon"},
      {"Continente — pesquisa «pokemon», #{Format.date(@facts_checked_on)}",
       "https://www.continente.pt/pesquisa?q=pokemon"},
      {"TCYM — guia das línguas das cartas Pokémon",
       "https://www.tcym.co.uk/blogs/news/pokemon-languages"},
      {"Pokémon — regras atualizadas para o 4.º trimestre de 2024",
       "https://www.pokemon.com/us/news/play-pokemon-rules-regulations-updated-for-q4-2024"},
      {"PCC-Grading — 104 sites de burla, #{Format.date(@pcc_posted_on)}",
       "https://pcc-grading.com/pt/blog/lista-sites-burla-pokemon-lojas-falsas/"},
      {"Regulamento (UE) 2026/382 — direito de 3 € por unidade",
       "https://eur-lex.europa.eu/legal-content/PT/TXT/?uri=CELEX:32026R0382"},
      {"Regulamento Delegado (UE) 2026/2152 — taxa de 2 € por artigo",
       "https://eur-lex.europa.eu/legal-content/PT/TXT/?uri=CELEX:32026R2152"},
      {"Comissão Europeia — relações com o Reino Unido",
       "https://commission.europa.eu/strategy-and-policy/relations-non-eu-countries/relations-united-kingdom_en"},
      {"CTT — taxas e serviços de desalfandegamento",
       "https://www.ctt.pt/ajuda/particulares/importacoes-e-desalfandegamento/taxas-e-servicos-cobrados/servicos-cobrados"}
    ]
  end
end
