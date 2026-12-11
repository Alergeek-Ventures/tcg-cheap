defmodule TcgCheapWeb.Articles.Sweden.ExpensiveCards do
  @moduledoc """
  Sweden's "De dyraste Pokémonkorten just nu": the priciest ungraded English
  cards in stock today, the scope of that ranking said in the text, the shop
  and basis of each price, and one auction record that explains the prices
  people expect.

  Every card, price, shop and count is today's read of
  \`TcgCheap.Cards.Priciest.market/2\` for the region's market. Each row is the
  cheapest offer of an ungraded card, as its card page prices it; a shop
  abroad's price is the one its card page prints for Sweden. When no shop has
  such a card in stock, the list is Cardmarket's trend instead and says so.

  The auction record is not our data: it is a third-party fact read from the
  page linked at the bottom, attributed in the sentence and dated, separate
  from the day the prices were read.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Priciest
  alias TcgCheap.Sealed.{Catalogue, Expansions, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  @limit 8

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "dyraste-pokemon-korten"

  @impl true
  def title(_data), do: "De dyraste Pokémonkorten just nu"

  @impl true
  def description(%{basis: :cardmarket}) do
    "I dag har ingen butik ett ograderat Pokémonkort i lager. Listan visar Cardmarkets " <>
      "trend för de dyraste engelska korten."
  end

  def description(%{top: %{price: price, shop: shop}}) do
    "Det dyraste ograderade engelska kortet hos butikerna guiden läser kostar i dag " <>
      "#{Format.price(price)} hos #{shop}. Hela toppen i prisordning."
  end

  def description(_no_cards) do
    "De dyraste Pokémonkorten i lager i dag, med butik och pris för varje kort."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    # The page shows the top few; the dearest Swedish shop's card is looked for
    # in a longer list, so a market whose top rows are all from abroad still
    # answers the "in a Swedish shop" half of the question.
    ranking = Priciest.market(region.market, limit: 25)
    names = expansion_names(ranking.cards)
    rows = Enum.map(ranking.cards, &row(region, &1, names))
    shown = Enum.take(rows, @limit)

    %{
      today: ranking.on,
      basis: ranking.basis,
      shop_count: ranking.shop_count,
      rows: shown,
      top: List.first(shown),
      domestic_top: Enum.find(rows, & &1.domestic?),
      value_path: Paths.page_path(region, :card_value),
      facts_checked_on: @facts_checked_on
    }
  end

  # A card's set page is named after its expansion, not the card's own set
  # name: 30th Celebration's cards sit in a subset called 30th Classic
  # Collection, and the page is the expansion's.
  defp expansion_names(cards) do
    cards
    |> Enum.map(& &1.set.cardmarket_expansion_id)
    |> Enum.filter(&is_integer/1)
    |> Enum.uniq()
    |> Expansions.names()
  end

  defp row(region, row, names) do
    id = row.set.cardmarket_expansion_id
    set = Map.get(names, id) || row.set.name

    %{
      name: row.card.name,
      number: row.card.number,
      set: set,
      set_path: set_path(region, set, id),
      price: row.price,
      cardmarket: row.cardmarket,
      shop: row.shop_name,
      domestic?: Shops.domestic?(row.shop, region.market)
    }
  end

  # A set's page is addressed by its catalogue slug and its Cardmarket id, the
  # pair the guide's own set links use; without the id there is no link.
  defp set_path(region, set, id) when is_integer(id),
    do: Paths.page_path(region, {:expansion, Catalogue.slug(set, id)})

  defp set_path(_region, _set, _no_id), do: nil

  @impl true
  def blocks(%{rows: []}) do
    [
      {:lead,
       "I dag har ingen av butikerna ett ograderat Pokémonkort i lager. Priserna läses om " <>
         "varje dag."}
    ]
  end

  # No shop has a card in stock: the rows are Cardmarket's trend, which is a
  # reference and not a price any shop asks, so no row gets a shop name.
  def blocks(%{basis: :cardmarket} = data) do
    [
      {:lead,
       "I dag har ingen butik ett ograderat Pokémonkort i lager. Listan visar i stället " <>
         "Cardmarkets trend för de dyraste engelska korten."},
      {:p,
       "Trenden är en referens, inte ett pris hos en butik: den säger vad korten handlas " <>
         "för på Cardmarket, inte vad du kan köpa dem för i dag."},
      {:h2, "Toppen i dag"},
      {:list, Enum.map(data.rows, &trend_item/1)},
      records(),
      closing(data)
    ]
    |> List.flatten()
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p, scope(data)},
      {:p,
       "Priset är det lägsta erbjudandet i lager i dag för ett ograderat kort, det som " <>
         "kortets sida visar för Sverige. Hos en svensk butik är det utan frakt; hos en " <>
         "butik utomlands kan frakt ingå. " <> reference(data)},
      {:h2, "Toppen i dag"},
      {:p, list_lead(data.rows)},
      {:list, Enum.map(data.rows, &card_item/1)},
      value_link(data.value_path),
      records(),
      closing(data)
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  defp list_lead([_one]), do: "Det dyraste kortet i lager i dag."

  defp list_lead(rows) do
    "De #{Format.number(length(rows))} dyraste korten i lager i dag, i prisordning."
  end

  defp lead(%{top: top} = data) do
    "Det dyraste ograderade engelska kortet hos de butiker guiden läser som har ett sådant " <>
      "i lager i dag är #{top.name} från #{top.set}: " <>
      "#{Format.price(top.price)} hos #{top.shop}, #{origin(top)}." <>
      domestic_sentence(top, data.domestic_top)
  end

  # Which shops the ranking covers and what it leaves out, so "the dearest
  # card" is never read as the dearest in Sweden or in the world.
  defp scope(%{shop_count: 1}) do
    "Bara en av butikerna guiden läser har ett ograderat kort i lager i dag. " <>
      excluded()
  end

  defp scope(%{shop_count: count}) do
    "#{Format.number(count)} av butikerna guiden läser har ett ograderat kort i " <>
      "lager i dag. " <> excluded()
  end

  defp excluded do
    "Graderade kort och japanska kort räknas inte, inte heller butiker som guiden inte " <>
      "läser. Listan är toppen av det guiden kan prissätta i dag, inte av allt som säljs."
  end

  defp origin(%{domestic?: true}), do: "en svensk butik"
  defp origin(_top), do: "en butik utomlands"

  defp domestic_sentence(_top, nil), do: ""

  defp domestic_sentence(%{name: name, shop: shop}, %{name: name, shop: shop}), do: ""

  defp domestic_sentence(_top, %{name: name, set: set, price: price, shop: shop}) do
    " Det dyraste hos en svensk butik är #{name} från #{set} för #{Format.price(price)} " <>
      "hos #{shop}."
  end

  defp reference(%{top: %{name: name, cardmarket: %Decimal{} = trend}}) do
    "Cardmarkets trend för #{name} är #{Format.price(trend)}; det är en referens, " <>
      "inte en värdering av kortet."
  end

  defp reference(_data), do: "Det är butikernas pris, inte en värdering av kortet."

  defp card_item(row) do
    "**#{row.name}** (" <>
      set_label(row) <>
      " nr #{row.number}) – " <>
      "#{Format.price(row.price)} hos #{row.shop} (#{place(row)})"
  end

  defp trend_item(row) do
    "**#{row.name}** (" <>
      set_label(row) <> " nr #{row.number}) – Cardmarkets trend #{Format.price(row.price)}"
  end

  defp set_label(%{set_path: path, set: set}) when is_binary(path),
    do: ArticleText.link(set, path)

  defp set_label(%{set: set}), do: set

  defp place(%{domestic?: true}), do: "svensk butik"
  defp place(_row), do: "utomlands"

  defp value_link(nil), do: nil

  defp value_link(path) do
    {:p,
     "Vad kort kostar i vanliga fall står i " <>
       ArticleText.link("Vad är ditt Pokémonkort värt?", path) <> "."}
  end

  defp records do
    [
      {:h2, "Rekordet"},
      {:p,
       "Enligt Expressen (TT) den 27 september 2026 såldes ett Alakazam Gold Star från " <>
         "2006 för en miljon kronor på mässan Card Expo Sweden i Stockholm. Köparen sålde " <>
         "det vidare samma vecka för 1,2 miljoner kronor, enligt samma artikel."}
    ]
  end

  defp closing(data) do
    [
      {:h2, "Källor"},
      {:sources, sources()},
      {:note, "Rekordet är kontrollerat " <> Format.date(data.facts_checked_on) <> "."}
    ]
  end

  defp sources do
    [
      {"Expressen: Så mycket kostade Pokémonkortet – svenskt rekord",
       "https://www.expressen.se/nyheter/sverige/sa-mycket-kostade-pokemonkortet-svenskt-rekord/"}
    ]
  end
end
