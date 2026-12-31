defmodule TcgCheapWeb.Articles.Poland.SoldOut do
  @moduledoc """
  Poland's "Które boostery Pokémon są dostępne dziś?": the sets whose English
  booster some shop sells today, at what price and where, the tracked sets
  whose booster no Polish shop has today (each with the shop abroad that has
  it, or the last day a shop we read had it), the newest set's products with a
  stored photo, the Polish shops that have stock, and the release dates of the
  newest and oldest set the page counts.

  Every figure is today's. Which sets the page counts, lists, prices and dates
  comes from one read, `TcgCheap.Sealed.SetStock.stock/1` for the region's
  market, so its sentences, chips and bars add up; the newest set's products
  and the shops come from `TcgCheapWeb.Article.Rows.booster_prices/1` and
  `TcgCheapWeb.Article.Rows.where_to_buy/2`. "Wyprzedane"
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

  alias TcgCheap.Sealed.{Catalogue, ExpansionLogo, SetStock, Shops}
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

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
    "Dziś żaden polski sklep nie ma boostera z najnowszych zestawów; strona pokaże ceny " <>
      "i sklepy, gdy towar wróci."
  end

  def description(%{domestic_count: 0}) do
    "Dziś żaden polski sklep nie ma boostera z najnowszych zestawów; strona pokazuje " <>
      "te zestawy i sklepy za granicą z dostawą do Polski."
  end

  def description(data) do
    home_sentence(data) <>
      " Ceny w tych sklepach, sklepy z towarem i produkty najnowszego zestawu."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    # Every Polish shop with stock: the shop chip and the rows count the same.
    buy = Rows.where_to_buy(region)
    booster = Rows.booster_prices(region)
    stock = SetStock.stock(region.market)

    tracked = Enum.filter(stock.sets, &released?/1)
    {domestic, sold_out} = Enum.split_with(tracked, &in_stock?(&1.domestic))
    abroad = Enum.filter(sold_out, &in_stock?(&1.abroad))
    dates = release_dates(tracked)

    %{
      today: stock.on,
      count: length(domestic) + length(abroad),
      domestic_count: length(domestic),
      tracked: length(tracked),
      sold_out_count: length(sold_out),
      sold_out_abroad: length(abroad),
      sold_out: sold_out_rows(sold_out, region),
      sold_out_priced?: Enum.any?(sold_out, & &1.abroad),
      sold_out_dated?: Enum.any?(sold_out, & &1.last_stocked_on),
      chips: chips(domestic, abroad, length(tracked), buy.stocked, dates),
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
       "Boostera z najnowszych zestawów nie ma dziś ani w polskim sklepie, ani w sklepie " <>
         "za granicą z dostawą do Polski. Poniżej podpowiadamy, co możesz zrobić."},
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
    [
      home_sentence(data),
      missing_sentence(data),
      abroad_sentence(data),
      promise(data),
      "To obraz tylko dzisiejszego stanu sklepów."
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  # How many of the tracked sets have a booster at home. The total stands in the
  # same sentence, so the reader can add the sets with one and those without.
  defp home_sentence(%{tracked: 0}), do: "Dziś nie ma jeszcze zestawu po premierze."

  defp home_sentence(%{tracked: 1, domestic_count: 1}),
    do: "Najnowszy zestaw ma dziś booster w polskim sklepie."

  defp home_sentence(%{tracked: 1}),
    do: "Boostera najnowszego zestawu nie ma dziś w żadnym polskim sklepie."

  defp home_sentence(%{tracked: tracked, domestic_count: tracked}),
    do:
      "Każdy z " <>
        Format.number(tracked) <> " najnowszych zestawów ma dziś booster w polskim sklepie."

  defp home_sentence(%{tracked: tracked, domestic_count: 0}),
    do:
      "Żaden z " <>
        Format.number(tracked) <> " najnowszych zestawów nie ma dziś boostera w polskim sklepie."

  defp home_sentence(%{tracked: tracked, domestic_count: count}),
    do:
      Format.number(count) <>
        " z " <>
        Format.number(tracked) <>
        " najnowszych zestawów " <> have(count) <> " dziś booster w polskim sklepie."

  # The rest of the tracked sets, only where the sentence before it named some
  # with a booster at home.
  defp missing_sentence(%{domestic_count: 0}), do: nil
  defp missing_sentence(%{sold_out: []}), do: nil

  defp missing_sentence(%{sold_out: [%{name: name}]}),
    do: "Brakuje boostera zestawu " <> name <> "."

  defp missing_sentence(%{sold_out_count: count}),
    do: "Brakuje boosterów pozostałych " <> Format.number(count) <> " zestawów."

  # Where the sets without a booster at home still are. It follows a sentence
  # that named those sets, so one set reads "go" and several "z nich".
  defp abroad_sentence(%{sold_out_count: 0}), do: nil

  defp abroad_sentence(%{sold_out_count: 1, sold_out_abroad: 1}),
    do: "Kupisz go za granicą, w cenie z dostawą do Polski."

  defp abroad_sentence(%{sold_out_count: 1}),
    do: "Nie ma go dziś także w sklepach za granicą z dostawą do Polski."

  defp abroad_sentence(%{sold_out_count: count, sold_out_abroad: count}),
    do: "Booster każdego z nich kupisz za granicą, w cenie z dostawą do Polski."

  defp abroad_sentence(%{sold_out_abroad: 0}),
    do: "Żadnego z nich nie ma dziś także w sklepach za granicą z dostawą do Polski."

  defp abroad_sentence(%{sold_out_count: count, sold_out_abroad: abroad}),
    do:
      "Za granicą, w cenie z dostawą do Polski, kupisz " <>
        boosters_of(abroad) <>
        " z nich, a " <> remaining(count - abroad) <> " nie ma dziś także tam."

  defp boosters_of(1), do: "booster jednego"
  defp boosters_of(count), do: "boostery " <> Format.number(count)

  defp remaining(1), do: "pozostałego"
  defp remaining(count), do: "pozostałych " <> Format.number(count)

  defp promise(%{domestic_count: 0, tiles: []}) do
    "Ceny z dostawą do Polski są w przeglądzie cen boosterów."
  end

  defp promise(%{domestic_count: 0}) do
    "Poniżej produkty najnowszego zestawu."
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
  # page, with the shop abroad's delivered price or the last day a shop had it.
  # The tile's price is empty when no shop abroad has it today, so the text
  # explains a price or a date only when some row shows one.
  defp sold_out_section(%{sold_out: []} = data) do
    [
      {:h2, "Zestawy bez boostera w polskim sklepie"},
      {:p, home_sentence(data)}
    ]
  end

  defp sold_out_section(data) do
    [
      {:h2, "Zestawy bez boostera w polskim sklepie"},
      {:p, sold_out_intro(data)},
      {:products, data.sold_out}
    ]
  end

  defp sold_out_intro(data) do
    [
      if(data.sold_out_count == 1,
        do: "Boostera tego zestawu nie ma dziś w polskich sklepach.",
        else: "Boosterów tych zestawów nie ma dziś w polskich sklepach."
      ),
      data.sold_out_priced? && "Podana cena jest ze sklepu za granicą, z wliczoną dostawą.",
      data.sold_out_dated? && dates_note()
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
  end

  # The price history behind the date counts a shop abroad that delivers to
  # Poland too, so the date is never called a Polish shop's.
  defp dates_note do
    "Data przy zestawie to ostatni dzień, w którym booster był na stanie w sklepie " <>
      "w Polsce albo za granicą z dostawą do Polski."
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

  # The lead counts the sets with a booster; this counts the same sets from the
  # other side, unless all or none have one and there is nothing to split.
  defp data_read(%{tracked: tracked, sold_out_count: count} = data)
       when count in [0, tracked] do
    [home_sentence(data), abroad_sentence(data)] |> Enum.reject(&is_nil/1) |> Enum.join(" ")
  end

  defp data_read(data) do
    "Z " <>
      Format.number(data.tracked) <>
      " najnowszych zestawów " <>
      lacking(data.sold_out_count) <>
      " dziś boostera w polskim sklepie. " <>
      abroad_sentence(data)
  end

  defp lacking(1), do: "jeden nie ma"

  defp lacking(count),
    do: Format.number(count) <> " nie " <> have(count)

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

  # Every chip a different fact: how many of the sets have a booster at home, the
  # cheapest one, how many Polish shops have stock, and when the newest set came
  # out.
  defp chips(domestic, abroad, tracked, stocked, dates) do
    [
      count_chip(length(domestic), tracked),
      cheapest_chip(cheapest(domestic, :domestic) || cheapest(abroad, :abroad)),
      shops_chip(stocked),
      newest_chip(dates)
    ]
    |> Enum.reject(&is_nil/1)
  end

  # With no booster at home the lead says so, and a chip of zero adds nothing.
  defp count_chip(0, _tracked), do: nil

  defp count_chip(count, tracked) do
    %{
      label: "Najnowsze zestawy w ofercie",
      value: Format.number(count),
      caption: count_caption(count, tracked),
      detail: nil
    }
  end

  defp count_caption(all, all) do
    plural(all, ["zestaw ma", "zestawy mają", "zestawów ma"]) <> " dziś booster w polskim sklepie"
  end

  defp count_caption(count, tracked) do
    "z " <>
      Format.number(tracked) <>
      " najnowszych zestawów " <> have(count) <> " dziś booster w polskim sklepie"
  end

  # The cheapest of the counted sets, so the chip's price is one of the bars.
  defp cheapest(sets, basis) do
    sets
    |> Enum.map(&%{set: &1.name, price: &1[basis].price, shop: &1[basis].shop_name, basis: basis})
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  defp cheapest_chip(nil), do: nil

  # A Polish shop's offer comes first and one abroad, at its delivered price,
  # stands in when there is none, so the chip's label names the scope it compares
  # within. The read covers English boosters of the newest sets only, and a
  # Japanese or an older one can cost less.
  defp cheapest_chip(offer) do
    %{
      label: "Angielski booster z nowych zestawów" <> scope(offer.basis),
      value: "od " <> Format.price(offer.price),
      caption: offer.set,
      detail: offer.shop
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

  defp basis_note(%{basis: :abroad}), do: "z dostawą do Polski"
  defp basis_note(offer), do: OfferComponents.bare_price_note(offer)

  # One bar a set, Polish item prices only: a delivered abroad price would make
  # two bars incomparable.
  defp bars(domestic, region) do
    dearest = domestic |> Enum.map(& &1.domestic.price) |> Enum.max(Decimal, fn -> nil end)

    Enum.map(domestic, fn %{domestic: offer} = set ->
      %{
        label: set.name,
        path: Paths.page_path(region, {:product, set.booster_slug}),
        value: Format.price(offer.price),
        note: offer.shop_name,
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
        note: Shops.name(product.shop) <> " · " <> basis_note(product),
        path: product.path
      })
    end)
  end

  # A set's row from the read: its logo, the shop abroad's delivered price or
  # the last day a shop had it, and its set page as the link.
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
    do: "ostatnio na stanie " <> Format.date(day)

  defp sold_out_note(_row), do: "brak także za granicą"

  # A set whose release day the catalogue does not know is listed by the read
  # only for its pre-orders, so it is no more "sold out" than an unreleased one.
  defp released?(set), do: set.released_on != nil and not set.unreleased?

  defp in_stock?(%{preorder?: false}), do: true
  defp in_stock?(_offer), do: false

  # The note on dates stands above the rows that carry one, not here again.
  defp method do
    "Lista obejmuje najnowsze zestawy po premierze, także te bez boostera w polskim " <>
      "sklepie; ceny i stany są z tego samego dnia. Cena polskiego sklepu " <>
      "jest bez dostawy, a cena z zagranicy – z dostawą do Polski."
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
       "Daty wydania pochodzą z katalogu: najnowszy zestaw po premierze to #{newest_name} " <>
         "(#{Format.date(newest_day)}), najstarszy na liście – #{oldest_name} " <>
         "(#{Format.date(oldest_day)})."}
    ]
  end

  defp release_dates(sets) do
    released =
      sets
      |> Enum.map(&{&1.name, &1.released_on})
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

  defp have(count), do: plural(count, ["ma", "mają", "ma"])
end
