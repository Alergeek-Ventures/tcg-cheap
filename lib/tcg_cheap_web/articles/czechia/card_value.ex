defmodule TcgCheapWeb.Articles.Czechia.CardValue do
  @moduledoc """
  Czechia's "Jak zjistit cenu Pokémon karty?": how a reader finds a card in the
  guide and what its page prints — the shop's offer, the price verdict and the
  Cardmarket reference with delivery — and what the Czech shops' English stock
  costs today.

  Every figure comes from the guide's market-aware read,
  \`TcgCheap.Cards.Value.guide/1\`, for the region's market. A Cardmarket trend
  appears only as the reference it is, never as a shop price; the list's prices
  are the trend, which the article says.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Value
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "jak-zjistit-cenu-pokemon-karty"

  @impl true
  def title(_data), do: "Jak zjistit cenu Pokémon karty?"

  @impl true
  def description(_data) do
    "Jak zjistit cenu Pokémon karty: najdi ji podle jména nebo čísla, přečti " <>
      "nabídku obchodu, hodnocení ceny a cenu Cardmarketu na její stránce."
  end

  # The spread's own day; the page reads today's prices, so it changes daily.
  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    value = Value.guide(region.market)

    %{
      today: (value.spread && value.spread.on) || Date.utc_today(),
      basis: value.basis,
      spread: value.spread,
      cards_path: Paths.page_path(region, :cards),
      scanner_path: Paths.scanner(),
      expensive_path: TcgCheapWeb.Article.path(region, :expensive_cards),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  # No shop in the market sells singles: there is no offer to compare with, so
  # the page, like the list, has only the Cardmarket trend. This clause comes
  # before the empty spread, which is also nil for this basis.
  @impl true
  def blocks(%{basis: :cardmarket} = data) do
    [
      {:lead,
       "České obchody kusové karty neprodávají, takže stránka karty ukáže jen " <>
         "trend Cardmarketu v korunách. Stejný trend má i seznam karet."},
      {:p, "Seznam karet s trendy " <> cards_link(data) <> "."}
    ] ++ where_section(data)
  end

  def blocks(%{spread: nil} = data) do
    [
      {:lead,
       "V našich datech dnes nemá cenu žádná karta z českých obchodů. Ceny se " <>
         "obnovují každý den."},
      {:p, "Seznam karet s cenami " <> cards_link(data) <> "."}
    ] ++ where_section(data)
  end

  def blocks(data) do
    [{:lead, lead(data)}] ++
      find_section(data) ++
      page_section(data) ++
      trend_section(data) ++
      prices_section(data) ++
      expensive_link(data) ++
      where_section(data)
  end

  defp lead(_data) do
    "Cenu karty zjistíš na její stránce: ukáže nejnižší nabídku obchodu skladem, " <>
      "k ní hodnocení ceny a vedle cenu z Cardmarketu včetně dopravy. Když kartu nikdo " <>
      "nemá, zůstane jen trend Cardmarketu v korunách."
  end

  defp find_section(data) do
    [
      {:h2, "Jak kartu najít"},
      {:p,
       "Napiš do hledání jméno karty nebo číslo, které má vytištěné. Stejné jméno " <>
         "má víc karet, proto vybírej podle edice a čísla na kartě." <>
         scanner_sentence(data)},
      {:p,
       "Jazyk a stav karty mění cenu. Stav i variantu nabídky stránka ukazuje, jazyk " <>
         "karty ne, proto si ho ověř v obchodě."}
    ]
  end

  defp scanner_sentence(%{scanner_path: nil}), do: ""

  defp scanner_sentence(%{scanner_path: path}) do
    " Na telefonu kartu pozná i " <>
      ArticleText.link("skener kamerou", path) <> "."
  end

  # What the card page prints, which differs by where its prices come from.
  defp page_section(%{basis: :shops}) do
    [
      {:h2, "Co stránka karty ukazuje"},
      {:p,
       "Nahoře ukazuje nejnižší nabídku českého obchodu skladem a hodnocení, jestli " <>
         "je cena dobrá, třeba „Dobrá cena“. Vedle ní je cena z Cardmarketu včetně " <>
         "dopravy: jedna cena pro všechny jazyky a stavy, proto se od nabídky obchodu liší. " <>
         "Cena českého obchodu je bez dopravy, u zahraničního obchodu vidíš cenu karty " <>
         "a dopravu vedle ní."},
      {:note,
       "Hodnocení porovnává nabídku s cenou na Cardmarketu včetně dopravy i bez ní: " <>
         "dobrá cena je alespoň o 5 % nižší než obě, běžná nejvýš o 10 % vyšší než cena " <>
         "s dopravou, vyšší je drahá. Porovnáváme negradované karty; u anglické karty ve " <>
         "stavu NM může být cena na Cardmarketu vyšší. Variantu a stav si ověř v obchodě."}
    ]
  end

  defp page_section(%{basis: :abroad}) do
    [
      {:h2, "Co stránka karty ukazuje"},
      {:p,
       "Nahoře ukazuje nejnižší nabídku zahraničního obchodu skladem a hodnocení, " <>
         "jestli je cena dobrá. Cena je za kartu bez dopravy a dopravu do Česka vidíš " <>
         "vedle ní; vedle ní je i cena z Cardmarketu včetně dopravy, jedna cena pro " <>
         "všechny jazyky a stavy."}
    ]
  end

  defp trend_section(_data) do
    [
      {:h2, "Když kartu nikdo nemá skladem"},
      {:p,
       "Stránka ji ocení jen trendem Cardmarketu v korunách: je to cena trhu, ne " <>
         "nabídka, kterou si hned koupíš. Seznam karet ukazuje trend u každé karty, " <>
         "takže cena v seznamu a nabídka na stránce karty se mohou lišit."}
    ]
  end

  defp prices_section(%{spread: %{over_count: 1} = spread} = data) do
    [
      {:h2, "Kolik karty v Česku stojí"},
      {:p, scope_sentence(spread, data) <> over_one(spread)},
      {:p, stock_note(data)}
    ]
  end

  defp prices_section(%{spread: %{over_count: _} = spread} = data) do
    [
      {:h2, "Kolik karty v Česku stojí"},
      {:p, scope_sentence(spread, data) <> over_many(spread)},
      {:p, stock_note(data)}
    ]
  end

  defp scope_sentence(spread, data) do
    "Z " <>
      Format.number(spread.count) <>
      " anglických karet " <>
      shops_phrase(data) <>
      " stojí polovina " <>
      Format.price(spread.median) <>
      " nebo méně a devět z deseti stojí " <>
      Format.price(spread.ninetieth) <>
      " nebo méně."
  end

  defp shops_phrase(%{basis: :shops}), do: "skladem v českých obchodech"
  defp shops_phrase(%{basis: :abroad}), do: "nabízených zahraničními obchody"

  defp over_one(spread) do
    " Víc než " <>
      Format.whole_price(spread.over) <>
      " stojí jedna karta, a to " <> Format.price(spread.max) <> "."
  end

  defp over_many(%{over_count: 0, max: max}),
    do: " Nejdražší karta stojí " <> Format.price(max) <> "."

  defp over_many(spread) do
    " Víc než " <>
      Format.whole_price(spread.over) <>
      " stojí " <>
      Format.cards(spread.over_count) <>
      "; nejdražší z nich stojí " <> Format.price(spread.max) <> "."
  end

  # The figures are one stock's, not an estimate of the reader's card.
  defp stock_note(%{basis: :shops}),
    do:
      "Je to cena skladu českých obchodů, ne odhad hodnoty tvojí karty: rozhoduje stav, jazyk a varianta."

  defp stock_note(_data),
    do:
      "Je to cena skladu obchodů, ne odhad hodnoty tvojí karty: rozhoduje stav, jazyk a varianta."

  defp expensive_link(%{expensive_path: nil}), do: []

  defp expensive_link(%{expensive_path: path}) do
    [
      {:p,
       "Nejdražší karty v našich datech vypisuje " <>
         ArticleText.link("samostatný článek", path) <> "."}
    ]
  end

  defp cards_link(%{cards_path: nil}), do: "na stránce karet"
  defp cards_link(%{cards_path: path}), do: ArticleText.link("na stránce karet", path)

  defp where_section(%{where_to_buy_path: nil}), do: []

  defp where_section(%{where_to_buy_path: path}) do
    [
      {:p,
       "Kde karty koupit, včetně dopravy a kusových karet, shrnuje " <>
         ArticleText.link("článek o nákupech", path) <> "."}
    ]
  end
end
