defmodule TcgCheapWeb.PageMarkdown do
  @moduledoc """
  The guide's pages as markdown for AI agents (`TcgCheapWeb.MarkdownController`),
  built from the same read models and sentences as their HTML: the page's
  answer first, then the facts and offers behind it. Links point to the HTML
  pages, which stay canonical.
  """

  use TcgCheapWeb, :verified_routes
  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Expensive

  alias TcgCheap.Sealed.{
    Catalogue,
    Editions,
    Kinds,
    Market,
    PriceGuide,
    RetailDeal,
    ShopDirectory,
    Shops
  }

  alias TcgCheapWeb.{
    CardRecords,
    CardText,
    DeckText,
    Format,
    ListingComponents,
    OfferComponents,
    Paths,
    PriceChart,
    Region,
    RegionText,
    SEO,
    ShopsText,
    SiteComponents,
    VerdictComponents
  }

  alias TcgCheapWeb.ArticleMarkdown
  alias TcgCheapWeb.BrowseLive.Banners

  @doc "The markdown version's URL of a page's canonical URL."
  @spec url_for(String.t()) :: String.t()
  def url_for(canonical) do
    {path, query} =
      case String.split(canonical, "?", parts: 2) do
        [path, query] -> {path, "?" <> query}
        [path] -> {path, ""}
      end

    if(String.ends_with?(path, "/"), do: path <> "index.md", else: path <> ".md") <> query
  end

  @doc "How the guide rates a price, for the home page, in the current region."
  @spec method() :: [String.t()]
  def method do
    %{prices: prices, good_price: good_price, few_shops: few_shops} =
      RegionText.markdown_method(PriceGuide.window_days())

    [
      prices,
      gettext(
        "Typowa cena to mediana cen samego produktu, bez dostawy, po jednej z każdego sklepu, który ma go na stanie (co najmniej %{minimum} sklepy); gdy najtaniej jest w sklepie za granicą, liczymy ceny z dostawą, z pominięciem sklepów, które nie podają ceny dostawy.",
        minimum: PriceGuide.min_shops()
      ),
      good_price,
      few_shops,
      gettext(
        "Ocena nigdy nie opiera się na cenie sugerowanej producenta. Brakujące dane pokazujemy jako brakujące."
      )
    ]
  end

  @doc "The home page: how a price is rated, today's deals and where to go next."
  def home(seo, deals, today) do
    page(seo, today, [
      section(gettext("Jak oceniamy cenę"), list(method())),
      deals != [] && section(gettext("Okazje dziś"), list(Enum.map(deals, &deal_line/1))),
      section(
        gettext("Gdzie dalej"),
        list([
          link(gettext("Ceny produktów"), url_for(Paths.url(Paths.products()))),
          link(gettext("Ceny kart"), url_for(Paths.url(Paths.cards()))),
          link(gettext("Cena talii"), url_for(Paths.url(Paths.page(:deck_price)))),
          ShopDirectory.available?(Region.current().market) &&
            link(gettext("Sklepy i dostawa"), url_for(Paths.url(Paths.page(:shops))))
          | Enum.map(SiteComponents.guides(), &link(&1.title, url_for(Paths.url(&1.path))))
        ])
      )
    ])
  end

  # "Delta Reign ETB: 699,00 zł – Gralnia, typowa cena w sklepach 899,90 zł
  # (−22%)", a chain's deal with its days.
  defp deal_line(deal) do
    where =
      case deal.source do
        {:shop, shop} ->
          gettext("– %{shop}", shop: OfferComponents.priced_shop_name(%{shop: shop}))

        {:retail, retail} ->
          "#{RetailDeal.chain_name(retail.chain)}, #{Format.days(retail.starts_on, retail.ends_on)}"
      end

    product = link(deal.product.name, Paths.url(Paths.product(deal.product.slug)))

    percent = if(deal.percent, do: " (−#{Format.percent(deal.percent)})", else: "")

    # A typical price with delivery is not the shops' own price: the line keeps
    # its percent and makes no such claim.
    if deal.delivered?,
      do: "#{product}: #{Format.price(deal.price)} #{where}#{percent}",
      else:
        gettext("%{product}: %{price} %{where}, typowa cena w sklepach %{typical}%{percent}",
          product: product,
          price: Format.price(deal.price),
          where: where,
          typical: Format.price(deal.typical),
          percent: percent
        )
  end

  @doc """
  The products list's first page: how a price is rated, then the products, with
  a search's products in the editions the chosen language leaves out.
  """
  def products(seo, summaries, today, opts \\ []) do
    count = Keyword.get(opts, :count, length(summaries))
    more? = Keyword.get(opts, :more?, false)
    edition = Keyword.get(opts, :edition, :en)
    other_editions = Keyword.get(opts, :other_editions)

    page(seo, today, [
      section(gettext("Jak oceniamy cenę"), list(method())),
      section(
        gettext("Produkty"),
        [
          Format.products(count),
          other_editions && other_editions_line(other_editions),
          products_intro(edition),
          prices_note(summaries),
          products_table(summaries),
          cut_note(more?, length(summaries), count)
        ]
      )
    ])
  end

  # A search's products in the editions the chosen language leaves out, with
  # the page's link to the list that shows them.
  defp other_editions_line({count, path}),
    do:
      Format.other_edition_products(count) <>
        " – " <> link(gettext("pokaż"), url_for(Paths.url(path)))

  # The list's own sentence names English editions; any other edition is named
  # by the page's label for it, and all editions by the page's word for all.
  defp products_intro(:en) do
    intro([
      gettext("Najpierw produkty na stanie w sklepach, potem najnowsze; angielskie wydania."),
      all_sets_line()
    ])
  end

  defp products_intro(edition) do
    editions = if edition, do: Editions.label(edition), else: gettext("Wszystkie")

    intro([gettext("Wersja językowa") <> ": " <> editions <> ".", all_sets_line()])
  end

  @doc """
  The card list, counted as its HTML page does: the counter of the cards in
  the list's scope (`:shops_only` for the cards in shops, else every card),
  their table in one list, in stock or not. `search` holds the total `:count`
  and whether the list continues (`:more?`,
  `:set?` for a chosen expansion's list, whose page states the delivery itself,
  `:set_banner` for its banner, `:filtered?` when a search or a chosen
  expansion narrows the list, `:band` for the chosen price band and `:counts`
  for how many cards each band and the cards without a Cardmarket price hold
  (`TcgCheap.Cards.Guide.band_counts/2`).
  """
  def cards(seo, cards, today, search \\ []) do
    base = ListingComponents.card_groups(Keyword.get(search, :count, 0))

    groups =
      Map.put(
        base,
        :stock,
        if(Keyword.get(search, :shops_only, false), do: base.stock, else: :all)
      )

    banner = set_banner(Keyword.get(search, :set_banner))
    seo = filtered_description(seo, groups, Keyword.get(search, :filtered?, false))

    page(seo, today, [banner | cards_groups(cards, groups, search, banner != nil)])
  end

  # A filtered list opens with its own count, as the page's results headline
  # states it, never with the whole site's. A region without singles shops has
  # no such count, so it keeps the page's own description.
  defp filtered_description(seo, _groups, false), do: seo

  defp filtered_description(seo, groups, true),
    do: %{seo | description: SEO.Cards.filtered_description(groups.count, groups.stock == :in)}

  # The chosen set's banner above its card list, as the page states it: the
  # set's best deal, its name over its figures, then the line on delivery.
  defp set_banner(nil), do: nil

  defp set_banner({name, singles, top}) do
    %{foot: foot} = Banners.singles_banner(singles)
    deal = singles.deal && Banners.singles_deal(singles.deal)

    section(name, [
      deal && deal_block(deal),
      list(Enum.map(Banners.singles_facts(singles, top), &fact_line/1)),
      foot
    ])
  end

  # The set's best deal with its card linked, as its banner on the page says.
  defp deal_block(deal) do
    [
      "### #{deal.kicker}",
      "#{link(deal.name, url_for(Paths.url(deal.path)))} – #{deal.identity}",
      "#{deal.trend_label}: #{deal.trend} #{deal.trend_note}.",
      "#{deal.buy_label}: #{deal.price} #{deal.source}."
    ]
    |> Enum.join("\n\n")
  end

  defp fact_line(%{value: value, label: label}), do: "#{value} #{label}"

  defp cards_groups(cards, groups, search, set_banner?) do
    [
      section(gettext("Karty"), [
        card_counter(groups),
        cards_intro(set_banner?),
        card_prices(search),
        cards_table(cards, Keyword.get(search, :shops_only, false)),
        cut_note(Keyword.get(search, :more?, false), length(cards), groups.count)
      ])
    ]
  end

  # The chosen price band, and how many of the listed cards no band holds:
  # the bands and that remainder add up to the counter above them. That
  # remainder is the list's own, so a band's list, whose cards all have a
  # price, never states it.
  defp card_prices(search) do
    band = Keyword.get(search, :band)

    [
      band_note(band),
      missing_note(Keyword.get(search, :counts), band == :missing),
      if(Keyword.get(search, :rate_missing?, false),
        do:
          gettext(
            "Nie mamy teraz kursu NBP, więc nie zawęzimy listy do tego przedziału cenowego."
          )
      )
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
    |> case do
      "" -> nil
      sentence -> sentence
    end
  end

  defp band_note(nil), do: nil
  # The cards without a price are the whole list here, and `missing_note/2`
  # names their count, an explicit zero included.
  defp band_note(:missing), do: nil

  defp band_note(band),
    do: gettext("Przedział cen: %{band}.", band: Format.band_label(band))

  defp missing_note(%{missing: missing}, true) when is_integer(missing),
    do: gettext("Karty bez ceny Cardmarket: %{missing}.", missing: Format.number(missing))

  defp missing_note(%{missing: missing}, false) when missing > 0,
    do: gettext("Karty bez ceny Cardmarket: %{missing}.", missing: Format.number(missing))

  defp missing_note(_counts, _chosen?), do: nil

  defp card_counter(groups),
    do: ListingComponents.card_count_label(groups.total, groups.stock, groups.main_count)

  # Where a list cuts a group at its first page, how many of it it shows.
  defp cut_note(true, loaded, count),
    do:
      gettext("Pokazano %{loaded} z %{count}.",
        loaded: Format.number(loaded),
        count: Format.number(count)
      )

  defp cut_note(_more?, _loaded, _count), do: nil

  # The list's price basis, in the page's words above it, with where the whole
  # catalogue is. "Without delivery" stands exactly once: the set's banner
  # above when it renders, else this line itself.
  defp cards_intro(set_banner?) do
    intro([
      if(set_banner?,
        do: gettext("Cena to trend na Cardmarket w walucie tego kraju."),
        else: gettext("Cena to trend na Cardmarket, bez wysyłki, w walucie tego kraju.")
      ),
      all_sets_line()
    ])
  end

  # llms.txt lists the sets with their Polish pages.
  defp all_sets_line do
    if Region.poland?(Region.current()),
      do: gettext("Pełna lista rozszerzeń: %{url}", url: url(~p"/llms.txt"))
  end

  defp intro(sentences), do: sentences |> Enum.reject(&is_nil/1) |> Enum.join(" ")

  def booster_prices(seo, page) do
    page(seo, page.today, [
      section("Najpierw: czego chcesz?", [
        "Pokémony to dziś drogie hobby. Zanim cokolwiek kupisz, zastanów się, czego od niego chcesz:",
        list([
          "Emocji z otwierania: same boostery – pojedynczo, w Booster Bundle (6) albo w Booster Boxie (36).",
          "Jednej konkretnej karty: kup ją osobno, booster to loteria – " <>
            link("ceny kart w sklepach", Paths.url(Paths.cards())) <> ".",
          "Prezentu: Elite Trainer Box, puszka albo kolekcja – płacisz też za opakowanie i dodatki.",
          "Grania: Build & Battle Box (talia 40 kart i cztery boostery) albo gotowa talia 60 kart."
        ])
      ]),
      section("Jak wychodzą nowe sety", [
        "Nowy angielski set wychodzi mniej więcej co dwa miesiące. Do dwóch tygodni przed premierą sklepy z programu Play! Pokémon sprzedają Build & Battle Box na turnieje przedpremierowe (prerelease). W dniu premiery w sklepach pojawia się reszta: pojedyncze boostery, blistry, Booster Bundle, Elite Trainer Box i Booster Box. Puszki i kolekcje dochodzą później.",
        "Set specjalny nie ma Booster Boxa; jego boostery są w ETB, Booster Bundle, blistrach, puszkach i kolekcjach.",
        sets_table(page.sets)
      ]),
      extras_section(page.latest),
      retail_deals("Okazje w sieciówkach", page.retail_deals),
      section("Boostery w sklepach", [
        "Angielskie, najnowsze sety najpierw. Najniższa cena na stanie w sklepach internetowych, bez dostawy (ze sklepów za granicą z wysyłką).",
        products_table(page.boosters)
      ])
    ])
  end

  @doc """
  The shops page: its basis, the sets, then the shops at home and those
  abroad that deliver there, with what each has in stock and charges for
  delivery.
  """
  def shops(seo, page) do
    page(
      seo,
      nil,
      [
        ShopsText.basis(),
        section(gettext("Sety w sklepach"), [
          ShopsText.set_stock_note(),
          sets_stock_list(page.sets)
        ]),
        section(RegionText.shops_domestic_title(), shops_list(page.shops))
      ] ++ abroad_section(page.abroad)
    )
  end

  # A region no shop abroad delivers to has no section for them.
  defp abroad_section([]), do: []

  defp abroad_section(abroad),
    do: [section(RegionText.shops_abroad_title(), abroad_list(abroad))]

  defp sets_stock_list(sets) do
    list(
      Enum.map(sets, fn set ->
        link(set.name, Paths.url(Paths.expansion(Catalogue.slug(set.name, set.id)))) <>
          " – " <> set_stock(set)
      end)
    )
  end

  defp set_stock(set) do
    [set_offer(set.domestic, false), set_offer(set.abroad, true), set_nothing(set)]
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp set_offer(nil, _abroad), do: nil

  defp set_offer(offer, abroad) do
    # The HTML table's columns name each price's basis.
    basis = if abroad, do: ShopsText.set_delivered(), else: gettext("bez dostawy")

    parts =
      ["#{Format.price(offer.price)} #{basis}", offer.shop_name] ++
        if(abroad, do: List.wrap(ShopsText.origin(offer)), else: [])

    text = Enum.join(parts, ", ")

    if offer.preorder?,
      do: ShopsText.preorder_label() <> ": " <> text <> ".",
      else: text <> "."
  end

  defp set_nothing(set) do
    if(set.domestic || set.abroad, do: nil, else: ShopsText.set_no_offer(set))
  end

  defp shops_list([]), do: RegionText.shops_no_shops()

  defp shops_list(shops), do: list(Enum.map(shops, &shop_line(&1, false)))
  defp abroad_list(shops), do: list(Enum.map(shops, &shop_line(&1, true)))

  defp shop_line(shop, origin?) do
    # The badge and the origin sit in their own table columns in the HTML, and
    # the facts are separate cells; flattened into one line the columns keep a
    # separator and every fact becomes a sentence.
    badge =
      [
        origin? && shop[:country] && ShopsText.origin(shop),
        ShopsText.label(shop)
      ]
      |> Enum.filter(&is_binary/1)
      |> Enum.join(" · ")
      |> uppercase_first()

    facts =
      [
        ShopsText.stock(shop),
        shop[:singles?] && ShopsText.singles(shop),
        ShopsText.delivery(shop),
        ShopsText.import_note(shop.key),
        shop[:pickup_city] && ShopsText.pickup(shop)
      ]
      |> Enum.filter(&is_binary/1)
      |> sentences()

    "#{link(shop.name, shop.url)} – #{Enum.join(Enum.reject([badge, facts], &(&1 == "")), " · ")}"
  end

  # A fact reads as a sentence wherever it stands, though the HTML shows it
  # beside others as a cell: a capital at its start and one full stop at its
  # end, so a row never runs "£20.00 Collect in store" together.
  defp sentences(facts) do
    facts
    |> Enum.map_join(" ", fn fact ->
      fact = String.trim(fact)
      fact = if String.ends_with?(fact, [".", "!", "?"]), do: fact, else: fact <> "."
      uppercase_first(fact)
    end)
  end

  defp uppercase_first(text) do
    case String.next_grapheme(text) do
      {first, rest} -> String.upcase(first) <> rest
      nil -> text
    end
  end

  defp sets_table([]), do: nil

  defp sets_table(sets) do
    table(
      ["Set", "Premiera", "Rodzaj", "Booster od", "Elite Trainer Box od"],
      Enum.map(sets, fn set ->
        [
          link(set.name, Paths.url(Paths.product(set.booster.product.slug))),
          if(set.released_on, do: Date.to_iso8601(set.released_on), else: "–"),
          if(set.booster_box?, do: "zwykły", else: "specjalny (bez Booster Boxa)"),
          price_with_delivery(set.booster.verdict.cheapest),
          if(set.etb, do: price_with_delivery(set.etb.verdict.cheapest), else: "brak na stanie")
        ]
      end)
    )
  end

  # As on the HTML page: a shop abroad's price has its delivery in it, and says so.
  defp price_with_delivery(offer) do
    price = Format.price(offer.price)
    if OfferComponents.delivered_term(offer), do: "#{price} #{gettext("z dostawą")}", else: price
  end

  # What each of the newest set's boxes costs over its boosters bought one
  # by one, as the HTML chart shows it.
  defp extras_section(nil), do: nil

  defp extras_section(%{set: set, products: products}) do
    rows =
      for box <- products, box.extra do
        [
          link(box.product.name, Paths.url(Paths.product(box.product.slug))),
          Format.whole_price(box.item_price) <>
            if(box.few_shops?, do: " (najniższa, mało sklepów)", else: ""),
          "#{Format.boosters(box.boosters)} po #{Format.whole_price(box.single)}: #{Format.whole_price(box.loose)}",
          if(Decimal.negative?(box.extra),
            do: "taniej o #{Format.whole_price(Decimal.abs(box.extra))}",
            else: Format.whole_price(box.extra)
          )
        ]
      end

    if rows != [],
      do:
        section("Za co dopłacasz w pudełku – #{set}", [
          "W pudełkach jednego setu są te same boostery, które kupisz osobno. Reszta ceny to dopłata za dodatki: kartę promo, akcesoria, talię albo samo opakowanie. Ceny są bez dostawy: typowa cena w sklepach (mediana), a gdy pudełko ma mniej niż trzy sklepy – najniższa, i wtedy boostery też liczymy po najniższej cenie.",
          table(["Pudełko", "Cena", "Te same boostery osobno", "Dopłata"], rows)
        ])
  end

  def expensive_cards(seo, overview, records, ranking) do
    page(seo, Date.utc_today(), [
      section("Rekordy aukcji", [
        "Najwyższy publiczny wynik aukcji każdej karty, z opłatą kupującego, potwierdzony przez dom aukcyjny, Guinness World Records albo duże media. Sprawdzone #{Date.to_iso8601(CardRecords.checked_on())}.",
        table(
          ["Karta", "Ocena", "Cena", "Sprzedana", "Dom aukcyjny"],
          Enum.map(records, fn record ->
            [
              "#{link(record.name, record.source)} (#{record.detail})",
              record.grade,
              CardRecords.usd(record.usd),
              CardRecords.month(record.sold),
              record.house
            ]
          end)
        )
      ]),
      section("Najdroższe karty dziś", [
        "Angielskie karty od ery Sword & Shield (od listopada 2019) według ceny rynkowej: trendu Cardmarket w złotych#{rate(overview.rate)}. Przy starszych kartach trend miesza egzemplarze w różnym stanie i z oceną. Najtaniej: najniższa cena karty na stanie w polskim sklepie, bez dostawy.",
        expensive_cards_table(ranking)
      ]),
      section(
        "Najdroższa karta z nowych rozszerzeń",
        list(
          Enum.map(overview.new_sets, fn row ->
            "#{row.card.expansion_name}: #{link(row.card.name, url_from_path(row.card.public_path))}, #{Format.whole_price(row.value)}"
          end)
        )
      )
    ])
  end

  def card_value(seo, %{spread: spread, examples: examples}) do
    page(seo, Date.utc_today(), [
      spread &&
        section("Ile kosztuje karta Pokémon", [
          "Połowa z #{Format.number(spread.count)} angielskich kart na stanie w polskich sklepach kosztuje najwyżej #{Format.whole_price_ceiling(spread.median)}, a 9 na 10 – najwyżej #{Format.whole_price_ceiling(spread.ninetieth)}. Każda karta liczy się raz, z ceną najtańszej oferty w polskim sklepie, bez dostawy.",
          table(
            ["Cena", "Karty", "Udział"],
            Enum.map(spread.bins, fn bin ->
              [spread_range(bin), Format.number(bin.count), spread_share(bin.count, spread.count)]
            end)
          )
        ]),
      examples != [] &&
        section("Co kupisz za złotówkę, a co za tysiąc", [
          "Karty, które polskie sklepy sprzedają za mniej więcej tyle, ile kosztują na Cardmarket.",
          table(
            ["Za około", "Karta", "Rozszerzenie", "Cena w sklepie"],
            Enum.map(examples, fn %{price: price, row: row} ->
              [
                Format.whole_price(price),
                link("#{row.card.name} #{row.card.number}", url_from_path(row.card.public_path)),
                row.card.expansion_name,
                "#{Format.price(row.offer.price)} w sklepie #{OfferComponents.shop_name(row.offer)}"
              ]
            end)
          )
        ]),
      section(
        "Jak sprawdzić wartość karty",
        list([
          "Numer: na dole karty, np. 161/131 – karta 161 z rozszerzenia, które ma 131 kart; obok kod rozszerzenia i język. Numer większy niż liczba kart oznacza kartę sekretną. Na starych kartach numer jest w prawym dolnym rogu.",
          "Wersja: zwykła, reverse holo albo pierwsze wydanie (znaczek „Edition 1” na starych kartach) mają osobne ceny.",
          "Stan: zagięcia, rysy i obite rogi wyraźnie obniżają cenę.",
          "Cena: wyszukaj kartę po nazwie albo numerze (także 161/131) na #{Paths.url(Paths.cards())}; strona karty ma ceny w sklepach i cenę na Cardmarket.",
          "Ocena (grading): tylko przy kartach wartych setki złotych i w idealnym stanie."
        ])
      ),
      section(
        "Ocena, czyli grading",
        list([
          "Firma gradingowa ocenia stan karty w skali od 1 do 10 i zamyka ją w plastikowym etui z etykietą (slab).",
          "Firmy: PSA, CGC, Beckett, TAG, SGC (USA), ACE, MGC (Wielka Brytania), PCA (Francja), AP Grading (Niemcy).",
          "Warto przy kartach wartych setki albo tysiące złotych, w idealnym stanie, na sprzedaż. Nie warto przy kartach za kilka złotych, ze śladami gry albo do grania.",
          "Koszt i czas oczekiwania: #{link("przewodnik po gradingu", url_for(Paths.url(Paths.page({:article, :grading}))))}."
        ])
      ),
      section(
        "Za ile sprzedasz kartę",
        "Sklep, który skupuje karty, zapłaci mniej niż jego cena sprzedaży. Na Cardmarket dostaniesz więcej, ale zapłacisz prowizję i sam wyślesz kartę."
      )
    ])
  end

  defp spread_range(%{from: from, to: to}) do
    cond do
      Decimal.eq?(from, 0) -> "poniżej #{Format.band_price(to)}"
      is_nil(to) -> "od #{Format.band_price(from)}"
      true -> Format.band_range(from, to)
    end
  end

  defp spread_share(count, total) do
    case round(count * 100 / total) do
      0 when count > 0 -> "<" <> Format.percent(1)
      share -> Format.percent(share)
    end
  end

  # As the article: an offer it does not judge has no verdict, not "no
  # Cardmarket price".
  defp expensive_card_verdict(verdict) do
    if verdict && VerdictComponents.single_verdict_shown?(verdict),
      do: VerdictComponents.single_verdict_label(verdict),
      else: ""
  end

  defp rate(nil), do: ""
  defp rate(rate), do: " po kursie NBP #{Format.rate(rate.rate)} zł za euro"

  defp expensive_cards_table(rows) do
    table(
      ["Karta", "Rozszerzenie", "Cena rynkowa", "Najtaniej w Polsce", "Ocena"],
      Enum.map(rows, fn row ->
        [
          link("#{row.card.name} #{row.card.number}", url_from_path(row.card.public_path)),
          row.card.expansion_name,
          Format.whole_price(row.value),
          if(row.offer,
            do:
              "#{Format.price(row.offer.price)} w sklepie #{OfferComponents.shop_name(row.offer)}",
            else: "brak na stanie"
          ),
          expensive_card_verdict(row.verdict)
        ]
      end)
    )
  end

  @doc "The deck page: what it counts, then the decks of a tournament with what each costs today."
  @spec deck_price(SEO.t(), map()) :: String.t()
  def deck_price(seo, examples) do
    page(seo, Date.utc_today(), [
      section(DeckText.examples_title(), [
        "#{DeckText.tournament(examples)} #{link("Limitless", examples.url)}",
        table(
          [
            gettext("Talia"),
            gettext("Miejsce"),
            gettext("Trudność"),
            gettext("Cena z dostawą"),
            gettext("Karty"),
            gettext("Cardmarket (szacunek)")
          ],
          for deck <- examples.decks do
            [
              deck.name,
              Integer.to_string(deck.place),
              DeckText.difficulty(deck.difficulty),
              Format.shop_price(deck.price),
              DeckText.priced_cards(deck),
              if(deck.whole_order, do: Format.shop_price(deck.whole_order), else: "–")
            ]
          end
        ),
        DeckText.difficulty_words_note(),
        DeckText.cardmarket_note(examples)
      ])
    ])
  end

  @doc """
  The graded cards list: today's counts, then the priciest slabs with their
  grade, shop and price, beside the cheapest ungraded offer of the same card
  and the card's Cardmarket trend.
  """
  @spec graded_cards(SEO.t(), map()) :: String.t()
  def graded_cards(seo, result) do
    page(seo, result.on, [
      section(gettext("Gradowane karty dziś"), [
        graded_counts(result),
        gettext(
          "Obok ceny gradowanej karty pokazujemy cenę tej samej karty bez gradingu i trend Cardmarket."
        ),
        gettext(
          "Ceny sklepów są bez dostawy, chyba że przy sklepie jest napisane „z wysyłką”. Trend Cardmarket jest bez wysyłki."
        ),
        if(result.slabs == [],
          do: link(gettext("Karty w sklepach"), url_for(Paths.cards()))
        ),
        if(result.slabs != [], do: graded_table(result.slabs))
      ])
    ])
  end

  defp graded_counts(%{graded: 0}),
    do: gettext("Dziś żaden sklep, który sprawdzamy, nie ma karty z oceną na stanie.")

  defp graded_counts(%{graded: graded, graded_shops: shops, raw: raw, raw_shops: raw_shops}) do
    gettext(
      "Dziś %{graded} z oceną w %{graded_shops}; %{raw} bez oceny w %{raw_shops}. Liczymy tylko angielskie karty.",
      graded: Format.offers(graded),
      graded_shops: Format.in_shops(shops),
      raw: Format.offers(raw),
      raw_shops: Format.in_shops(raw_shops)
    )
  end

  defp raw_note(raw),
    do: if(note = ListingComponents.card_offer_note(raw), do: ", " <> note, else: "")

  defp graded_table(slabs) do
    table(
      [
        gettext("Karta"),
        gettext("Rozszerzenie"),
        gettext("Ocena"),
        gettext("Cena gradowanej"),
        gettext("Sklep"),
        gettext("Bez gradingu"),
        gettext("Trend Cardmarket")
      ],
      Enum.map(slabs, fn slab ->
        [
          if(slab.path,
            do:
              link(
                "#{slab.card.name} #{slab.card.number}",
                url_from_path(slab.path)
              ),
            else: "#{slab.card.name} #{slab.card.number}"
          ),
          slab.expansion_name || "",
          slab.grading,
          Format.shop_price(slab.price),
          link(OfferComponents.card_row_name(slab), OfferComponents.offer_url(slab)),
          if(slab.raw,
            do:
              price_in_shop(
                slab.raw.price,
                OfferComponents.card_row_name(slab.raw) <> raw_note(slab.raw)
              ),
            else: gettext("brak")
          ),
          if(slab.cardmarket,
            do: Format.price(slab.cardmarket),
            else: gettext("Brak ceny Cardmarket")
          )
        ]
      end)
    )
  end

  def product(seo, page) do
    product = page.product

    page(seo, page.today, [
      section(gettext("Werdykt"), list(verdict_facts(page))),
      section(gettext("Produkt"), list(product_facts(product))),
      section(gettext("Oferty"), offers_table(page.offers, page.compared, page.today)),
      retail_deals(gettext("W sieciówkach"), page.retail_deals),
      page.booster_set && pull_rates(page.booster_set)
    ])
  end

  def expansion(
        seo,
        today,
        %{set: set},
        summaries,
        query \\ "",
        product_count \\ nil,
        other_editions \\ nil
      ) do
    products = product_count || length(summaries)

    page(seo, today, [
      search_results(query != "", products, set),
      section(
        gettext("Produkty"),
        [other_editions_note(other_editions), prices_note(summaries), products_table(summaries)]
      ),
      set && pull_rates(set),
      set && set.rarities != [] && cards(set, query)
    ])
  end

  # A set page offers the products the chosen edition leaves out whenever it
  # has some, as its empty state does when nothing else matches.
  defp other_editions_note(nil), do: nil
  defp other_editions_note(other_editions), do: other_editions_line(other_editions)

  # A search says what it found in both lists, and that it found nothing only
  # when neither holds a match.
  defp search_results(false, _products, _set), do: nil

  defp search_results(true, products, set) do
    cards = set && Cards.SetCards.card_count(set.rarities)

    body =
      if products == 0 and (cards || 0) == 0,
        do: gettext("Nic nie znaleźliśmy."),
        else:
          gettext("%{products} i %{cards}",
            products: Format.products(products),
            cards: Format.cards(cards || 0)
          )

    section(gettext("Wyniki"), body)
  end

  def single(seo, page, history) do
    card = page.card
    today = Date.utc_today()
    stamped = stamped_lines(page)

    page(seo, today, [
      if(singles?(),
        do:
          section(
            gettext("Ceny"),
            list(
              Enum.flat_map(offered_answers(page), &single_answers(&1, page)) ++
                [unoffered_trend(page), first_edition_trend(page)] ++
                stamped ++ [old_card_note(page, stamped)]
            )
          ),
        else:
          section(
            "Cardmarket",
            [cardmarket_trend(page)] ++ stamped ++ [old_card_note(page, stamped)]
          )
      ),
      history_section(history, Cards.Guide.primary(page).variant),
      section(
        gettext("Karta"),
        list([
          gettext("Numer: %{number}", number: Cards.Guide.printed_number(card)),
          gettext("Rozszerzenie") <>
            ": " <>
            link(
              page.expansion_name,
              SEO.Expansion.url(card.tcgdex_set.cardmarket_expansion_id, page.expansion_name)
            ),
          card.rarity && gettext("Rzadkość") <> ": " <> Cards.Rarities.label(card.rarity)
        ])
      ),
      singles?() && card_offers(page, today)
    ])
  end

  # The card's stored Cardmarket trend, in the words of its page (SingleLive):
  # the section's subtitle, then the note counting the days until the chart has
  # enough or, from that count, the sentence the page prints above the chart.
  defp history_section(%{points: []}, variant) do
    section(
      gettext("Historia ceny Cardmarket"),
      [
        history_subtitle(variant),
        gettext("Nie mamy jeszcze zapisanej historii ceny tej karty.")
      ]
    )
  end

  defp history_section(history, variant) do
    section(
      gettext("Historia ceny Cardmarket"),
      [
        history_subtitle(variant),
        history_sentence(history)
      ]
    )
  end

  defp history_sentence(%{points: points} = history) do
    if length(points) < PriceChart.min_days() do
      points |> Enum.map(&elem(&1, 0)) |> PriceChart.few_days_note()
    else
      gettext(
        "Ceny z %{days} (od %{first} do %{last}): najniżej %{low}, najwyżej %{high}.",
        days: Format.days(length(points)),
        first: Format.date(history.first),
        last: Format.date(history.last),
        low: Format.limit_price(history.low),
        high: Format.limit_price(history.high)
      )
    end
  end

  defp history_subtitle(variant) do
    gettext(
      "trend na Cardmarket, bez dostawy · wersja: %{print} · wszystkie języki i stany kart",
      print: variant |> Cards.History.print() |> ListingComponents.card_variant_label()
    )
  end

  # A card older than the Sword & Shield era: its trend mixes copies in
  # different condition and graded ones, as the most expensive cards page says.
  # The warning follows the Cardmarket figure the page writes, not one it
  # leaves out.
  defp old_card_note(%{card: card} = page, stamped) do
    if Expensive.old_card?(card) and (cardmarket_shown?(page) or stamped != []) do
      CardText.old_card_note()
    end
  end

  # The Cardmarket figures the page writes: the reference beside any print it
  # answers for, and the card's own trend where the page states it. A page that
  # writes neither talks about no trend: the sentence that says Cardmarket has
  # no price for it states no figure.
  defp cardmarket_shown?(%{abroad_only?: abroad_only?} = page) do
    trend? = not is_nil(Market.in_market(page.price && page.price.trend, page.rate, page.market))

    if singles?() do
      Enum.any?(
        offered_answers(page),
        &(&1.reference != nil and (&1.cheapest != nil or not abroad_only?))
      ) or (unoffered_trend?(page) and trend?) or Cards.Guide.ordinary_trend(page) != nil
    else
      trend?
    end
  end

  # Where no shop delivers the card, the page states the card's own trend.
  defp unoffered_trend?(page),
    do: page.abroad_only? and Enum.all?(page.answers, &is_nil(&1.cheapest))

  # Where no shop delivers the card, its Cardmarket trend is the answer.
  defp unoffered_trend(page) do
    if unoffered_trend?(page), do: cardmarket_trend(page)
  end

  # Cardmarket's trend does not tell editions apart, so a first edition's answer
  # leaves it out (`cardmarket_note/2`) and it is said as the card's, as on the
  # HTML page.
  defp first_edition_trend(page) do
    answer = Cards.Guide.primary(page)

    if answer.reference && answer.cheapest &&
         ListingComponents.first_edition?(answer.cheapest),
       do: cardmarket_trend(if answer.variant == :reverse, do: with_holo_trend(page), else: page)
  end

  defp with_holo_trend(page), do: put_in(page.price.trend, page.price.trend_holo)

  # A card nobody sells is said once, in its answer, not again as an empty table.
  defp card_offers(page, today) do
    if page.offers != [], do: section(gettext("Oferty"), card_offers_table(page, today))
  end

  defp cardmarket_trend(%{price: price, rate: rate, market: market} = page) do
    trend = price && price.trend

    case Market.in_market(trend, rate, market) do
      nil -> no_cardmarket_price(page)
      value -> trend_sentence(value, trend)
    end
  end

  # Beside a stamped version's price, it is the ordinary card that has none.
  defp no_cardmarket_price(page) do
    if Cards.Guide.stamped_prices(page) == [],
      do: gettext("Brak ceny Cardmarket."),
      else:
        "#{Format.capitalize_first(gettext("zwykła karta"))}: #{gettext("Brak ceny Cardmarket.")}"
  end

  defp trend_sentence(value, eur) do
    if Region.current().market.currency == "EUR",
      do: gettext("Trend Cardmarket: %{price}, bez dostawy.", price: Format.price(value)),
      else:
        gettext("Trend Cardmarket: %{price} (%{eur}), bez dostawy.",
          price: Format.price(value),
          eur: Format.eur(eur)
        )
  end

  # The card's stamped versions, and how to recognise one, as on the HTML page.
  defp stamped_lines(page) do
    case Cards.Guide.stamped_prices(page) do
      [] ->
        []

      versions ->
        Enum.map(
          versions,
          &"#{Format.capitalize_first(CardText.stamp_label(&1.stamp))}. #{trend_sentence(&1.price, &1.eur)}"
        ) ++ [CardText.stamp_note()]
    end
  end

  defp singles?, do: Region.singles?(Region.current())

  def not_found do
    """
    # #{gettext("Nie znaleziono")}

    #{gettext("Tej strony nie ma w TCG Cheap. Spis stron: %{url}", url: url(~p"/llms.txt"))}
    """
  end

  @doc """
  A page's Markdown: its title, its answer, its URL and, where the page has
  one day behind its figures, that date, then its sections.
  """
  def page(seo, today, sections) do
    [
      "# #{seo.title}",
      "> #{seo.description}",
      source(seo, today)
      | Enum.filter(sections, &is_binary/1)
    ]
    |> Enum.join("\n\n")
    |> Kernel.<>("\n")
  end

  # The shops page has no single day: its counts are each shop's own last read
  # and its delivery terms are hand-kept, so it prints the URL alone.
  defp source(seo, nil), do: gettext("Strona: %{url}", url: seo.canonical)

  defp source(seo, today),
    do:
      gettext("Strona: %{url}", url: seo.canonical) <>
        "\n" <> gettext("Stan na: %{date}", date: Date.to_iso8601(today))

  @doc "A section: its title over its paragraphs, lists and tables."
  def section(title, body),
    do: Enum.join(["## #{title}" | body |> List.wrap() |> Enum.reject(&is_nil/1)], "\n\n")

  @doc "Bullet points, one item a line."
  def list(items),
    do: items |> Enum.reject(&(&1 in [nil, false])) |> Enum.map_join("\n", &"- #{&1}")

  @doc "A table: its header row over its rows."
  def table(header, rows) do
    lines =
      [header, Enum.map(header, fn _ -> "---" end) | rows]
      |> Enum.map(fn cells -> "| " <> Enum.map_join(cells, " | ", &cell/1) <> " |" end)

    Enum.join(lines, "\n")
  end

  defp cell(text), do: String.replace(text, "|", "\\|")

  # The typical price of each shop's item alone, or with delivery when a shop
  # abroad is the cheapest.
  defp typical_fact(verdict) do
    typical = Format.limit_price(verdict.typical)
    count = verdict.typical_shops

    if verdict.typical_with_delivery,
      do:
        gettext("Typowa cena w sklepach: %{typical} (mediana z %{count} sklepów, z dostawą)",
          typical: typical,
          count: count
        ),
      else:
        gettext(
          "Typowa cena w sklepach: %{typical} (mediana cen produktu bez dostawy z %{count} sklepów)",
          typical: typical,
          count: count
        )
  end

  @doc "A markdown link; the URL in angle brackets, as a shop's may hold spaces or parentheses."
  def link(text, url), do: "[#{String.replace(text, ~w([ ]), &("\\" <> &1))}](<#{url}>)"

  defp verdict_facts(%{verdict: verdict, past: past} = page) do
    [
      gettext("Ocena: %{verdict}", verdict: VerdictComponents.verdict_label(verdict)),
      verdict.cheapest && cheapest_offer(verdict.cheapest, page.preorder?),
      page.preorder? && VerdictComponents.preorder_note(page.premiere, page.premiere_in),
      verdict.typical_source == :shops && typical_fact(verdict)
    ] ++
      cardmarket_facts(verdict) ++
      [
        VerdictComponents.good_limit(verdict) &&
          gettext("Dobra cena do %{good}, normalna do %{normal}",
            good: Format.limit_price(verdict.good_max),
            normal: Format.limit_price(verdict.normal_max)
          ),
        VerdictComponents.history_limit_note(verdict, past),
        past.typical && VerdictComponents.usual_price_note(past),
        page.cardmarket_price && cardmarket_trend_fact(page)
      ]
  end

  # The basis of a verdict rated against Cardmarket alone, and why its price
  # is not rated good when a delivery costs more than the product.
  defp cardmarket_facts(verdict) do
    [
      verdict.typical_source == :cardmarket && verdict.status in [:good, :normal, :expensive] &&
        VerdictComponents.cardmarket_basis_note(verdict),
      VerdictComponents.capped_note(verdict)
    ]
  end

  defp cheapest_offer(cheapest, preorder?) do
    values = [
      price: Format.price(cheapest.price),
      shop: OfferComponents.quoted_shop_name(cheapest, OfferComponents.delivered_term(cheapest))
    ]

    if preorder?,
      do: gettext("Najtańsza oferta (przedsprzedaż): %{price} – %{shop}", values),
      else: gettext("Najtańsza oferta: %{price} – %{shop}", values)
  end

  defp cardmarket_trend_fact(%{cardmarket_delivered_price: nil} = page),
    do:
      gettext("Trend Cardmarket: %{price} bez dostawy",
        price: Format.price(page.cardmarket_price)
      )

  defp cardmarket_trend_fact(page) do
    gettext("Trend Cardmarket: %{price} bez dostawy, %{delivered} z przesyłką z Niemiec",
      price: Format.price(page.cardmarket_price),
      delivered: Format.price(page.cardmarket_delivered_price)
    )
  end

  defp product_facts(product) do
    [
      gettext("Rodzaj") <> ": " <> Kinds.label(product.kind),
      product.edition && gettext("Wersja językowa") <> ": " <> Editions.label(product.edition),
      product.set_name && product.cardmarket_expansion_id &&
        gettext("Rozszerzenie") <>
          ": " <>
          link(
            product.set_name,
            SEO.Expansion.url(product.cardmarket_expansion_id, product.set_name)
          )
    ]
  end

  # As on the HTML pages: apart from the shop offers, never in the verdict.
  defp retail_deals(_title, []), do: nil

  defp retail_deals(title, deals) do
    section(title, [
      gettext(
        "Ceny z gazetek sieci i zgłoszeń z konkretnych sklepów. Dostępność bywa różna, więc nie wliczamy ich do oceny."
      ),
      table(
        [
          pgettext("markdown", "Sieć"),
          gettext("Produkt"),
          pgettext("markdown", "Cena"),
          pgettext("markdown", "Kiedy"),
          gettext("Źródło")
        ],
        Enum.map(deals, fn deal ->
          [
            RetailDeal.chain_name(deal.chain),
            if(deal.product,
              do:
                link(
                  ArticleMarkdown.link_label(deal.title),
                  Paths.url(Paths.product(deal.product.slug))
                ),
              else: ArticleMarkdown.literal(deal.title)
            ),
            Format.price(deal.price),
            Enum.join(
              Enum.reject(
                [
                  Format.days(deal.starts_on, deal.ends_on),
                  deal.note && ArticleMarkdown.literal(Format.recorded(deal.note))
                ],
                &is_nil/1
              ),
              ", "
            ),
            link(gettext("źródło"), deal.source_url)
          ]
        end)
      )
    ])
  end

  defp offers_table([], _compared, _today),
    do: gettext("Żaden sklep nie ma teraz tej oferty.")

  # At the compared price, as the HTML rows: a shop abroad's with delivery.
  # In its order too: in stock, pre-orders, then the shops without it.
  defp offers_table(offers, compared, today) do
    table(
      [gettext("Sklep"), pgettext("markdown", "Cena"), gettext("Dostępność")],
      offers
      |> Enum.sort_by(&{not &1.in_stock, not &1.preorder})
      |> Enum.map(fn offer ->
        [
          link(offer_shop(offer, compared[offer.id]), OfferComponents.offer_url(offer)),
          Format.price(compared[offer.id] || offer.price),
          availability(offer, today)
        ]
      end)
    )
  end

  # With the shop's delivery as the HTML row states it: "Skład Gier (dostawa od
  # 14,99 zł)", "Bangerpack (wysyłka ze Szwecji · w tym dostawa 53,22 zł)".
  defp offer_shop(offer, compared),
    do: shop_with_note(offer, OfferComponents.offer_delivery_line(offer, compared))

  # A price with delivery in it has no delivery column to say that it holds the
  # import charges too.
  defp card_offer_shop(offer) do
    note = OfferComponents.card_shop_note(offer)
    import = !OfferComponents.bare_card_price?(offer) && ShopsText.import_note(offer.shop)

    shop_with_note(offer, if(import, do: note <> ", " <> import, else: note))
  end

  defp shop_with_note(offer, nil), do: OfferComponents.shop_name(offer)
  defp shop_with_note(offer, note), do: "#{OfferComponents.shop_name(offer)} (#{note})"

  # An offer counts as current for a few days after a shop's last fetch; as
  # the HTML page does, an older one says when it was checked.
  defp availability(offer, today) do
    case DateTime.to_date(offer.last_seen_at) do
      ^today ->
        stock(offer)

      checked_on ->
        gettext("%{stock}, sprawdzono %{when}",
          stock: stock(offer),
          when: Format.days_ago(checked_on, today)
        )
    end
  end

  defp stock(%{in_stock: true}), do: gettext("na stanie")
  defp stock(%{preorder: true}), do: gettext("przedsprzedaż")
  defp stock(_offer), do: gettext("brak na stanie")

  defp cards_table([], true), do: gettext("Brak kart na stanie.")
  defp cards_table([], false), do: gettext("Brak kart.")

  # The page's card row prices a card by its Cardmarket trend alone (see
  # `ListingComponents.card_row/1`): every region's list reads the same here.
  defp cards_table(cards, _shops_only), do: cardmarket_cards_table(cards)

  # Cardmarket's trend alone: the column names it, as the page's caption on a
  # price no shop has names it.
  defp cardmarket_cards_table(cards) do
    table(
      [gettext("Karta"), gettext("Rozszerzenie"), gettext("Trend Cardmarket")],
      Enum.map(cards, fn row ->
        price = Cards.Guide.price(row)

        [
          link("#{row.card.name} #{row.card.number}", url_from_path(row.path)),
          row.expansion_name,
          if(price, do: Format.price(price), else: gettext("Cena nieznana"))
        ]
      end)
    )
  end

  # As above the list on the page: which prices hold a delivery.
  defp prices_note([]), do: nil
  defp prices_note(_summaries), do: RegionText.list_prices_note()

  defp products_table([]), do: gettext("Brak produktów.")

  defp products_table(summaries) do
    table(
      [
        gettext("Produkt"),
        gettext("Rodzaj"),
        pgettext("markdown", "Najtaniej"),
        gettext("Ocena")
      ],
      Enum.map(summaries, fn %{product: product, verdict: verdict} = summary ->
        [
          link(product.name, Paths.url(Paths.product(product.slug))),
          Kinds.label(product.kind),
          cheapest(summary),
          VerdictComponents.verdict_label(verdict) <>
            if(
              verdict.typical_source == :cardmarket &&
                verdict.status in [:good, :normal, :expensive],
              do: gettext(" (względem Cardmarket z wysyłką)"),
              else: ""
            )
        ]
      end)
    )
  end

  # The verdict beside it says why, in the page's words.
  defp cheapest(%{verdict: %{cheapest: nil}}), do: "–"

  defp cheapest(%{verdict: %{cheapest: cheapest}} = summary) do
    offer = price_in_shop(cheapest.price, OfferComponents.priced_shop_name(cheapest))

    cond do
      summary.preorder? and summary.premiere ->
        gettext("%{offer} (przedsprzedaż, premiera %{date})",
          offer: offer,
          date: Format.date(summary.premiere)
        )

      summary.preorder? ->
        gettext("%{offer} (przedsprzedaż)", offer: offer)

      true ->
        offer
    end
  end

  defp price_in_shop(price, shop),
    do: gettext("%{price} – %{shop}", price: Format.price(price), shop: shop)

  # With the caveats the HTML table states: a rate for one card of the
  # rarity, another set's rates standing in, a smaller pack than they count.
  defp pull_rates(%{pull_rates: %{rates: [_ | _]} = pull_rates} = set) do
    notes =
      [
        Map.get(set, :smaller_pack?) && smaller_pack_note(set.standard_pack_size),
        pull_rates.borrowed_from &&
          gettext(
            "Tego setu nikt jeszcze nie policzył: to szanse z wcześniejszego setu (%{set}), niezweryfikowane dla tego setu.",
            set: pull_rates.borrowed_from
          ),
        # The sources go in after the doubled full stop is mended: a URL may hold "..".
        "To szacunki społeczności, sprawdzone %{date}. Źródła: %{sources}"
        |> gettext(date: Format.date(pull_rates.checked_on), sources: "%{sources}")
        |> Format.sentence()
        |> String.replace("%{sources}", Enum.map_join(pull_rates.sources, ", ", & &1.url))
      ]

    rows =
      Enum.map(pull_rates.rates, fn %{rarity: rarity, rate: rate} ->
        [
          if(rate.card,
            do: "#{rarity} (#{gettext("konkretna karta: %{name}", name: rate.card)})",
            else: rarity
          ),
          Format.odds(rate)
        ]
      end)

    section(gettext("Szanse na drop (pull rates)"), [
      list(notes),
      table([gettext("Rzadkość"), gettext("Szansa w paczce")], rows)
    ])
  end

  defp pull_rates(_set), do: nil

  defp smaller_pack_note(nil),
    do:
      gettext(
        "Te szanse dotyczą zwykłej paczki. W tej paczce jest mniej kart, więc szanse są niższe – o ile, nie wiadomo."
      )

  defp smaller_pack_note(count),
    do:
      gettext(
        "Te szanse dotyczą zwykłej paczki %{count} kart. W tej paczce jest mniej kart, więc szanse są niższe – o ile, nie wiadomo.",
        count: count
      )

  # Every card of the set by rarity, at its Cardmarket trend, as the set page
  # lists them.
  defp cards(set, query) do
    section(
      gettext("Lista kart (%{cards})", cards: set_cards_count(set, query)),
      Enum.map(set.rarities, fn %{rarity: rarity, cards: cards} ->
        "### #{rarity || gettext("Bez rzadkości")}\n\n" <> list(Enum.map(cards, &card_line/1))
      end)
    )
  end

  # A search counts its matches of the set's whole count; the plain list, its cards.
  defp set_cards_count(set, ""), do: Format.cards(Cards.SetCards.card_count(set.rarities))

  defp set_cards_count(set, _query),
    do: TcgCheapWeb.SetComponents.matching_cards(set.rarities, set.card_count)

  defp card_line(card) do
    name = "#{card.name} #{card.number}"
    title = if card.public_path, do: link(name, url_from_path(card.public_path)), else: name

    case Cards.Guide.price(card) do
      nil ->
        title

      price ->
        gettext("%{title}: %{price} (trend Cardmarket, bez dostawy)",
          title: title,
          price: Format.price(price)
        )
    end
  end

  # A patterned print is a reverse holo of its own: while shops sell one, a
  # plain reverse without an offer is not said to be out of stock.
  defp offered_answers(%{answers: answers, offers: offers, card: card}) do
    patterned? =
      Enum.any?(
        offers,
        &(&1.in_stock and is_nil(&1.grading) and ListingComponents.patterned?(&1, card.name))
      )

    Enum.reject(answers, &(patterned? and &1.variant == :reverse and is_nil(&1.cheapest)))
  end

  # The page's own answer is followed by its shop's delivery, which the price
  # may not include.
  defp single_answers(answer, page) do
    [first | others] =
      for {print, cheapest} <- cheapest_by_print(answer, page),
          do: single_answer(%{answer | cheapest: cheapest}, print, page)

    [first, answer == Cards.Guide.primary(page) && delivery_line(answer.cheapest) | others]
  end

  # Patterned prints are one variant, but each pattern has a price of its own.
  defp cheapest_by_print(%{variant: :special, cheapest: %{}}, page) do
    offers =
      for offer <- page.offers,
          offer.variant == :special and offer.in_stock and is_nil(offer.grading),
          price = page.compared[offer.id],
          do: %{offer | price: price}

    offers
    |> Enum.sort_by(& &1.price, Decimal)
    |> Enum.map(&{ListingComponents.print_label(&1, page.card), &1})
    |> Enum.uniq_by(&elem(&1, 0))
  end

  # Out of stock, the patterns are those of the offers the page lists.
  defp cheapest_by_print(%{variant: :special, cheapest: nil}, page) do
    prints =
      for %{variant: :special, grading: nil} = offer <- page.offers,
          uniq: true,
          do: {ListingComponents.print_label(offer, page.card), nil}

    if prints == [], do: [{ListingComponents.card_variant_label(:special), nil}], else: prints
  end

  defp cheapest_by_print(%{cheapest: nil} = answer, _page),
    do: [{ListingComponents.card_variant_label(answer.variant), nil}]

  defp cheapest_by_print(%{cheapest: offer}, page),
    do: [{ListingComponents.print_label(offer, page.card), offer}]

  defp delivery_line(nil), do: nil

  defp delivery_line(offer) do
    line = OfferComponents.card_delivery_line(offer)
    line && "#{Shops.name(offer.shop)}: #{line}"
  end

  defp single_answer(answer, print, page) do
    variant = with_condition(print, answer.cheapest)

    if is_nil(answer.cheapest) and page.abroad_only? do
      # Said once: the verdict is the answer. The ordinary print's trend is
      # beside it where only a special print is in stock, as on the HTML page.
      trend = if answer.variant == :normal, do: Cards.Guide.ordinary_trend(page)
      "#{variant}: #{RegionText.card_unavailable()}#{trend_note(trend)}"
    else
      price =
        if answer.cheapest,
          do:
            gettext("od %{price} – %{shop}",
              price: Format.price(answer.cheapest.price),
              shop: OfferComponents.card_shop_name(answer.cheapest)
            ),
          else: gettext("brak ofert bez gradingu na stanie")

      "#{variant}: #{price}#{cardmarket_note(answer, page)}#{answer_verdict(answer, page)}"
    end
  end

  defp answer_verdict(answer, page) do
    cond do
      # The print is named here, so this cannot read as said of the card.
      is_nil(answer.reference) and answer.variant != :special ->
        " (#{VerdictComponents.single_verdict_label(:unknown)})"

      # Without an offer the price already says so.
      is_nil(answer.cheapest) or Cards.Guide.misread_unknown?(page, answer) ->
        ""

      true ->
        " (#{VerdictComponents.single_verdict_label(answer.verdict)})"
    end
  end

  defp with_condition(print, nil), do: print

  defp with_condition(print, offer) do
    condition = OfferComponents.condition_label(offer.condition)
    if condition, do: "#{print}, #{condition}", else: print
  end

  # Beside a special print that is all the shops have, the ordinary one's
  # figure is its trend, as on the HTML page.
  defp cardmarket_note(%{variant: :normal, cheapest: nil} = answer, page) do
    case Cards.Guide.primary(page) do
      %{variant: :special, cheapest: %{}} -> trend_note(Cards.Guide.ordinary_trend(page))
      _ordinary -> reference_note(answer)
    end
  end

  # The trend does not tell editions apart, so it is not a first edition's.
  defp cardmarket_note(answer, _page) do
    if answer.cheapest && ListingComponents.first_edition?(answer.cheapest),
      do: "",
      else: reference_note(answer)
  end

  defp reference_note(%{reference: nil}), do: ""

  defp reference_note(%{reference_with_delivery?: false} = answer),
    do: trend_note(answer.reference)

  defp reference_note(answer) do
    trend_note(answer.trend) <>
      gettext("; Cardmarket z przesyłką: %{price}", price: Format.price(answer.reference))
  end

  defp trend_note(nil), do: ""

  defp trend_note(trend),
    do: gettext("; trend Cardmarket, bez dostawy: %{price}", price: Format.price(trend))

  # At the compared price, as the HTML rows: for a card without a shop at home
  # the item price, with each shop's delivery in a column of its own.
  defp card_offers_table(%{offers: offers, compared: compared} = page, today) do
    delivery? = page.abroad_only?

    table(
      [
        gettext("Sklep"),
        pgettext("markdown", "Cena"),
        delivery? && gettext("Dostawa"),
        gettext("Wariant"),
        gettext("Stan / grading"),
        gettext("Dostępność")
      ]
      |> Enum.filter(& &1),
      Enum.map(offers, fn offer ->
        [
          link(card_offer_shop(offer), OfferComponents.offer_url(offer)),
          Format.price(compared[offer.id] || offer.price),
          delivery? && (OfferComponents.card_delivery_line(offer) || ""),
          offer_print(offer, page),
          offer.grading || (offer.condition && condition(offer.condition)) || "",
          availability(offer, today)
        ]
        |> Enum.filter(&(&1 != false))
      end)
    )
  end

  defp offer_print(offer, page) do
    label = ListingComponents.print_label(offer, page.card)

    cond do
      not Cards.Guide.holo_beside_plain?(offer, page.offers) -> label
      ListingComponents.first_edition?(offer) -> "holo, " <> label
      true -> "holo"
    end
  end

  defp condition(condition),
    do:
      condition
      |> Atom.to_string()
      |> String.split("_")
      |> Enum.map_join(" ", &String.capitalize/1)

  # A card path from the domain, in the region's form.
  defp url_from_path(path), do: path |> Paths.localize() |> Paths.url()
end
