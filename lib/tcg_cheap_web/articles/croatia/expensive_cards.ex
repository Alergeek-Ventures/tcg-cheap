defmodule TcgCheapWeb.Articles.Croatia.ExpensiveCards do
  @moduledoc """
  Croatia's "Najskuplje Pokémon karte": the dearest single-card offers the
  guide reads for buyers in Croatia, each with the set it comes from, the shop
  and the Cardmarket trend stored beside it.

  The rows are `TcgCheap.Cards.Priciest.market/2` read at render time. Its
  `basis` says whose figures these are: `:shops` and `:abroad` are shop
  offers, `:cardmarket` is the trend alone, with no shop, for a day when no
  shop has a card in stock. The prose branches on it, so a trend is never
  printed as a shop price and an empty shop name never reaches the page. The
  list ranks every shop whose offers count for the market, at home and abroad,
  so a sentence names the shops the rows are from.

  The offers were read today (`on`); the Cardmarket trend carries its own day
  (`priced_on`, which may be nil), and the page dates each separately.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Guide, Priciest}
  alias TcgCheap.Sealed.Catalogue
  alias TcgCheapWeb.Article
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Enough rows to show the gap between the top and the rest, short enough to
  # read on a phone.
  @shown 10

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "najskuplje-pokemon-karte"

  @impl true
  def title(_data), do: "Najskuplje Pokémon karte u ponudama"

  @impl true
  def description(nil) do
    "Najskuplje Pokémon karte u ponudama koje pratimo, sa setom, trgovinom i " <>
      "Cardmarketovim trendom za istu kartu."
  end

  def description(%{basis: :cardmarket, cards: [%{price: price} | _]}) do
    "Najviši Cardmarketov trend među kartama koje pratimo je #{Format.price(price)}. " <>
      "Popis najskupljih Pokémon karata po trendu."
  end

  def description(%{cards: [%{price: price} | _]}) do
    "Najskuplja karta u ponudama koje pratimo stoji #{Format.price(price)}. Popis " <>
      "najskupljih Pokémon karata sa setom, trgovinom i Cardmarketovim trendom."
  end

  def description(_no_cards), do: description(nil)

  # The page's claim is the offers, read today; when there are no offers it is
  # the trend, which carries its own day.
  @impl true
  def updated_on(%{basis: :cardmarket, priced_on: %Date{} = priced_on}), do: priced_on

  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's offers, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(%TcgCheapWeb.Region{} = region, _now) do
    priciest = Priciest.market(region.market, limit: 100)
    graded = Graded.graded(region.market, limit: 30)
    cards = priciest.cards |> Enum.take(@shown) |> Enum.map(&row(region, &1))

    %{
      today: priciest.on,
      priced_on: priciest.priced_on,
      basis: priciest.basis,
      cards: cards,
      shops: cards |> Enum.map(& &1.shop) |> Enum.reject(&is_nil/1) |> Enum.uniq(),
      graded: graded.graded,
      cards_path: Paths.page_path(region, :cards),
      value_path: Article.path(region, :card_value)
    }
  end

  defp row(region, offer) do
    path =
      Paths.localize(
        region,
        Guide.path(offer.card, offer.set.name, offer.set.cardmarket_expansion_id)
      )

    %{
      name: "#{offer.card.name} #{offer.card.number}",
      set: offer.set.name,
      path: path,
      set_path:
        Paths.page_path(
          region,
          {:expansion, Catalogue.slug(offer.set.name, offer.set.cardmarket_expansion_id)}
        ),
      price: offer.price,
      cardmarket: offer.cardmarket,
      shop: offer.shop_name
    }
  end

  @impl true
  def blocks(%{cards: []}) do
    [
      {:lead,
       "U ponudama koje danas pratimo nema nijedne Pokémon karte na stanju, pa ni " <>
         "popisa najskupljih."}
    ]
  end

  def blocks(%{basis: :cardmarket} = data) do
    [
      {:lead, trend_lead(data)},
      {:h2, "Najskuplje karte po Cardmarketovu trendu"},
      {:p,
       "Danas nijedna trgovina iz popisa nema kartu na stanju, pa je popis poredan po " <>
         "Cardmarketovu trendu. Trend je referentna cijena za kartu, a ne cijena koju " <>
         "trgovina traži."},
      {:table, ["Karta", "Cardmarketov trend"], trend_table(data)},
      {:p,
       "Sve karte s cijenama, i one koje nisu u ovom popisu, vidiš na " <>
         ArticleText.link("popisu karata", data.cards_path) <> "."},
      value_block(data),
      trend_note(data)
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  def blocks(data) do
    ([
       {:lead, lead(data)},
       {:h2, "Najskuplje karte u ponudi"},
       {:p,
        "Popis je poredan po cijeni koju trgovina traži za kartu. Uz svaku kartu stoji set " <>
          "iz kojeg dolazi i Cardmarketov trend za istu kartu."},
       {:table, ["Karta i ponuda (bez dostave)", "Trend"], offer_table(data)}
     ] ++
       graded_blocks(data) ++
       [
         {:h2, "Što cijene u popisu znače"},
         {:p, price_meaning(data)},
         {:p,
          "Sve karte s cijenama, i one koje nisu u ovom popisu, vidiš na " <>
            ArticleText.link("popisu karata", data.cards_path) <> "."},
         value_block(data),
         {:note, offers_note(data)}
       ])
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{cards: [top | _]} = data) do
    trend =
      if top.cardmarket, do: " (Cardmarketov trend: #{Format.price(top.cardmarket)})", else: ""

    "Najskuplja Pokémon karta u ponudama koje pratimo je " <>
      ArticleText.link(top.name, top.path) <>
      " iz seta #{top.set}: #{Format.price(top.price)} u trgovini #{top.shop}, bez " <>
      "dostave#{trend}." <> shop_sentence(data)
  end

  defp trend_lead(%{cards: [top | _]}) do
    "Najviši Cardmarketov trend među kartama koje pratimo ima " <>
      ArticleText.link(top.name, top.path) <>
      " iz seta #{ArticleText.link(top.set, top.set_path)}: #{Format.price(top.price)}."
  end

  # The ranking is the market's own shops or the shops abroad that sell there;
  # `basis` says which, so the sentence does not have to assume one.
  defp shop_sentence(%{basis: :abroad, shops: shops}),
    do: " Sve karte u popisu prodaju trgovine izvan Hrvatske: #{name_list(shops)}."

  defp shop_sentence(%{basis: :shops, shops: shops}),
    do: " Ponude su iz trgovina: #{name_list(shops)}."

  defp shop_sentence(_no_offers), do: ""

  # Two cells on purpose: the table's last one cannot wrap, and a third is cut
  # off by the table's own scroll container on a phone. The offer, its shop and
  # the set share the wrapping cell; the trend takes the narrow one, so a phone
  # shows both.
  defp offer_table(%{cards: cards}) do
    Enum.map(cards, fn card ->
      [card_cell(card) <> offer_note(card), trend_cell(card.cardmarket)]
    end)
  end

  defp trend_table(%{cards: cards}) do
    Enum.map(cards, fn card -> [card_cell(card), Format.price(card.price)] end)
  end

  defp card_cell(card) do
    "#{ArticleText.link(card.name, card.path)} " <>
      "(#{ArticleText.link(card.set, card.set_path)})"
  end

  defp offer_note(card), do: " · #{Format.price(card.price)}, #{card.shop}"

  defp trend_cell(%Decimal{} = trend), do: Format.price(trend)
  defp trend_cell(_no_trend), do: "nije poznat"

  # Zero graded offers is a data gap, not a statement that no graded card
  # exists; a section about it would only tell a buyer what is not there.
  defp graded_blocks(%{graded: 0}), do: []

  defp graded_blocks(%{graded: count}) do
    [
      {:h2, "Ocijenjene karte"},
      {:p,
       "Ocijenjenih ponuda u kućištu je #{count}; ovaj popis ih ne uključuje. Njihove " <>
         "cijene vidiš na stranici karte."}
    ]
  end

  defp price_meaning(%{basis: :abroad}) do
    "Ponuda je tražena cijena trgovine izvan Hrvatske za samu kartu, bez dostave. " <>
      "Cardmarketov trend je referentna cijena za istu kartu, a ne cijena koju trgovina traži."
  end

  defp price_meaning(%{basis: :shops}) do
    "Ponuda je tražena cijena trgovine za samu kartu, bez dostave. Cardmarketov trend je " <>
      "referentna cijena za istu kartu, a ne cijena koju trgovina traži."
  end

  # The offers were read today; the trend is dated by its own table.
  defp offers_note(%{today: today, priced_on: %Date{} = priced_on}) do
    Format.sentence(
      "Ponude trgovina pročitane su #{Format.date(today)}. Cardmarketov trend je od " <>
        Format.date(priced_on) <> "."
    )
  end

  defp offers_note(%{today: today}) do
    Format.sentence("Ponude trgovina pročitane su #{Format.date(today)}.")
  end

  defp trend_note(%{priced_on: %Date{} = priced_on}) do
    {:note, Format.sentence("Cardmarketov trend je od #{Format.date(priced_on)}.")}
  end

  defp trend_note(_no_trend_day), do: false

  defp value_block(%{value_path: path}) when is_binary(path) do
    {:p,
     "Kako provjeriti vrijednost karte koju već imaš, pišemo u tekstu " <>
       ArticleText.link("Kako provjeriti vrijednost Pokémon karte", path) <> "."}
  end

  defp value_block(_no_article), do: false

  defp name_list([]), do: ""
  defp name_list([one]), do: one

  defp name_list(names),
    do: Enum.join(Enum.drop(names, -1), ", ") <> " i " <> List.last(names)
end
