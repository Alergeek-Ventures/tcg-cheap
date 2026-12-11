defmodule TcgCheapWeb.Articles.Czechia.ExpensiveCards do
  @moduledoc """
  Czechia's "Nejdražší Pokémon karty": the dearest single cards in stock in the
  market's shops today, at the prices their card pages print, next to the
  Cardmarket trend where one is known.

  The ranking is \`TcgCheap.Cards.Priciest.market/2\` for the region's market;
  \`TcgCheap.Cards.Graded.graded/2\` says how many of the market's offers are
  graded slabs and how many are raw cards, and
  \`TcgCheap.Sealed.ShopDirectory.directory/1\` which shops sell singles at all.
  A Cardmarket trend is quoted only as the reference it is. Where the market's
  shops have no singles, the article says so instead of ranking trends.

  The shops behind the table are read from the table's own rows, not from the
  directory: a foreign shop's price includes the delivery to the region while a
  home shop's does not (see \`TcgCheap.Cards.Guide.compared_query/2\`).
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Guide, Priciest}
  alias TcgCheap.Sealed.{ShopDirectory, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @rows 10

  # The other Czech shops that sell singles were opened and read on this day;
  # the ranking's prices carry their own, daily date.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "nejdrazsi-pokemon-karty"

  @impl true
  def title(_data), do: "Nejdražší Pokémon karty v našich datech"

  @impl true
  def description(nil) do
    "Nejdražší Pokémon karty skladem: ceny, edice a trend Cardmarketu v našich " <>
      "datech."
  end

  # A row's price is a shop's only while the ranking has shop rows: on the
  # Cardmarket basis the same field is a trend, which is no shop's price.
  def description(%{basis: :shops, rows: [first | _]}) do
    "Nejdražší karta skladem je #{first.name} za #{Format.price(first.price)}. " <>
      "Přehled nejdražších karet v našich datech s cenami a edicemi."
  end

  def description(_no_rows) do
    "Nejdražší Pokémon karty skladem: ceny, edice a trend Cardmarketu v našich " <>
      "datech."
  end

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    priciest = Priciest.market(region.market, limit: @rows)
    graded = Graded.graded(region.market)
    directory = ShopDirectory.directory(region.market)

    singles = Enum.filter(directory.shops, &(&1.singles.in_stock > 0))
    rows = rows(priciest.cards, region)

    %{
      today: priciest.on,
      basis: priciest.basis,
      rows: rows,
      shop_keys: rows |> Enum.map(& &1.shop) |> Enum.uniq(),
      shop_names: rows |> Enum.map(& &1.shop_name) |> Enum.uniq(),
      all_domestic?: Enum.all?(rows, & &1.domestic?),
      raw: graded.raw,
      graded: graded.graded,
      domestic: length(directory.shops),
      singles_count: length(singles),
      singles_names: Enum.map(singles, & &1.name),
      facts_checked_on: @facts_checked_on,
      cards_path: Paths.page_path(region, :cards),
      card_value_path: TcgCheapWeb.Article.path(region, :card_value)
    }
  end

  defp rows(cards, region) do
    Enum.map(cards, fn row ->
      path = Guide.path(row.card, row.set.name, row.set.cardmarket_expansion_id)

      %{
        name: row.card.name,
        set: row.set.name,
        price: row.price,
        shop: row.shop,
        shop_name: row.shop_name,
        domestic?: Shops.domestic?(row.shop, region.market),
        cardmarket: row.cardmarket,
        path: Paths.localize(region, path)
      }
    end)
  end

  @impl true
  def blocks(%{basis: :cardmarket} = data) do
    [
      {:lead,
       "Kusové karty dnes nemá skladem žádný obchod, který sledujeme, takže " <>
         "nejdražší karty u nás nekoupíš. Na stránce karty vidíš jen trend " <>
         "Cardmarketu v korunách."},
      {:p, "Seznam karet s trendy " <> cards_link(data) <> "."}
    ] ++ value_section(data)
  end

  def blocks(%{rows: []} = data) do
    [
      {:lead, "Dnes nemá v našich datech cenu žádná karta z českých obchodů."},
      {:p, "Seznam karet " <> cards_link(data) <> "."}
    ] ++ value_section(data)
  end

  def blocks(data) do
    [{:lead, lead(data)}] ++
      table_section(data) ++
      thin_section(data) ++
      trend_section(data) ++
      value_section(data) ++
      [
        {:h2, "Zdroje"},
        {:sources,
         [
           {"Gengar.cz: kusové karty", "https://www.gengar.cz/kusove-karty"},
           {"Cardstore.cz: Pokémon kusové karty", "https://www.cardstore.cz/pokemon-singles/"},
           {"Zardo Cards: kusové Pokémon karty", "https://www.zardo.cards/kusove-karty-pokemon"}
         ]}
      ]
  end

  defp lead(%{rows: [first | _]} = data) do
    "Nejdražší karta v našich datech je #{first.name} z edice #{first.set}: " <>
      "#{Format.price(first.price)} v obchodě #{first.shop_name}." <>
      single_shop_note(data)
  end

  # With one shop behind every row the shop column would repeat one name, so the
  # lead says it once instead.
  defp single_shop_note(%{shop_keys: [_shop]}), do: " Celá tabulka je od tohoto obchodu."
  defp single_shop_note(_data), do: ""

  defp table_section(%{rows: rows} = data) do
    several? = length(data.shop_keys) > 1

    [
      {:h2, "Deset nejdražších karet"},
      {:table, ["Karta", "Edice", "Cena"],
       Enum.map(rows, fn row ->
         [ArticleText.link(row.name, row.path), row.set, price_cell(row, several?)]
       end)},
      {:note, delivery_note(data) <> graded_note(data)}
    ]
  end

  defp price_cell(row, true), do: Format.price(row.price) <> " · " <> row.shop_name
  defp price_cell(row, false), do: Format.price(row.price)

  defp delivery_note(%{all_domestic?: true}), do: "Ceny jsou za kartu, bez dopravy."

  # A foreign shop's price includes the delivery only when the card has a home
  # offer in stock (Guide.compared_query/2); a card only shops abroad have is
  # priced at the item price, with the delivery beside it on the card's page.
  defp delivery_note(%{rows: rows}) do
    if Enum.any?(rows, & &1.domestic?) do
      "Cena českého obchodu je za kartu bez dopravy. U zahraničního obchodu ji " <>
        "počítáme s dopravou do Česka; když kartu nemá skladem český obchod, je to " <>
        "cena za kartu; dopravu uvádí stránka karty zvlášť."
    else
      "Ceny jsou za kartu; dopravu do Česka uvádí stránka karty zvlášť."
    end
  end

  # A grading company's holder is not what a collector's card is worth, so the
  # ranking keeps raw cards and mentions the graded ones in one clause.
  defp graded_note(%{graded: 0}),
    do: " Gradované karty (v pouzdře) dnes nemá skladem žádný obchod, proto v tabulce nejsou."

  defp graded_note(%{graded: graded, raw: raw}) do
    " Gradované karty (v pouzdře) v tabulce nejsou: obchody jich mají skladem " <>
      Format.number(graded) <>
      ", surových karet #{Format.number(raw)}."
  end

  defp thin_section(data) do
    [
      {:h2, "Proč je žebříček krátký"},
      {:p,
       "Žebříček počítá jen anglické karty, které dnes mají skladem sledované " <>
         "obchody. Kusové karty " <>
         singles_sentence(data) <>
         " Další čeští prodejci kusové karty prodávají, například Gengar.cz, " <>
         "Cardstore.cz a Zardo Cards, ale v žebříčku nejsou: počítáme jen obchody, " <>
         "které sledujeme."},
      {:note,
       "Údaj o dalších obchodech jsme ověřili " <>
         Format.date(data.facts_checked_on) <> "."}
    ]
  end

  defp singles_sentence(%{singles_count: 1, singles_names: [name], domestic: domestic}),
    do: "prodává jediný z #{Format.number(domestic)} českých obchodů, které sledujeme: #{name}."

  defp singles_sentence(%{singles_count: 0, domestic: domestic}),
    do: "neprodává žádný z #{Format.number(domestic)} českých obchodů, které sledujeme."

  defp singles_sentence(%{singles_count: count, singles_names: names, domestic: domestic}) do
    "#{count_verb(count)} #{Format.shops(count)} z #{Format.number(domestic)} českých " <>
      "obchodů, které sledujeme (#{Enum.join(names, ", ")})."
  end

  # 2–4 take the plural verb, 1 and 5+ the singular.
  defp count_verb(count) when count in 2..4, do: "prodávají"
  defp count_verb(_count), do: "prodává"

  defp trend_section(%{rows: all_rows}) do
    compared = Enum.filter(all_rows, &known_trend?/1)

    case compared do
      [] ->
        []

      rows ->
        [
          {:h2, "Cena obchodu a trend Cardmarketu"},
          {:p,
           Enum.map_join(rows, " ", &trend_sentence/1) <>
             missing_trend_sentence(length(all_rows), length(compared))},
          {:note, "Trend je přepočet Cardmarketu do korun bez dopravy, ne cena obchodu."}
        ]
    end
  end

  defp known_trend?(row),
    do: row.cardmarket != nil and not Decimal.equal?(row.price, row.cardmarket)

  defp trend_sentence(row) do
    "#{row.name}: #{Format.price(row.price)} v obchodě #{row.shop_name}, trend " <>
      "Cardmarketu #{Format.price(row.cardmarket)}."
  end

  defp missing_trend_sentence(count, count), do: ""

  defp missing_trend_sentence(_all, _compared),
    do: " U ostatních karet v tabulce je trend stejný jako cena obchodu, nebo ho neznáme."

  defp value_section(%{card_value_path: nil} = data) do
    [{:p, "Seznam karet s trendy je " <> cards_link(data) <> "."}]
  end

  defp value_section(%{card_value_path: path} = data) do
    [
      {:p,
       "Jak se cena karty čte, včetně trendu Cardmarketu, popisuje " <>
         ArticleText.link("článek o zjištění ceny", path) <>
         ". Seznam karet s trendy je " <> cards_link(data) <> "."}
    ]
  end

  defp cards_link(%{cards_path: nil}), do: "na stránce karet"
  defp cards_link(%{cards_path: path}), do: ArticleText.link("na stránce karet", path)
end
