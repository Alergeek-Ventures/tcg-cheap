defmodule TcgCheapWeb.Articles.Portugal.ExpensiveCards do
  @moduledoc """
  Portugal's "As cartas Pokémon mais caras": the dearest single cards in stock
  that a buyer in Portugal can order today, each at its card page's price and
  with its Cardmarket trend where there is one, the shops behind those prices
  with the delivery each charges, and the graded slabs beside them.

  The prices come from `TcgCheap.Cards.Priciest.market/2` and the slabs from
  `TcgCheap.Cards.Graded.graded/2` for the region's market. A card's price is
  the offer's item price, never delivery: the shop adds its postage, and the
  card's page states it. The shops and their delivery come from
  `TcgCheap.Sealed.ShopDirectory.directory/1`, and which side of the border a
  shop is on from its rows there.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Guide, Priciest}
  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{Expansions, ShopDirectory}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @shown 8
  @slabs 3

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "cartas-pokemon-mais-caras"

  @impl true
  def title(_data), do: "As cartas Pokémon mais caras"

  @impl true
  def description(%{basis: :cardmarket, cards: [top | _]}) do
    "A carta mais cara da tendência do Cardmarket para Portugal é #{top.name}: " <>
      "#{Format.price(top.price)}, sem portes. A tendência do Cardmarket por carta."
  end

  def description(%{cards: [top | _]}) do
    "A carta mais cara em stock para Portugal é #{top.name}: #{Format.price(top.price)}, " <>
      "sem portes. A lista e a tendência do Cardmarket."
  end

  def description(_no_cards) do
    "As cartas Pokémon mais caras em stock para Portugal hoje, com a tendência do " <>
      "Cardmarket e as ofertas das lojas."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's stock, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    priciest = Priciest.market(region.market, limit: @shown)
    graded = Graded.graded(region.market, limit: @slabs)
    directory = ShopDirectory.directory(region.market)

    # A card's page names its expansion from the same map its URL does, which
    # can differ from the TCGdex set row's name for the same expansion id.
    names =
      (priciest.cards ++ graded.slabs)
      |> Enum.map(& &1.set.cardmarket_expansion_id)
      |> Enum.reject(&is_nil/1)
      |> Expansions.names()

    origins = origins(directory, priciest.cards)
    cards = Enum.map(priciest.cards, &card_row(region, &1, names, origins))
    shops = shop_terms(cards, directory)

    %{
      today: priciest.on,
      shop_count: priciest.shop_count,
      basis: priciest.basis,
      cards: cards,
      shops: shops,
      graded: graded.graded,
      slabs: Enum.map(graded.slabs, &slab_row(region, &1, names)),
      cards_path: Paths.page_path(region, :cards),
      card_value_path: Paths.page_path(region, :card_value)
    }
  end

  defp card_row(region, row, names, origins) do
    set = expansion_name(row.set, names)

    %{
      name: row.card.name,
      number: row.card.number,
      set: set,
      price: row.price,
      cardmarket: row.cardmarket,
      shop: row.shop,
      shop_name: row.shop_name,
      origin: Map.get(origins, row.shop),
      path: card_path(region, row, set)
    }
  end

  defp slab_row(region, row, names) do
    set = expansion_name(row.set, names)

    %{
      name: row.card.name,
      set: set,
      grading: row.grading,
      price: row.price,
      shop_name: row.shop_name,
      path: card_path(region, row, set)
    }
  end

  # The phrase the card page prints for where each shop in the list ships
  # from ("com envio da Suécia"), by shop key.
  defp origins(directory, cards) do
    keys = cards |> Enum.map(& &1.shop) |> MapSet.new()

    for shop <- directory.abroad, MapSet.member?(keys, shop.key), into: %{} do
      {shop.key, origin(shop.country)}
    end
  end

  defp origin(country) when is_binary(country) do
    case Countries.fetch(country) do
      {:ok, module} -> module.shipped_from()
      :error -> nil
    end
  end

  defp origin(_no_country), do: nil

  defp expansion_name(set, names) do
    case set.cardmarket_expansion_id do
      nil -> set.name
      id -> Map.get(names, id, set.name)
    end
  end

  # A card page needs its expansion id; without one the card is named, not linked.
  defp card_path(_region, %{set: %{cardmarket_expansion_id: nil}}, _set_name), do: nil

  defp card_path(region, row, set_name) do
    Paths.localize(region, Guide.path(row.card, set_name, row.set.cardmarket_expansion_id))
  end

  @impl true
  def blocks(%{cards: []}) do
    [
      {:lead,
       "Hoje não há cartas individuais em stock nas lojas que comparamos para Portugal. " <>
         "A lista volta quando houver ofertas."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p, basis_sentence(data)},
      shop_sentence(data),
      {:h2, "A lista de hoje"},
      list_intro(data),
      {:list, card_items(data)},
      graded_block(data),
      {:p,
       "O " <>
         ArticleText.link("catálogo de cartas", data.cards_path) <>
         " mostra cada carta pelo preço da tendência do Cardmarket; a página de cada " <>
         "carta tem as ofertas das lojas. A distribuição dos preços de todas as cartas " <>
         "está em " <>
         ArticleText.link("Como saber quanto vale a tua carta Pokémon", data.card_value_path) <>
         "."}
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer names the card, its set, its price, its shop and where the shop
  # ships from, as the guide's card page does.
  defp lead(%{basis: :cardmarket, cards: [top | _]}) do
    "Hoje não há ofertas de loja para Portugal: a carta mais cara da tendência do " <>
      "Cardmarket é #{top.name} (#{top.number}, #{top.set}): #{Format.price(top.price)}, " <>
      "sem portes."
  end

  defp lead(%{cards: [top | _]}) do
    "Hoje, a carta mais cara em stock nas lojas que acompanhamos é #{top.name} " <>
      "(#{top.number}, #{top.set}): #{Format.price(top.price)} (sem portes) em " <>
      "#{top.shop_name}" <> origin_clause(top) <> "."
  end

  defp origin_clause(%{origin: nil}), do: ""
  defp origin_clause(%{origin: origin}), do: ", uma loja com " <> origin

  # The basis is a fact about our data, not a market verdict: the shops that
  # sell singles to Portugal today are abroad, and postage is theirs to add.
  defp basis_sentence(%{basis: :abroad, shop_count: 1}) do
    "A loja que hoje tem cartas individuais em stock para Portugal vende de fora do " <>
      "país: o preço é o da carta, sem portes, e os portes pagam-se à parte. É o preço " <>
      "que a loja pede hoje, não o preço a que a carta foi vendida."
  end

  defp basis_sentence(%{basis: :abroad, shop_count: count}) do
    "As #{Format.shops(count)} que hoje têm cartas individuais em stock para " <>
      "Portugal vendem de fora do país: o preço é o da carta, sem portes, e os portes " <>
      "pagam-se à parte. É o preço que cada loja pede hoje, não o preço a que a carta " <>
      "foi vendida."
  end

  defp basis_sentence(%{basis: :shops}) do
    "O preço é o da carta numa loja que vende para Portugal, sem portes; os portes " <>
      "pagam-se à parte. É o preço que a loja pede hoje, não o preço a que a carta foi vendida."
  end

  defp basis_sentence(_cardmarket_basis) do
    "Os valores são a tendência do Cardmarket, sem portes, não um preço pedido por uma " <>
      "loja."
  end

  # Each shop in the list with the delivery it charges, from the directory;
  # shops whose delivery we do not hold are left out.
  defp shop_sentence(%{shops: shops}) do
    shops
    |> Enum.filter(fn {side, shop} -> delivery_parts(side, shop) != [] end)
    |> case do
      [] -> nil
      [{side, shop}] -> {:p, one_shop_sentence(side, shop)}
      priced -> {:list, Enum.map(priced, &shop_term/1)}
    end
  end

  defp shop_terms(cards, directory) do
    by_key =
      Map.new(directory.shops, &{&1.key, {:domestic, &1}})
      |> Map.merge(Map.new(directory.abroad, &{&1.key, {:abroad, &1}}))

    cards
    |> Enum.map(& &1.shop)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.flat_map(fn key ->
      case Map.get(by_key, key) do
        nil -> []
        row -> [row]
      end
    end)
  end

  # "Chasedex, com envio da Suécia — portes a partir de 8,78 €, grátis a partir de 70,88 €."
  defp shop_term({side, shop}) do
    delivery_cost(shop_label(side, shop), delivery_parts(side, shop))
  end

  # One shop reads as a sentence: "Chasedex, uma loja com envio da Suécia, cobra
  # portes a partir de 8,78 €, grátis a partir de 70,88 €."
  defp one_shop_sentence(:abroad, shop) do
    name =
      case origin(shop.country) do
        nil -> shop.name
        phrase -> shop.name <> ", uma loja com " <> phrase
      end

    name <> ", cobra " <> Enum.join(delivery_parts(:abroad, shop), ", ") <> "."
  end

  defp one_shop_sentence(:domestic, shop) do
    shop.name <>
      ", uma loja portuguesa, cobra " <>
      Enum.join(delivery_parts(:domestic, shop), ", ") <> "."
  end

  defp shop_label(:abroad, shop) do
    case origin(shop.country) do
      nil -> shop.name
      phrase -> shop.name <> ", com " <> phrase
    end
  end

  defp shop_label(:domestic, shop), do: shop.name <> ", loja portuguesa"

  defp delivery_parts(:abroad, shop),
    do: Enum.reject([delivery_portes(shop.delivery), free_delivery(shop.delivery)], &is_nil/1)

  defp delivery_parts(:domestic, shop) do
    Enum.reject(
      [
        portes(shop.shipping_from),
        free_delivery(%{free_shipping_from: shop.free_shipping_from})
      ],
      &is_nil/1
    )
  end

  defp delivery_cost(label, parts) do
    case parts do
      [] -> label
      delivery -> label <> " — " <> Enum.join(delivery, ", ")
    end
  end

  defp delivery_portes(%{shipping_from: %Decimal{} = shipping}), do: portes(shipping)
  defp delivery_portes(_no_delivery), do: nil

  defp free_delivery(%{free_shipping_from: %Decimal{} = free}),
    do: "grátis a partir de " <> Format.shop_price(free)

  defp free_delivery(_no_threshold), do: nil

  defp portes(%Decimal{} = shipping),
    do: "portes a partir de " <> Format.shop_price(shipping)

  defp portes(_no_shipping), do: nil

  defp list_intro(%{basis: :cardmarket}) do
    {:p,
     "A lista é a tendência do Cardmarket, das mais caras para baixo e sem portes. É uma " <>
       "referência de preço, não um preço pedido por uma loja."}
  end

  defp list_intro(_shops) do
    {:p,
     "A lista vai das mais caras para baixo. Cada carta aparece uma vez, pela oferta " <>
       "mais baixa em stock; a loja é a que a tem a esse preço. Só entram cartas em " <>
       "inglês. A tendência do Cardmarket é uma referência, não um preço de loja."}
  end

  # "1 carta", "8 cartas": the count from the rows with the noun in its form.
  defp count(number, forms),
    do: "#{Format.number(number)} #{ArticleText.plural(number, forms)}"

  defp card_items(%{basis: :cardmarket, cards: cards}) do
    Enum.map(cards, fn card ->
      card_name(card) <>
        " (#{card.set}) — tendência do Cardmarket: #{Format.price(card.price)}"
    end)
  end

  defp card_items(data) do
    Enum.map(data.cards, fn card ->
      card_name(card) <>
        " (#{card.set}) — #{Format.price(card.price)} em " <>
        card.shop_name <> cardmarket_note(card.cardmarket)
    end)
  end

  defp card_name(%{path: nil, name: name}), do: name
  defp card_name(%{path: path, name: name}), do: ArticleText.link(name, path)

  defp cardmarket_note(%Decimal{} = price),
    do: " · tendência do Cardmarket: #{Format.price(price)}"

  defp cardmarket_note(_no_trend), do: " · sem tendência do Cardmarket"

  # Only when there are slabs and shop prices: with none the card list is the
  # whole answer, and a Cardmarket list has no stock to classify.
  defp graded_block(%{graded: 0}), do: nil

  defp graded_block(%{basis: :cardmarket}), do: nil

  defp graded_block(%{graded: graded, slabs: slabs}) do
    [
      {:h2, "Cartas classificadas"},
      {:p,
       "Há também " <>
         count(graded, ["oferta de carta classificada", "ofertas de cartas classificadas"]) <>
         " em stock. Uma carta classificada tem um preço próprio e não entra na lista acima."},
      {:list, slab_items(slabs)}
    ]
  end

  defp slab_items(slabs) do
    Enum.map(slabs, fn slab ->
      card_name(slab) <>
        " (#{slab.set}) — #{slab.grading}, #{Format.price(slab.price)} em " <> slab.shop_name
    end)
  end
end
