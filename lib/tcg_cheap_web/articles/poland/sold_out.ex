defmodule TcgCheapWeb.Articles.Poland.SoldOut do
  @moduledoc """
  Poland's "Które boostery Pokémon są dostępne dziś?": the sets whose English
  booster some shop sells today, at what price and where, the tracked sets
  whose booster no Polish shop has today (each with the shop abroad that has
  it, or the last day a shop we read had it), the newest set's products with a
  stored photo, the Polish shops that have stock, and the release dates of the
  newest and oldest set still in offer.

  Every figure is today's, read at render time from
  `TcgCheap.Sealed.BoosterGuide.guide/1`,
  `TcgCheap.Sealed.SetStock.stock/1`,
  `TcgCheapWeb.Article.Rows.where_to_buy/2` and
  `TcgCheapWeb.Article.Rows.booster_prices/1` for the region's market. "Wyprzedane"
  is defined by the page: no booster of the set in any of the Polish shops read
  today, which is not the end of the print run. Why a shop has none is not
  something this site knows - the shop chooses its assortment - so the page says
  what the read shows (how many tracked sets, how many without a Polish booster,
  how many still sold abroad) and claims no cause.

  What the reader can do is the same page's advice, each step linked to the page
  of ours that shows it, and only to released pages. The bars carry Polish item
  prices only, so one bar is never a delivered abroad price next to a home one.
  The tiles are the newest set's products with a stored photo.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Catalogue, ExpansionLogo, SetStock, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  # The page lists every Polish shop with stock, so its shop chip and its rows
  # count the same shops.
  @shop_rows 50

  # The publisher's statement, not a rule with a number in it; the page dates
  # it apart from the prices it reads every day. The date is the notice's own
  # "updated" day from the support page's API, not our reading day.
  @notice_updated_on ~D[2026-05-26]

  # The day the notice's text was last checked against the support page: a
  # fixed date, so the note never claims a reading the render did not make.
  @notice_read_on ~D[2026-12-14]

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
    "Dziś żaden polski sklep nie ma boostera w ofercie; strona pokaże ceny " <>
      "i sklepy, gdy towar wróci."
  end

  def description(%{domestic_count: 0}) do
    "Dziś żaden polski sklep nie ma boostera; strona pokazuje zestawy, których " <>
      "szukamy, i sklepy za granicą z dostawą do Polski."
  end

  def description(data) do
    "Wśród najnowszych: " <>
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
    stock = SetStock.stock(region.market)

    tracked = Enum.reject(stock.sets, & &1.unreleased?)
    sold_out = Enum.reject(tracked, &in_stock?(&1.domestic))
    domestic = Enum.filter(page.boosters, & &1.domestic)
    dates = release_dates(page.sets)

    %{
      today: page.today,
      count: length(page.boosters),
      domestic_count: length(tracked) - length(sold_out),
      tracked: length(tracked),
      sold_out_count: length(sold_out),
      sold_out_abroad: Enum.count(sold_out, &in_stock?(&1.abroad)),
      sold_out: sold_out_rows(sold_out, region),
      chips: chips(length(page.boosters), booster.cheapest, buy.stocked, dates),
      bars: bars(domestic, region),
      shops: shop_rows(buy.shops),
      tiles: tiles(booster.products),
      newest: booster.newest,
      dates: dates,
      domestic_shops: buy.domestic,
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
       "Dziś żaden polski sklep nie ma w ofercie boostera. " <>
         "Poniżej śledzone zestawy i co możesz zrobić."},
      what_sold_out_means(data),
      sold_out_section(data),
      why_section(data),
      what_to_do(data),
      {:p, links(data)},
      {:note, method()},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:chips, data.chips},
      what_sold_out_means(data),
      sold_out_section(data),
      why_section(data),
      what_to_do(data),
      products_section(data),
      bars_section(data),
      shops_section(data),
      dates_section(data),
      {:p, links(data)},
      {:note, method()},
      {:h2, "Źródła"},
      {:sources, sources()}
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
        data.tracked == 0 ->
          "Dziś żaden polski sklep nie ma boostera zestawu po premierze."

        data.domestic_count == 0 ->
          "Dziś żaden polski sklep nie ma boostera. " <> without_abroad(data)

        data.domestic_count == data.tracked ->
          sets(data.tracked) <>
            " " <> have(data.tracked) <> " dziś booster w polskim sklepie."

        true ->
          sets(data.domestic_count) <>
            " " <>
            have(data.domestic_count) <>
            " dziś booster w polskim sklepie. " <> without_abroad(data)
      end

    first <> " " <> promise(data) <> " To obraz tylko dzisiejszego stanu sklepów."
  end

  # The other tracked sets, counted from the same list the page shows under the
  # lead: how many are nowhere at home, and where the rest still is.
  defp without_abroad(%{sold_out_count: 0, tracked: tracked}),
    do:
      "Każdy z " <> Format.number(tracked) <> " śledzonych zestawów ma booster w polskim sklepie."

  defp without_abroad(%{sold_out_abroad: 0} = data),
    do:
      sets(data.sold_out_count) <>
        " " <> lack(data.sold_out_count) <> " go też za granicą."

  defp without_abroad(%{sold_out_abroad: abroad, sold_out_count: abroad} = data),
    do:
      sets(data.sold_out_count) <>
        " " <>
        lack(data.sold_out_count) <>
        " dziś boostera w polskim sklepie, ale kupisz go za granicą, " <>
        "w cenie z dostawą do Polski."

  defp without_abroad(data) do
    sets(data.sold_out_count) <>
      " " <>
      lack(data.sold_out_count) <>
      " dziś boostera w polskim sklepie: " <>
      Format.number(data.sold_out_abroad) <>
      " z nich kupisz za granicą, w cenie z dostawą do Polski, a pozostałego nie ma " <>
      "dziś w żadnym polskim sklepie."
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

  # What the word the page's slug carries actually means here: no booster of
  # the set in any Polish shop read today, which is not the end of the print
  # run.
  defp what_sold_out_means(data) do
    [
      {:h2, "Co znaczy „wyprzedane”"},
      {:p,
       "Na tej stronie „wyprzedany” znaczy jedno: dziś nie ma boostera tego zestawu " <>
         "w żadnym z " <>
         Format.number(data.domestic_shops) <>
         " polskich sklepów, których ceny są na tej stronie. To nie to samo co koniec druku – " <>
         "booster może wrócić, a inne produkty zestawu mogą zostać w sklepach."}
    ]
  end

  # The sets the read finds without a Polish booster: each linked to its set
  # page, with the shop abroad's delivered price or the last day a Polish shop
  # had it. The tile's price is empty when no shop abroad has it today.
  defp sold_out_section(%{sold_out: []} = data) do
    [
      {:h2, "Zestawy bez boostera w polskim sklepie"},
      {:p, all_in_stock(data.tracked)}
    ]
  end

  defp sold_out_section(data) do
    [
      {:h2, "Zestawy bez boostera w polskim sklepie"},
      {:p,
       "Tych zestawów brakuje dziś w polskich sklepach, więc cena jest z zagranicy, " <>
         "z wliczoną dostawą; data mówi, kiedy booster ostatnio był w polskim sklepie."},
      {:products, data.sold_out}
    ]
  end

  defp all_in_stock(0), do: "Dziś nie ma jeszcze zestawu po premierze."
  defp all_in_stock(1), do: "Jedyny śledzony zestaw ma dziś booster w polskim sklepie."

  defp all_in_stock(tracked) do
    "Każdy z " <>
      Format.number(tracked) <> " śledzonych zestawów ma dziś booster w polskim sklepie."
  end

  # Why the publisher says supply fell short, dated and in the past tense, then
  # what our own read shows. No cause is claimed beyond that: a shop chooses its
  # assortment, and we have no source for how long a set stays in print.
  defp why_section(data) do
    [
      {:h2, "Dlaczego boostera nie ma w sklepie"},
      {:p,
       "Wydawca pisał, że dodrukowuje brakujące produkty tak szybko, jak może " <>
         "i z maksymalną wydajnością, a dodruki mają trafiać do sklepów, które je " <>
         "sprzedają. Komunikat zaktualizowano " <>
         Format.date(@notice_updated_on) <> "."},
      {:p, data_read(data)},
      {:note, source_note()}
    ]
  end

  defp data_read(%{tracked: 0}) do
    "Dziś nie ma jeszcze zestawu po premierze, więc nie ma czego porównać."
  end

  defp data_read(data) do
    "Z " <>
      Format.number(data.tracked) <>
      " śledzonych zestawów " <>
      Format.number(data.sold_out_count) <>
      " nie ma dziś boostera w polskim sklepie. " <>
      abroad_sentence(data)
  end

  defp abroad_sentence(%{sold_out_count: 0, tracked: tracked}) do
    "Każdy z tych " <> Format.number(tracked) <> " zestawów ma booster w polskim sklepie."
  end

  defp abroad_sentence(%{sold_out_abroad: 0}) do
    "Żadnego z nich nie ma dziś sklep za granicą."
  end

  defp abroad_sentence(%{sold_out_abroad: abroad, sold_out_count: abroad}) do
    "W każdym z nich booster kupisz za granicą, w cenie z dostawą do Polski."
  end

  defp abroad_sentence(%{sold_out_abroad: abroad}) do
    Format.number(abroad) <>
      " z nich kupisz za granicą, w cenie z dostawą do Polski."
  end

  # Each way out linked to the page of ours that shows it. Only released pages
  # and the site's own product, set and shops pages are linked.
  defp what_to_do(data) do
    [
      {:h2, "Co możesz zrobić"},
      {:list,
       [
         "Poczekaj na dodruk: strona zestawu pokazuje, czy polski sklep ma booster, " <>
           "a strona produktu – oferty przedsprzedaży. " <> set_example(data),
         "Kup inny produkt tego samego zestawu: " <>
           ArticleText.link("przegląd cen boosterów", data.booster_path) <>
           " pokazuje po zestawach ceny pudełek boosterów, Elite Trainer Boxów " <>
           "i pojedynczych boosterów.",
         "Zamów z zagranicy: " <>
           ArticleText.link("przegląd sklepów", data.shops_path) <>
           " podaje sklepy z dostawą do Polski i jej cenę."
       ]}
    ]
  end

  defp set_example(%{sold_out: [%{name: name, path: path} | _]}),
    do: "Na przykład " <> ArticleText.link(name, path) <> "."

  defp set_example(_no_sold_out), do: ""

  defp source_note do
    Format.sentence("Treść komunikatu wydawcy sprawdzona " <> Format.date(@notice_read_on) <> ".")
  end

  defp sources do
    [
      {"Pokémon Support: dostępność produktów Pokémon TCG",
       "https://support.pokemon.com/hc/en-us/articles/360056644571-Update-on-Pok%C3%A9mon-Trading-Card-Game-Product-Availability"}
    ]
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
      label: "Najnowsze zestawy w ofercie",
      value: Format.number(count),
      caption:
        plural(count, [
          "zestaw ma dziś booster w sklepie w Polsce albo z dostawą do Polski",
          "zestawy mają dziś booster w sklepie w Polsce albo z dostawą do Polski",
          "zestawów ma dziś booster w sklepie w Polsce albo z dostawą do Polski"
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

  # A set's row from the read: its logo, the shop abroad's delivered price or
  # the last day a Polish shop had it, and its set page as the link.
  defp sold_out_rows(rows, region) do
    logos = ExpansionLogo.mirrored_urls()

    Enum.map(rows, fn row ->
      %{
        image: Map.get(logos, row.id),
        placeholder: nil,
        kind: nil,
        name: row.name,
        price: abroad_price(row),
        note: sold_out_note(row),
        path: Paths.page_path(region, {:expansion, Catalogue.slug(row.name, row.id)})
      }
    end)
  end

  defp abroad_price(%{abroad: %{price: price}}), do: Format.price(price)
  defp abroad_price(_row), do: ""

  defp sold_out_note(%{abroad: %{preorder?: false}}), do: "za granicą, z dostawą do Polski"
  defp sold_out_note(%{abroad: %{preorder?: true}}), do: "za granicą tylko przedsprzedaż"
  defp sold_out_note(%{domestic: %{preorder?: true}}), do: "w polskim sklepie tylko przedsprzedaż"

  defp sold_out_note(%{last_stocked_on: %Date{} = day}),
    do: "ostatnio w polskim sklepie " <> Format.date(day)

  defp sold_out_note(_row), do: "brak także za granicą"

  defp in_stock?(%{preorder?: false}), do: true
  defp in_stock?(_offer), do: false

  defp method do
    "Lista obejmuje najnowsze zestawy po premierze, także te bez boostera w polskim " <>
      "sklepie; ceny i stany są z tego samego dnia. Cena polskiego sklepu " <>
      "jest bez dostawy, a cena z zagranicy – z dostawą do Polski. Daty przy " <>
      "zestawach to ostatni dzień, w którym booster był w polskim sklepie."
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
       "Daty wydania pochodzą z katalogu: najnowszy zestaw na tej stronie to #{newest_name} " <>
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

  defp lack(1), do: "nie ma"
  defp lack(2), do: "nie mają"
  defp lack(3), do: "nie mają"
  defp lack(4), do: "nie mają"
  defp lack(_count), do: "nie ma"
end
