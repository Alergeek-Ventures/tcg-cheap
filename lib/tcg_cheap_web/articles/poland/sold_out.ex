defmodule TcgCheapWeb.Articles.Poland.SoldOut do
  @moduledoc """
  Poland's "Które boostery Pokémon są dostępne dziś?": the sets whose English
  booster some shop sells today, at what price and where, the newest set's
  products with a stored photo, the Polish shops that have stock, and the
  release dates of the newest and oldest set still in offer.

  Every figure is today's, read at render time from
  `TcgCheap.Sealed.BoosterGuide.guide/1`,
  `TcgCheapWeb.Article.Rows.where_to_buy/2` and
  `TcgCheapWeb.Article.Rows.booster_prices/1` for the region's market. The
  guide lists only the sets with an in-stock booster somewhere, so the page
  shows which sets are in today's offer and at what price, never which sets are
  sold out nor when they left the shelves: the lead says the page sees only
  today's stock. The bars carry Polish item prices only, so one bar is never a
  delivered abroad price next to a home one. The tiles are the newest set's
  products with a stored photo.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  # The page lists every Polish shop with stock, so its shop chip and its rows
  # count the same shops.
  @shop_rows 50

  # The same two wordings the buying guide passes to the shared layout, so a
  # shop's blank delivery column reads the same on both pages.
  @delivery_text %{delivery_from: "od %{price}", delivery_unknown: "ceny dostawy nie znamy"}
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @impl true
  def topic, do: :sold_out

  @impl true
  def slug, do: "dlaczego-karty-pokemon-sa-wyprzedane"

  @impl true
  def title(_data), do: "Które boostery Pokémon są dostępne dziś?"

  @impl true
  def description(nil) do
    "Które boostery Pokémon są dostępne dziś: zestawy z boosterem w polskich sklepach, " <>
      "ceny i sklepy z towarem."
  end

  def description(%{count: 0}) do
    "Dziś w sklepach, które czytamy, nie ma boostera w ofercie; strona pokaże ceny " <>
      "i sklepy, gdy towar wróci."
  end

  def description(%{domestic_count: 0} = data) do
    "Dziś żaden polski sklep nie ma boostera; " <>
      sets(data.abroad_only) <>
      " " <>
      have(data.abroad_only) <>
      " go tylko za granicą, w cenie z dostawą do Polski."
  end

  def description(data) do
    sets(data.domestic_count) <>
      " " <>
      have(data.domestic_count) <>
      " dziś booster w polskim sklepie. Ceny w tych sklepach, sklepy z towarem " <>
      "i produkty najnowszego zestawu."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    buy = Rows.where_to_buy(region, shops: @shop_rows)
    booster = Rows.booster_prices(region)

    domestic = Enum.filter(page.boosters, & &1.domestic)
    dates = release_dates(page.sets)

    %{
      today: page.today,
      count: length(page.boosters),
      domestic_count: length(domestic),
      abroad_only: Enum.count(page.boosters, &(is_nil(&1.domestic) and &1.abroad)),
      chips: chips(length(page.boosters), booster.cheapest, buy.stocked, dates),
      bars: bars(domestic, region),
      shops: shop_rows(buy.shops),
      tiles: tiles(booster.products),
      newest: booster.newest,
      dates: dates,
      booster_path: Paths.page_path(region, {:article, :booster_prices}),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  @impl true
  def cover(%{tiles: tiles}) do
    case Enum.find_value(tiles, & &1.image) do
      nil -> %{schematic: %{kind: :sealed, description: ""}}
      picture -> %{picture: picture}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(%{count: 0} = data) do
    [
      {:lead,
       "Dziś w sklepach, które czytamy, nie ma w ofercie żadnego boostera, więc nie ma " <>
         "czego pokazać. Gdy towar wróci, strona pokaże ceny i sklepy, które go mają."},
      {:p, links(data)}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:chips, data.chips},
      products_section(data),
      bars_section(data),
      shops_section(data),
      dates_section(data),
      {:p, links(data)},
      {:note, method()}
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  # The answer first: today's offer, then what the page shows under it. The
  # data sees today's stock only, so the lead says that once and promises only
  # the blocks the read actually fills.
  defp lead(data) do
    first =
      cond do
        data.domestic_count == 0 ->
          "Dziś żaden polski sklep nie ma boostera; " <>
            sets(data.abroad_only) <>
            " " <> have(data.abroad_only) <> " go tylko za granicą, w cenie z dostawą do Polski."

        data.domestic_count == data.count ->
          sets(data.count) <>
            " " <> have(data.count) <> " dziś booster w polskim sklepie."

        data.abroad_only > 0 ->
          sets(data.domestic_count) <>
            " " <>
            have(data.domestic_count) <>
            " dziś booster w polskim sklepie; " <>
            sets(data.abroad_only) <>
            " " <> have(data.abroad_only) <> " go tylko za granicą, w cenie z dostawą do Polski."

        true ->
          sets(data.domestic_count) <>
            " " <> have(data.domestic_count) <> " dziś booster w polskim sklepie."
      end

    first <> " " <> promise(data) <> " Widzimy tylko dzisiejszy stan sklepów."
  end

  defp promise(%{domestic_count: 0, tiles: []}) do
    "Ceny z dostawą do Polski są w przeglądzie cen boosterów."
  end

  defp promise(%{domestic_count: 0}) do
    "Poniżej produkty najnowszego zestawu z ceną z dostawą do Polski."
  end

  defp promise(%{tiles: []}) do
    "Poniżej ceny w tych sklepach i sklepy z towarem."
  end

  defp promise(_data) do
    "Poniżej ceny w tych sklepach, sklepy z towarem i produkty najnowszego zestawu."
  end

  # Every chip a different fact: how many sets have a booster, the cheapest
  # one, how many Polish shops have stock, and when the newest set came out.
  defp chips(0, _cheapest, _stocked, _dates), do: []

  defp chips(count, cheapest, stocked, dates) do
    [
      count_chip(count),
      cheapest_chip(cheapest),
      shops_chip(stocked),
      newest_chip(dates)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp count_chip(count) do
    %{
      label: "Zestawy z boosterem",
      value: Format.number(count),
      caption:
        plural(count, [
          "zestaw ma dziś booster w ofercie",
          "zestawy mają dziś booster w ofercie",
          "zestawów ma dziś booster w ofercie"
        ]),
      detail: nil
    }
  end

  defp cheapest_chip(nil), do: nil

  # The read prefers a Polish shop's offer and falls back to one abroad at its
  # delivered price, so the chip's label names the scope it compares within.
  defp cheapest_chip(offer) do
    %{
      label: "Najtańszy booster" <> scope(offer.basis),
      value: Format.price(offer.price),
      caption: offer.set,
      detail: Shops.name(offer.shop)
    }
  end

  defp scope(:abroad), do: " z dostawą do Polski"
  defp scope(_domestic), do: " w polskich sklepach"

  defp shops_chip(stocked) do
    %{
      label: "Sklepy z towarem",
      value: Format.number(stocked),
      caption:
        plural(stocked, [
          "polski sklep z produktami",
          "polskie sklepy z produktami",
          "polskich sklepów z produktami"
        ]),
      detail: nil
    }
  end

  defp newest_chip([]), do: nil

  defp newest_chip({name, day, _oldest_name, _oldest_day}) do
    %{
      label: "Premiera najnowszego zestawu",
      value: Format.date(day),
      caption: name,
      detail: nil
    }
  end

  defp basis_note(:abroad), do: "z dostawą do Polski"
  defp basis_note(_domestic), do: "bez dostawy"

  # One bar a set, Polish item prices only: a delivered abroad price would make
  # two bars incomparable.
  defp bars(domestic, region) do
    dearest = domestic |> Enum.map(& &1.domestic.price) |> Enum.max(Decimal, fn -> nil end)

    Enum.map(domestic, fn %{product: product, domestic: offer} ->
      %{
        label: product.set_name,
        path: Paths.page_path(region, {:product, product.slug}),
        value: Format.price(offer.price),
        note: Shops.name(offer.shop),
        share: share(offer.price, dearest)
      }
    end)
  end

  defp share(price, dearest) when is_struct(dearest, Decimal) do
    if Decimal.compare(dearest, 0) == :gt,
      do: price |> Decimal.div(dearest) |> Decimal.to_float(),
      else: 0
  end

  defp share(_price, _none), do: 0

  defp bars_section(%{bars: []}), do: nil

  defp bars_section(data) do
    [
      {:h2, "Ceny boosterów w polskich sklepach"},
      {:p,
       "Podane ceny to ceny boosterów w polskich sklepach, bez dostawy; obok " <>
         "każdego zestawu jest sklep, który go sprzedaje."},
      {:bars, data.bars}
    ]
  end

  defp products_section(%{tiles: []}), do: nil

  defp products_section(data) do
    [
      {:h2, "Najnowszy zestaw w ofercie"},
      {:products, data.tiles},
      {:caption, newest_caption(data)}
    ]
  end

  # The row holds only products whose shop publishes a packaging photo, so the
  # caption says what the reader is comparing and on what price basis.
  defp newest_caption(%{newest: nil}) do
    "Produkty ze zdjęciem opakowania. Cena polskiego sklepu jest bez dostawy, " <>
      "sklepu z zagranicy – z dostawą do Polski."
  end

  defp newest_caption(%{newest: newest}) do
    newest <>
      ": produkty ze zdjęciem opakowania. Cena polskiego sklepu jest bez dostawy, " <>
      "sklepu z zagranicy – z dostawą do Polski."
  end

  defp shops_section(%{shops: []}), do: nil

  defp shops_section(data) do
    [
      {:h2, "Polskie sklepy z towarem"},
      {:p,
       "Stan obejmuje wszystkie zapieczętowane produkty, nie tylko boostery; dostawa to " <>
         "najniższa cena dostawy, jaką podaje sklep."},
      {:shops, data.shops, %{more: @shops_more}}
    ]
  end

  defp shop_rows(shops) do
    Enum.map(shops, fn row ->
      %{
        key: row.key,
        name: row.name,
        url: row.url,
        note: stock_note(row),
        delivery: Layouts.delivery_price(row, @delivery_text),
        delivery_known?: row.delivery_from != nil
      }
    end)
  end

  defp stock_note(row) do
    stock =
      Format.number(row.in_stock) <>
        " " <>
        plural(row.in_stock, [
          "produkt na stanie",
          "produkty na stanie",
          "produktów na stanie"
        ])

    case row.free_from do
      nil -> stock
      %Decimal{} = free -> stock <> " · darmowa dostawa od " <> Format.price(free)
    end
  end

  # The newest set's products with a stored photo, in a full row's count: two
  # on a phone, four when there are that many.
  defp tiles(products) do
    tiles = Enum.filter(products, & &1.photo.image)

    tiles
    |> Enum.take(if length(tiles) >= @tiles, do: @tiles, else: 2)
    |> Enum.map(fn product ->
      Map.merge(product.photo, %{
        name: product.name,
        price: Format.price(product.price),
        note: Shops.name(product.shop) <> " · " <> basis_note(product.basis),
        path: product.path
      })
    end)
  end

  defp method do
    "Lista obejmuje zestawy, których booster jest dziś w ofercie w sklepach, które " <>
      "czytamy; ceny i stany są z tego samego dnia. Zestawów, których dziś nie ma " <>
      "w żadnym z nich, strona nie pokaże."
  end

  defp dates_section(%{dates: []}), do: nil

  defp dates_section(%{dates: {name, day, oldest_name, _oldest_day}}) when name == oldest_name do
    [
      {:h2, "Daty wydania"},
      {:p, "Data wydania pochodzi z katalogu: #{name} (#{Format.date(day)})."}
    ]
  end

  defp dates_section(%{dates: {newest_name, newest_day, oldest_name, oldest_day}}) do
    [
      {:h2, "Daty wydania"},
      {:p,
       "Daty wydania pochodzą z katalogu: najnowszy zestaw w ofercie to #{newest_name} " <>
         "(#{Format.date(newest_day)}), najstarszy – #{oldest_name} " <>
         "(#{Format.date(oldest_day)})."}
    ]
  end

  defp release_dates(page_sets) do
    released =
      page_sets
      |> Enum.map(&{&1.name, &1.released_on})
      |> Enum.filter(fn {_name, day} -> match?(%Date{}, day) end)
      |> Enum.sort_by(fn {_name, day} -> day end, Date)

    case released do
      [] ->
        []

      list ->
        {newest_name, newest_day} = List.last(list)
        {oldest_name, oldest_day} = hd(list)
        {newest_name, newest_day, oldest_name, oldest_day}
    end
  end

  defp links(data) do
    "Stan i dostawę w polskich sklepach znajdziesz w " <>
      ArticleText.link("przeglądzie sklepów", data.shops_path) <>
      ", a ceny po zestawach – w " <>
      ArticleText.link("przeglądzie cen boosterów", data.booster_path) <> "."
  end

  defp plural(count, forms), do: ArticleText.plural(count, forms)

  # The counted set: one to four take a word, larger counts use digits with the
  # genitive plural, and the verb agrees with the number.
  defp sets(1), do: "jeden zestaw"
  defp sets(2), do: "dwa zestawy"
  defp sets(3), do: "trzy zestawy"
  defp sets(4), do: "cztery zestawy"
  defp sets(count), do: Format.number(count) <> " zestawów"

  defp have(count), do: plural(count, ["ma", "mają", "ma"])
end
