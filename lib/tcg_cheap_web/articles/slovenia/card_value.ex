defmodule TcgCheapWeb.Articles.Slovenia.CardValue do
  @moduledoc """
  Slovenia's "Koliko je vredna Pokémon karta?": what today's stock actually
  costs, how those prices spread, and how to check one card against them.

  The figures are today's, from `TcgCheap.Cards.Value.guide/1` for the region's
  market: every English card in stock once, at its cheapest offer, with the
  spread of those prices. The read's `basis` says whose shops the prices are,
  and the article words each basis separately: a market with no singles shop
  of its own prices the cards of the shops abroad that deliver there. A nil
  spread has three different causes (no shop selling singles, no stock, no
  rate), and the page says which one the read reports.

  The page does not explain what makes a card valuable: the read has no such
  fact, so the section that would have promised it is gone and the prose only
  says how the table counts and what the site does show elsewhere.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Value
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "koliko-je-vredna-pokemon-karta"

  @impl true
  def title(_data), do: "Koliko je vredna Pokémon karta?"

  @impl true
  def description(nil) do
    "Koliko je vredna Pokémon karta: cene iz današnje ponudbe in kako preveriš " <>
      "svojo karto."
  end

  def description(%{median: %Decimal{} = median}) do
    "Mediana cene posamezne karte v ponudbi je #{Format.price(median)}. Kako " <>
      "preveriš svojo karto."
  end

  def description(_no_prices) do
    "Koliko je vredna Pokémon karta: cene iz današnje ponudbe in kako preveriš " <>
      "svojo karto."
  end

  @impl true
  def updated_on(%{on: on}), do: on
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, now) do
    guide = Value.guide(region.market)

    guide.spread
    |> summary(guide.scale, now)
    |> Map.merge(%{
      basis: guide.basis,
      cards_path: Paths.page_path(region, :cards),
      expensive_path: Paths.page_path(region, {:article, :expensive_cards}),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    })
  end

  # The figures the spread carries, each of them absent when the market has no
  # single card to price.
  defp summary(spread, scale, now) do
    %{
      on: spread_on(spread, now),
      spread: spread,
      scale: scale,
      count: field(spread, :count),
      median: field(spread, :median),
      ninetieth: field(spread, :ninetieth),
      max: field(spread, :max),
      over: field(spread, :over),
      over_count: field(spread, :over_count),
      bins: bins(spread),
      top_bin: top_bin(spread)
    }
  end

  defp spread_on(%{on: on}, _now), do: on
  defp spread_on(_no_spread, now), do: DateTime.to_date(now)

  defp field(nil, _key), do: nil
  defp field(spread, key), do: Map.get(spread, key)

  defp bins(nil), do: []

  defp bins(spread) do
    spread.bins
    |> Enum.reject(&(&1.count == 0))
    |> Enum.map(&%{label: range_label(&1), count: &1.count})
  end

  defp top_bin(nil), do: nil

  defp top_bin(spread) do
    spread.bins
    |> Enum.reject(&(&1.count == 0))
    |> Enum.max_by(& &1.count, fn -> nil end)
    |> case do
      nil -> nil
      bin -> %{label: range_label(bin), count: bin.count}
    end
  end

  defp range_label(%{from: 0, to: nil}), do: "vse cene"

  defp range_label(%{to: nil, from: from}),
    do: "od #{Format.price(Decimal.new(from))}"

  defp range_label(%{from: 0, to: to}),
    do: "pod #{Format.price(Decimal.new(to))}"

  defp range_label(%{from: from, to: to}),
    do: Format.price_range(Decimal.new(from), Decimal.new(to))

  @impl true
  def blocks(%{spread: nil, basis: basis} = data) do
    [
      {:lead, no_prices(data, basis)},
      {:p, what_the_site_shows()},
      links(data)
    ]
    |> Enum.flat_map(&List.wrap/1)
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Kaj kaže današnja ponudba"},
      {:p, stock_intro(data)},
      {:table, ["Cenovni razred", "Kart"], bin_rows(data)},
      {:note, "Meja razreda pripada višjemu razredu: 1,00 € je v razredu 1,00 €–2,00 €."},
      {:p, counting()},
      {:h2, "Kako preveriš svojo karto"},
      {:list, checks(data)},
      links(data)
    ]
    |> Enum.flat_map(&List.wrap/1)
  end

  # The answer first: the middle of today's prices and the rare dear card.
  defp lead(data) do
    "V današnji ponudbi " <>
      ArticleText.plural(data.count, ["je", "je", "sta", "so"]) <>
      " #{Format.number(data.count)} " <>
      ArticleText.plural(data.count, ["kart", "karta", "karti", "karte"]) <>
      ", vsaka pri svoji najcenejši ponudbi. Mediana je #{Format.price(data.median)}, " <>
      "devet od desetih kart pa ni dražjih od #{Format.price(data.ninetieth)}. " <>
      "Najdražja karta stane #{Format.price(data.max)}." <>
      first_sentence(data.basis)
  end

  defp first_sentence(:cardmarket) do
    " Cene so trend na Cardmarketu, ker v naših podatkih ni posameznih kart v " <>
      "ponudbi trgovin, ki jih beremo."
  end

  defp first_sentence(:abroad) do
    " V naših podatkih danes ni posameznih kart slovenskih trgovin, zato so to " <>
      "cene trgovin v tujini, ki pošiljajo v Slovenijo; dostava ni všteta."
  end

  defp first_sentence(:shops) do
    " To so cene ponudb slovenskih trgovin, ki prodajajo posamezne karte."
  end

  defp no_prices(%{basis: :cardmarket}, :cardmarket) do
    "Danes v naših podatkih ni posameznih kart v ponudbi trgovin, ki jih beremo, " <>
      "zato o vrednosti karte iz naše ponudbe ne moremo povedati ničesar."
  end

  defp no_prices(%{scale: nil}, _basis) do
    "Danes razpona cen ne moremo pokazati, ker nimamo pretvorbenega tečaja, s " <>
      "katerim bi cene preračunali v evre."
  end

  defp no_prices(_data, _basis) do
    "Danes v naših podatkih ni posameznih kart v ponudbi, zato razpona cen ne " <>
      "moremo pokazati."
  end

  # What a reader without a spread can still open: the card page and the list.
  defp what_the_site_shows do
    "Stran karte pokaže ponudbe trgovin s stanjem karte in dostavo ter trend na " <>
      "Cardmarketu; seznam kart kaže le trend."
  end

  defp stock_intro(%{top_bin: %{label: label, count: count}} = data) do
    "Tabela razdeli današnje cene v razrede. Največ kart je v razredu #{label}: " <>
      "#{Format.number(count)}. " <> over_sentence(data)
  end

  defp over_sentence(%{over: over, over_count: 0}) do
    "Nobena karta ni dražja od #{Format.price(Decimal.new(over))}."
  end

  defp over_sentence(%{over: over, over_count: count}) do
    "Kart, dražjih od #{Format.price(Decimal.new(over))}, je #{Format.number(count)}."
  end

  defp bin_rows(data) do
    Enum.map(data.bins, fn bin -> [bin.label, Format.number(bin.count)] end)
  end

  # How the table counts, and whose prices they are: two facts, one paragraph.
  defp counting do
    "Vsaka karta šteje enkrat, pri svoji najcenejši ponudbi; stanja karte tabela ne " <>
      "loči. Cene so za angleške karte; cene kart v drugem jeziku niso zajete, zato " <>
      "jih ne primerjaj s temi številkami."
  end

  defp checks(_data) do
    [
      "Poišči na dnu karte številko (npr. 205/165) in simbol seta.",
      "Odpri stran karte: tam so ponudbe trgovin (dostava je ob ponudbi) in " <>
        "trend na Cardmarketu, ki velja za vse jezike in stanja. Seznam kart kaže " <>
        "le trend.",
      "Preveri stanje karte pri ponudbi na strani karte; naša tabela stanja ne loči.",
      "Če je karta ocenjena, je v ohišju in njena cena ni v tej tabeli."
    ]
  end

  defp links(data) do
    parts =
      [
        data.expensive_path &&
          "Katerih deset kart je danes najdražjih, piše v " <>
            ArticleText.link("seznamu najdražjih kart", data.expensive_path) <> ".",
        data.shops_path &&
          "Povezavo na pravila vračila pri nakupu na daljavo najdeš v " <>
            ArticleText.link("pregledu trgovin", data.shops_path) <> "."
      ]
      |> Enum.reject(&is_nil/1)

    case parts do
      [] -> nil
      parts -> {:p, Enum.join(parts, " ")}
    end
  end
end
