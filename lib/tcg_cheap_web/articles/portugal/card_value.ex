defmodule TcgCheapWeb.Articles.Portugal.CardValue do
  @moduledoc """
  Portugal's "Como saber quanto vale a tua carta Pokémon": how to find a card
  by name or number (or with the scanner) and what its page shows, how today's
  card prices spread across the cards in stock for the country, and what
  grading a card costs.

  The distribution and the counts of graded and ungraded offers come from
  `TcgCheap.Cards.Value.guide/1` and `TcgCheap.Cards.Graded.graded/2` for the
  region's market at request time. What a card's page prints is the wording of
  the card page itself (`TcgCheapWeb.SingleLive`): the item price with
  "sem portes", the shop's "envio da …" and the Cardmarket trend for all
  languages and conditions. The grading prices were read from the linked page
  on `@facts_checked_on` and are worded as that day's prices; no figure is
  worked out from them here.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Value}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]
  @dollars "\u00A0dólares"

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "quanto-vale-a-tua-carta-pokemon"

  @impl true
  def title(_data), do: "Como saber quanto vale a tua carta Pokémon"

  @impl true
  def description(_data) do
    "Como encontrar a tua carta no catálogo e o que a página dela mostra, e a " <>
      "distribuição dos preços das cartas em stock para Portugal."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The build calls this without data; the page is dated by the cards read.
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    value = Value.guide(region.market)
    graded = Graded.graded(region.market, limit: 1)

    %{
      today: graded.on,
      facts_checked_on: @facts_checked_on,
      basis: value.basis,
      spread: value.spread,
      graded: graded.graded,
      raw: graded.raw,
      gap: gap_row(List.first(graded.gaps)),
      cards_path: Paths.page_path(region, :cards)
    }
  end

  defp gap_row(nil), do: nil

  defp gap_row(gap) do
    %{
      name: gap.card.name,
      set: gap.set.name,
      grading: gap.grading,
      graded: gap.graded,
      raw: gap.raw,
      premium: gap.premium
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      spread_blocks(data),
      {:h2, "Identificar a carta"},
      {:p,
       "Antes de procurar um preço, identifica bem a carta: a expansão (o símbolo e o " <>
         "nome), o número na parte inferior, a língua e se está classificada. Procura " <>
         "pela expansão e pelo número, não só pelo nome: o mesmo Pokémon aparece em " <>
         "várias expansões. A nossa comparação só conta cartas em inglês; uma carta em " <>
         "português ou em japonês não entra nestes números."},
      {:h2, "Onde está o preço"},
      {:p, where_sentence(data)},
      {:p,
       "Todas as cartas em stock estão no " <>
         ArticleText.link("catálogo de cartas", data.cards_path) <> "."},
      {:h2, "A conta da classificação"},
      {:p, graded_sentence(data)},
      {:p, gap_sentence(data)},
      {:p, grading_prices()},
      {:p, grading_account()},
      facts_note(data),
      {:h2, "Fontes"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer is how to find a card and what its page shows; the spread of
  # today's prices follows it.
  defp lead(%{spread: nil} = data) do
    find_sentence(data) <>
      " Hoje não há preços de cartas individuais para Portugal: nenhuma loja da nossa " <>
      "comparação tem cartas em stock."
  end

  defp lead(data) do
    find_sentence(data) <> " " <> page_sentence(data)
  end

  defp find_sentence(data) do
    "Procura a carta pelo nome ou pelo número no " <>
      ArticleText.link("catálogo de cartas", data.cards_path) <>
      ", ou digitaliza-a com a câmara."
  end

  # Only what the card page prints: its labels are the source of these words.
  # The "sem portes" pair holds while every price in the comparison is an item
  # price, which is not the case once a Portuguese shop sells singles.
  defp page_sentence(%{basis: :shops}) do
    "A página da carta mostra a oferta mais barata em stock e a tendência do Cardmarket, " <>
      "com os portes que houver indicados em cada uma. Diz ainda se a oferta é um bom " <>
      "preço, um preço normal ou caro face a essa tendência, e em que loja está; quando a " <>
      "loja é estrangeira, de que país vem o envio («envio da Suécia»)."
  end

  defp page_sentence(_prices_without_delivery) do
    "A página da carta mostra a oferta mais barata em stock e a tendência do Cardmarket, " <>
      "ambas sem portes. Diz ainda se a oferta é um bom preço, um preço normal ou caro " <>
      "face a essa tendência, e em que loja está; quando a loja é estrangeira, de que país " <>
      "vem o envio («envio da Suécia»)."
  end

  defp where_sentence(%{basis: :shops}) do
    "Cada carta em stock tem uma página com a oferta mais barata e a tendência do " <>
      "Cardmarket, com os portes que houver indicados em cada uma. A oferta é o que uma " <>
      "loja pede hoje por aquela carta, e a página diz de que país a loja envia quando é " <>
      "estrangeira; a tendência é a referência do Cardmarket para todas as línguas e " <>
      "estados. O preço é o da oferta mais barata em stock, e a tua carta pode estar noutro " <>
      "estado. Não lemos vendas concluídas nem relatórios de população, só o que as lojas " <>
      "pedem hoje pelo que têm."
  end

  defp where_sentence(_prices_without_delivery) do
    "Cada carta em stock tem uma página com a oferta mais barata e a tendência do " <>
      "Cardmarket, ambas sem portes. A oferta é o que uma loja pede hoje por aquela carta, " <>
      "e a página diz de que país a loja envia quando é estrangeira; a tendência é a " <>
      "referência do Cardmarket para todas as línguas e estados. O preço é o da oferta mais " <>
      "barata em stock, e a tua carta pode estar noutro estado. Não lemos vendas concluídas " <>
      "nem relatórios de população, só o que as lojas pedem hoje pelo que têm."
  end

  defp spread_blocks(%{spread: nil}), do: []

  defp spread_blocks(%{spread: spread} = data) do
    [
      {:h2, "A distribuição dos preços"},
      {:p, spread_sentence(spread)},
      {:p, basis_sentence(data)},
      {:table, ["Preço", "Cartas"], band_rows(spread.bins)},
      tail_note(spread.bins)
    ]
  end

  defp spread_sentence(%{count: 1} = spread) do
    "Na nossa comparação há hoje uma carta em inglês em stock para Portugal, a " <>
      Format.price(spread.median) <> "."
  end

  defp spread_sentence(spread) do
    "Na nossa comparação há hoje #{Format.number(spread.count)} cartas em inglês em " <>
      "stock para Portugal: metade custa no máximo #{Format.price(spread.median)} e nove " <>
      "em cada dez no máximo #{Format.price(spread.ninetieth)}. " <>
      over_sentence(spread)
  end

  # "Só 4 custam mais de 100 €"; with none, the sentence says so instead of
  # printing a zero.
  defp over_sentence(%{over_count: 0} = spread) do
    "Nenhuma custa mais de #{Format.whole_price(spread.over)}."
  end

  defp over_sentence(%{over_count: count} = spread) do
    "Só #{Format.number(count)} #{ArticleText.plural(count, ["custa", "custam"])} mais de " <>
      Format.whole_price(spread.over) <> "."
  end

  defp basis_sentence(%{basis: :abroad}) do
    "Estes preços vêm de lojas que vendem de fora do país: são o preço da carta, sem " <>
      "portes, e os portes pagam-se à parte. São preços pedidos, não vendas concluídas."
  end

  defp basis_sentence(%{basis: :shops}) do
    "Estes preços vêm das lojas que vendem em Portugal, sem portes. São preços pedidos, " <>
      "não vendas concluídas."
  end

  defp basis_sentence(_cardmarket) do
    "Hoje nenhuma loja da nossa comparação vende cartas individuais para Portugal, por " <>
      "isso não mostramos uma distribuição de preços."
  end

  # A table never shows a row of zeroes: the bins with no card are left out,
  # and the empty tail is a sentence.
  defp band_rows(bins) do
    bins
    |> Enum.reject(&(&1.count == 0))
    |> Enum.map(&band_row/1)
  end

  defp band_row(%{to: nil} = bin),
    do: ["acima de " <> Format.whole_price(bin.from), count(bin.count)]

  defp band_row(bin),
    do: [Format.whole_price_range(bin.from, bin.to), count(bin.count)]

  defp count(number),
    do: "#{Format.number(number)} #{ArticleText.plural(number, ["carta", "cartas"])}"

  # "Acima de 200 € não há nenhuma carta em stock hoje." Only when the last
  # bins printed were empty.
  defp tail_note(bins) do
    last = Enum.find(Enum.reverse(bins), &(&1.count > 0))

    if last && last.to do
      {:p, "Acima de #{Format.whole_price(last.to)} não há nenhuma carta em stock hoje."}
    end
  end

  defp graded_sentence(%{raw: 0}) do
    "Hoje não há ofertas em stock para comparar com uma carta classificada."
  end

  defp graded_sentence(%{graded: 0, raw: raw}) do
    "Das #{Format.number(raw)} ofertas em stock que comparamos, nenhuma é de uma carta " <>
      "classificada: hoje não há um preço de carta classificada para comparar."
  end

  defp graded_sentence(%{graded: graded, raw: raw}) do
    "Das #{Format.number(raw)} ofertas em stock que comparamos, " <>
      "#{Format.number(graded)} são de cartas classificadas, com um preço próprio que " <>
      "não entra na distribuição acima."
  end

  defp gap_sentence(%{gap: nil}) do
    "Não há hoje nenhuma carta em stock ao mesmo tempo com e sem classificação, por isso " <>
      "não há um salto de preço real para mostrar."
  end

  defp gap_sentence(%{gap: gap}) do
    "A maior diferença é #{gap.name} (#{gap.set}): uma carta #{gap.grading} a " <>
      "#{Format.price(gap.graded)} contra #{Format.price(gap.raw)} da mesma carta sem " <>
      "classificação, #{Format.price(gap.premium)} a mais. São preços pedidos, sem portes."
  end

  # One dated example from a commercial grader, named as an example; PSA is the
  # service level's company, so the fees can be checked.
  defp grading_prices do
    "Por exemplo, a Black Label Grading, que recebe as submissões da União Europeia nos " <>
      "Países Baixos e " <>
      "as envia uma vez por mês às empresas de classificação, cobrava, a " <>
      Format.date(@facts_checked_on) <>
      ", 55 € por carta na PSA Value (valor máximo de 500" <>
      @dollars <>
      ", 90 a 100 dias úteis) e 79 € na PSA Standard (1 000" <>
      @dollars <>
      ", 70 a 80 dias úteis); os prazos contam só o tempo de classificação, sem o envio, a " <>
      "alfândega nem o processamento. A submissão mais barata da mesma empresa era a CGC " <>
      "Bulk, 20 € por carta (500" <>
      @dollars <>
      ", 80 dias úteis), e a BGS Base, 28 €, estava temporariamente fechada; pagam-se ainda " <>
      "os portes de devolução, acrescentados no momento do pagamento, e, opcionalmente, " <>
      "2,5 % do valor a segurar acima da cobertura incluída."
  end

  # The account without a worked figure: the fee is the grader's, and it adds
  # to the card and the postage.
  defp grading_account do
    "O custo da classificação soma-se ao preço da carta e aos portes de devolução: a " <>
      "carta classificada tem de valer mais do que essa soma para compensar."
  end

  defp facts_note(%{facts_checked_on: on}) do
    {:note,
     "Os preços de classificação foram verificados a #{Format.date(on)}; os preços das " <>
       "cartas são lidos a cada dia."}
  end

  defp sources do
    [
      {"Black Label Grading — preços UE dos serviços de classificação",
       "https://blacklabelgrading.com/pt/precos-ue/"}
    ]
  end
end
