defmodule TcgCheapWeb.Articles.Slovenia.SoldOut do
  @moduledoc """
  Slovenia's "Kateri seti Pokémon kartic so danes v ponudbi?": the sets whose
  English booster a shop sells today, at what price and where, the newest set's
  products, the Slovenian shops that have stock, and the release dates of the
  newest and oldest set still in offer.

  Every figure is today's, read at render time from
  `TcgCheap.Sealed.BoosterGuide.guide/1`, `TcgCheapWeb.Article.Rows.where_to_buy/2`
  and `TcgCheapWeb.Article.Rows.booster_prices/1` for the region's market. The
  guide lists only the sets with an in-stock booster somewhere, so the page
  shows which sets are in today's offer and at what price, never which sets are
  sold out nor when they left the shelves: the lead promises today's offer and
  the method note says the read sees today's stock only. The bars carry one
  basis only: Slovenian item prices when a Slovenian shop has a booster,
  otherwise the delivered prices of the shops abroad, each bar naming its shop
  and basis.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  # The same two wordings the buying guide passes to the shared layout, so a
  # shop's blank delivery column reads the same on both pages.
  @delivery_text %{delivery_from: "od %{price}", delivery_unknown: "cene dostave ne poznamo"}

  @shops_more "Prikaži druge trgovine (%{count})"

  @impl true
  def topic, do: :sold_out

  @impl true
  def slug, do: "zakaj-so-pokemon-karte-razprodane"

  @impl true
  def title(_data), do: "Kateri seti Pokémon kartic so danes v ponudbi?"

  @impl true
  def description(nil) do
    "Kateri seti Pokémon kartic so danes v ponudbi: cene boosterjev, slovenske " <>
      "trgovine z zalogo in datumi izida."
  end

  def description(%{count: 0}) do
    "Danes v ponudbi, ki jo beremo, ni nobenega boosterja; stran se vrne z zalogo."
  end

  def description(%{domestic_count: 0} = data) do
    "Najnovejši seti v ponudbi: danes nobena slovenska trgovina ne prodaja boosterja; " <>
      sets(data.abroad_only) <>
      " ga " <>
      have(data.abroad_only) <> " le v tujini, z dostavo v Slovenijo."
  end

  def description(%{abroad_only: abroad} = data) when abroad > 0 do
    newest_sets(data.count) <>
      " v ponudbi: " <>
      sets(data.domestic_count) <>
      " " <>
      have(data.domestic_count) <>
      " booster v slovenski trgovini; " <>
      sets(abroad) <> " ga " <> have(abroad) <> " le v tujini. Cene in trgovine z zalogo."
  end

  def description(data) do
    "Najnovejši seti v ponudbi: " <>
      sets(data.count) <>
      " " <>
      have(data.count) <>
      " danes booster v slovenski trgovini. Cene, trgovine z zalogo in najnovejši set."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    buy = Rows.where_to_buy(region)
    booster = Rows.booster_prices(region)

    domestic = Enum.filter(page.boosters, & &1.domestic)
    dates = release_dates(page.sets, latest_set(page))

    %{
      today: page.today,
      count: length(page.boosters),
      domestic_count: length(domestic),
      abroad_only: Enum.count(page.boosters, &(is_nil(&1.domestic) and &1.abroad)),
      chips: chips(length(page.boosters), booster.cheapest, buy.stocked, dates),
      bars: bars(domestic, page.boosters, region),
      bars_abroad: domestic == [],
      shops: shop_rows(buy.shops),
      tiles: tiles(booster.products),
      newest: booster.newest,
      dates: dates,
      booster_path: Paths.page_path(region, {:article, :booster_prices}),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  # No product picture means a drawing of sealed products, never a shop logo.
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
       "Danes v ponudbi, ki jo beremo, ni nobenega boosterja, zato ne moremo pokazati, " <>
         "katerih setov v ponudbi ni. Ko se zaloga vrne, bo stran spet pokazala cene in " <>
         "trgovine z zalogo."},
      {:p, shops_path_sentence(data)}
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
  # lead promises only the blocks the read actually fills; the method note at
  # the end says the data sees today's stock only.
  defp lead(data) do
    first =
      cond do
        data.domestic_count == 0 ->
          "Najnovejši seti v ponudbi: danes nobena slovenska trgovina ne prodaja boosterja; " <>
            sets(data.abroad_only) <>
            " ga " <>
            have(data.abroad_only) <> " le v tujini, z dostavo v Slovenijo."

        data.domestic_count == data.count ->
          "Najnovejši seti v ponudbi: " <>
            sets(data.count) <> " " <> have(data.count) <> " danes booster v slovenski trgovini."

        data.abroad_only > 0 ->
          newest_sets(data.count) <>
            " v ponudbi: " <>
            sets(data.domestic_count) <>
            " " <>
            have(data.domestic_count) <>
            " danes booster v slovenski trgovini; " <>
            sets(data.abroad_only) <>
            " ga " <> have(data.abroad_only) <> " le v tujini, z dostavo v Slovenijo."

        true ->
          newest_sets(data.count) <>
            " v ponudbi: " <>
            sets(data.domestic_count) <>
            " " <> have(data.domestic_count) <> " danes booster v slovenski trgovini."
      end

    first <> " " <> promise(data)
  end

  defp promise(%{domestic_count: 0, tiles: []}) do
    "Spodaj so cene boosterjev z dostavo v Slovenijo."
  end

  defp promise(%{domestic_count: 0}) do
    "Spodaj so cene boosterjev z dostavo v Slovenijo in izdelki najnovejšega seta."
  end

  defp promise(%{tiles: []}) do
    "Spodaj so cene v slovenskih trgovinah in trgovine z zalogo."
  end

  defp promise(_data) do
    "Spodaj so cene v slovenskih trgovinah, trgovine z zalogo in izdelki najnovejšega seta."
  end

  # Every chip a different fact: how many sets have a booster, the cheapest
  # one, how many Slovenian shops have stock, and when the newest set came out.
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
      label: "Najnovejši seti",
      value: Format.number(count),
      caption:
        plural(count, [
          "setov z boosterjem",
          "set z boosterjem",
          "seta z boosterjem",
          "seti z boosterjem"
        ]),
      detail: nil
    }
  end

  defp cheapest_chip(nil), do: nil

  # The read prefers a Slovenian shop's offer and falls back to one abroad at
  # its delivered price, so the chip's label names the scope it compares within.
  defp cheapest_chip(offer) do
    %{
      label: "Najcenejši booster" <> scope(offer.basis),
      value: Format.price(offer.price),
      caption: offer.set,
      detail: Shops.name(offer.shop)
    }
  end

  defp scope(:abroad), do: " z dostavo v Slovenijo"
  defp scope(_domestic), do: " v slovenskih trgovinah"

  defp shops_chip(stocked) do
    %{
      label: "Trgovine z zalogo",
      value: Format.number(stocked),
      caption:
        plural(stocked, [
          "slovenskih trgovin s ponudbo",
          "slovenska trgovina s ponudbo",
          "slovenski trgovini s ponudbo",
          "slovenske trgovine s ponudbo"
        ]),
      detail: nil
    }
  end

  defp newest_chip([]), do: nil

  defp newest_chip({name, day, _oldest_name, _oldest_day}) do
    %{
      label: "Premiera najnovejšega seta",
      value: Format.date(day),
      caption: name,
      detail: nil
    }
  end

  # One bar a set on one basis: a Slovenian shop's item price when one sells the
  # booster, otherwise the delivered price of a shop abroad. Two bases in one
  # chart would make the bars incomparable, so a page shows only one of them.
  defp bars(domestic, page_boosters, region) do
    {rows, offer_of, basis} =
      case domestic do
        [] -> {page_boosters, fn row -> row.abroad end, :abroad}
        _rows -> {domestic, fn row -> row.domestic end, :domestic}
      end

    offers = Enum.map(rows, offer_of)
    dearest = offers |> Enum.map(& &1.price) |> Enum.max(Decimal, fn -> nil end)

    Enum.zip(rows, offers)
    |> Enum.map(fn {row, offer} ->
      %{
        label: row.product.set_name,
        path: Paths.page_path(region, {:product, row.product.slug}),
        value: Format.price(offer.price),
        note: Shops.name(offer.shop) <> basis_note(basis),
        share: share(offer.price, dearest)
      }
    end)
  end

  defp basis_note(:abroad), do: " · z dostavo v Slovenijo"
  defp basis_note(_domestic), do: ""

  defp share(price, dearest) when is_struct(dearest, Decimal) do
    if Decimal.compare(dearest, 0) == :gt,
      do: price |> Decimal.div(dearest) |> Decimal.to_float(),
      else: 0
  end

  defp share(_price, _none), do: 0

  defp bars_section(%{bars: []}), do: nil

  defp bars_section(%{bars_abroad: true} = data) do
    [
      {:h2, "Cene boosterjev v tujini"},
      {:p, "Cena je za paketek z dostavo v Slovenijo; trgovec je naveden ob vrstici."},
      {:bars, data.bars}
    ]
  end

  defp bars_section(data) do
    [
      {:h2, "Cene boosterjev v slovenski trgovini"},
      {:p, "Cena je za paketek brez dostave; trgovec je naveden ob vrstici."},
      {:bars, data.bars}
    ]
  end

  # A row holds only products the guide has in stock, so the caption says what
  # the reader is comparing and on what price basis.
  defp products_section(%{tiles: []}), do: nil

  defp products_section(data) do
    [
      {:h2, "Najnovejši set v ponudbi"},
      {:products, data.tiles},
      {:caption, newest_caption(data)}
    ]
  end

  defp newest_caption(%{newest: nil}) do
    "Cena slovenske trgovine je brez dostave, tuje z dostavo v Slovenijo."
  end

  defp newest_caption(%{newest: newest}) do
    newest <> ": cena slovenske trgovine je brez dostave, tuje z dostavo v Slovenijo."
  end

  defp shops_section(%{shops: []}), do: nil

  defp shops_section(data) do
    [
      {:h2, "Slovenske trgovine z zalogo"},
      {:p,
       "Zaloga šteje vse zaprte izdelke, ne le boosterje; dostava je najnižja cena " <>
         "dostave, ki jo trgovina objavi."},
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
          "izdelkov na zalogi",
          "izdelek na zalogi",
          "izdelka na zalogi",
          "izdelki na zalogi"
        ])

    case row.free_from do
      nil -> stock
      %Decimal{} = free -> stock <> " · brezplačno od " <> Format.price(free)
    end
  end

  # The newest set's products with a stored photo, at most a full shelf; a shop
  # abroad's price is its delivered one, so the note names the basis.
  defp tiles(products) do
    tiles = Enum.filter(products, & &1.photo.image)

    tiles
    |> Enum.take(if length(tiles) >= @tiles, do: @tiles, else: 2)
    |> Enum.map(fn product ->
      Map.merge(product.photo, %{
        name: product.name,
        price: Format.price(product.price),
        note: Shops.name(product.shop) <> " · " <> tile_basis(product),
        path: product.path
      })
    end)
  end

  defp tile_basis(%{basis: :abroad}), do: "z dostavo v Slovenijo"
  defp tile_basis(offer), do: OfferComponents.bare_price_note(offer)

  defp method do
    "Stran pokaže največ 12 najnovejših setov, katerih booster je danes v ponudbi pri " <>
      "trgovinah, ki jih beremo. Starejših setov in setov, ki jih danes nima nobena od " <>
      "teh trgovin, ne pokaže, prav tako ne, kdaj so iz ponudbe izginili."
  end

  defp dates_section(%{dates: []}), do: nil

  defp dates_section(%{dates: {name, day, name, day}}) do
    [
      {:h2, "Datumi izida"},
      {:p, "Datum izida je iz kataloga: #{name} (#{Format.date(day)})."}
    ]
  end

  defp dates_section(%{dates: {newest_name, newest_day, oldest_name, oldest_day}}) do
    [
      {:h2, "Datumi izida"},
      {:p,
       "Datumi izida so iz kataloga: najnovejši set na tej strani je #{newest_name} " <>
         "(#{Format.date(newest_day)}), najstarejši #{oldest_name} " <>
         "(#{Format.date(oldest_day)})."}
    ]
  end

  # The newest set is the one the tiles picture, so the caption and the tiles
  # name the same read; its release day comes from the catalogue.
  defp latest_set(%{latest: %{set: name}}), do: name
  defp latest_set(_no_latest), do: nil

  defp release_dates(page_sets, pictured) do
    released =
      page_sets
      |> Enum.map(&{&1.name, &1.released_on})
      |> Enum.filter(fn {_name, day} -> match?(%Date{}, day) end)
      |> Enum.sort_by(fn {_name, day} -> day end, Date)

    case released do
      [] ->
        []

      list ->
        {oldest_name, oldest_day} = hd(list)

        {newest_name, newest_day} =
          Enum.find(list, fn {name, _day} -> name == pictured end) || List.last(list)

        {newest_name, newest_day, oldest_name, oldest_day}
    end
  end

  defp links(data) do
    "Zaloga in dostava po trgovinah sta v " <>
      ArticleText.link("pregledu trgovin", data.shops_path) <>
      ", cene po setih pa v " <>
      ArticleText.link("pregledu cen boosterjev", data.booster_path) <> "."
  end

  defp shops_path_sentence(data) do
    "Zaloga in dostava po trgovinah sta v " <>
      ArticleText.link("pregledu trgovin", data.shops_path) <> "."
  end

  defp plural(count, forms), do: ArticleText.plural(count, forms)

  # The read stops at the newest sets (BoosterGuide), so the first count of a
  # sentence says which sets it is about.
  defp newest_sets(count) do
    "#{Format.number(count)} " <>
      plural(count, ["najnovejših setov", "najnovejši set", "najnovejša seta", "najnovejši seti"])
  end

  defp sets(1), do: "en set"
  defp sets(2), do: "dva seta"
  defp sets(3), do: "trije seti"
  defp sets(4), do: "štirje seti"

  defp sets(count) do
    "#{Format.number(count)} " <> plural(count, ["setov", "set", "seta", "seti"])
  end

  defp have(count), do: plural(count, ["ima", "ima", "imata", "imajo"])
end
