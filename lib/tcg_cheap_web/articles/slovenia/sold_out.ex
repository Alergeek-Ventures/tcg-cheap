defmodule TcgCheapWeb.Articles.Slovenia.SoldOut do
  @moduledoc """
  Slovenia's "Zakaj so Pokémon karte razprodane": for every set whose booster
  is in stock somewhere among the shops the guide reads, whether a Slovenian
  shop has it today and at what price without delivery, or else the cheapest
  offer abroad delivered to Slovenia with its shop and country.

  Every figure is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market: the sets whose English single booster is in stock somewhere,
  the offers that stock it and the day each set was released. That read holds
  only sets with an in-stock booster, so it cannot show a set that has left
  every shelf, nor when it did; the lead and the note say so. Nothing here
  explains why stock is low, because the data does not.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :sold_out

  @impl true
  def slug, do: "zakaj-so-pokemon-karte-razprodane"

  @impl true
  def title(_data), do: "Zakaj so Pokémon karte razprodane?"

  @impl true
  def description(nil) do
    "Kateri seti imajo danes booster v slovenski trgovini in kateri le v tujini, " <>
      "po koliko in kdaj so izšli."
  end

  def description(%{count: 0}) do
    "Danes v ponudbi, ki jo beremo, ni nobenega boosterja; tabela se vrne z zalogo."
  end

  def description(%{count: count, domestic_count: domestic}) do
    "Danes " <>
      ArticleText.plural(count, ["je", "je", "sta", "so"]) <>
      " v ponudbi #{sets(count)}; v slovenski trgovini " <>
      domestic_clause(domestic, count) <> ". Cene in datumi izida."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Enum.map(page.sets, &row(region, &1))

    %{
      today: page.today,
      rows: rows,
      count: length(rows),
      domestic_count: Enum.count(rows, & &1.domestic),
      abroad_count: Enum.count(rows, & &1.abroad),
      products_path: Paths.page_path(region, :products),
      cards_path: Paths.page_path(region, :cards),
      booster_path: Paths.page_path(region, {:article, :booster_prices}),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  defp row(region, set) do
    summary = set.booster

    %{
      name: set.name,
      released_on: set.released_on,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      domestic: offer(summary.domestic, region.market),
      abroad: offer(summary.abroad, region.market)
    }
  end

  defp offer(nil, _market), do: nil

  defp offer(%{shop: key, price: price}, market) do
    %{
      price: price,
      shop: Shops.name(key),
      country: country(key, market)
    }
  end

  # A domestic price carries no delivery; only an offer abroad is delivered, so
  # only it names the country the parcel comes from.
  defp country(key, market) do
    if Shops.domestic?(key, market), do: nil, else: Format.ships_from(key)
  end

  @impl true
  def blocks(%{count: 0} = data) do
    [
      {:lead,
       "Danes v ponudbi, ki jo beremo, ni nobenega boosterja, zato tudi ne moremo " <>
         "pokazati, katerih setov v ponudbi ni. Ko se zaloga vrne, bo tabela spet tu."},
      {:h2, "Kaj lahko narediš"},
      {:list, steps(data)}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Kaj kaže današnja zaloga"},
      {:p, intro()},
      {:table, ["Cena in trgovina", "Set"], table_rows(data)},
      {:note, method()},
      releases(data),
      {:h2, "Kaj lahko narediš"},
      {:list, steps(data)}
    ]
    |> Enum.reject(&is_nil/1)
  end

  # The answer first: the title asks why, and the data cannot answer it; then
  # where each set's booster is today, by basis.
  defp lead(%{count: count, domestic_count: domestic}) do
    "Zakaj so karte razprodane, iz naših podatkov ne moremo povedati: vidimo le, " <>
      "kje je booster danes v ponudbi, ne pa tudi, katerih setov v ponudbi ni. " <>
      "V ponudbi " <>
      ArticleText.plural(count, ["je", "je", "sta", "so"]) <>
      " #{sets(count)}. V slovenski trgovini #{domestic_clause(domestic, count)}."
  end

  # "V slovenski trgovini …" for every mix of sets: all at home, all abroad,
  # or some in each.
  defp domestic_clause(domestic, count) do
    cond do
      domestic == 0 and count == 1 -> "ni nobenega; set je le v tujini"
      domestic == 0 -> "ni nobenega; vsi so le v tujini"
      domestic == count -> all_domestic(count)
      true -> some_domestic(domestic)
    end
  end

  defp all_domestic(1), do: "je ta set"
  defp all_domestic(2), do: "sta oba"
  defp all_domestic(3), do: "so vsi trije"
  defp all_domestic(4), do: "so vsi štirje"
  defp all_domestic(_count), do: "so vsi"

  defp some_domestic(1), do: "je eden; ostali so le v tujini"
  defp some_domestic(2), do: "sta dva; ostali so le v tujini"
  defp some_domestic(3), do: "so trije; ostali so le v tujini"
  defp some_domestic(4), do: "so štirje; ostali so le v tujini"
  defp some_domestic(count), do: "jih je #{Format.number(count)}; ostali so le v tujini"

  defp sets(1), do: "en set"
  defp sets(2), do: "dva seta"
  defp sets(3), do: "trije seti"
  defp sets(4), do: "štirje seti"

  defp sets(count) do
    "#{Format.number(count)} " <>
      ArticleText.plural(count, ["setov", "set", "seta", "seti"])
  end

  # The basis is stated once, here; each price cell repeats only its own label.
  defp intro do
    "Tabela kaže vsak set, ki ima danes booster v ponudbi pri trgovinah, ki jih " <>
      "beremo. V vsaki vrstici je cena v slovenski trgovini brez dostave in najnižja " <>
      "cena z dostavo v Slovenijo."
  end

  defp table_rows(data) do
    Enum.map(data.rows, fn row ->
      [offer_cell(row), ArticleText.link(row.name, row.path)]
    end)
  end

  defp offer_cell(row), do: domestic_part(row.domestic) <> "; " <> abroad_part(row.abroad)

  defp domestic_part(nil), do: "doma: ni v ponudbi"

  defp domestic_part(offer) do
    "doma: #{Format.price(offer.price)} brez dostave · #{offer.shop}"
  end

  defp abroad_part(nil), do: "v tujini: ni v ponudbi"

  defp abroad_part(%{country: nil} = offer) do
    "v tujini: #{Format.price(offer.price)} z dostavo · #{offer.shop}"
  end

  defp abroad_part(offer) do
    "v tujini: #{Format.price(offer.price)} z dostavo · #{offer.shop}, #{offer.country}"
  end

  defp method do
    "»Ni v ponudbi« pomeni, da tega boosterja pri trgovinah, ki jih beremo, danes ni. " <>
      "Setov, ki jih danes nima nobena od teh trgovin, tabela ne more prikazati, prav " <>
      "tako ne, kdaj so iz ponudbe izginili."
  end

  defp releases(%{rows: rows}) do
    released = Enum.filter(rows, &match?(%Date{}, &1.released_on))

    case released do
      [] ->
        nil

      [row] ->
        {:p,
         "Datum izida je iz kataloga: " <> row.name <> " " <> Format.date(row.released_on) <> "."}

      [first, second] ->
        {:p,
         "Datuma izida sta iz kataloga: " <>
           Enum.map_join([first, second], ", ", fn row ->
             row.name <> " " <> Format.date(row.released_on)
           end) <> "."}

      rows ->
        {:p,
         "Datumi izida so iz kataloga: " <>
           Enum.map_join(rows, ", ", fn row ->
             row.name <> " " <> Format.date(row.released_on)
           end) <> "."}
    end
  end

  defp steps(data) do
    [
      "Poglej, kaj je v trgovinah, ki jih beremo, na zalogi od seta, ki te zanima: " <>
        ArticleText.link("seznam izdelkov", data.products_path) <> ".",
      "Posamezne karte, ki jih potrebuješ, so na " <>
        ArticleText.link("seznamu kart", data.cards_path) <> ".",
      data.booster_path &&
        "Cene boosterjev po setih so v " <>
          ArticleText.link("pregledu cen boosterjev", data.booster_path) <> ".",
      data.shops_path &&
        "Kje kupovati, kakšna je dostava in kdaj velja carina, piše v " <>
          ArticleText.link("pregledu trgovin", data.shops_path) <> "."
    ]
    |> Enum.reject(&is_nil/1)
  end
end
