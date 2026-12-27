defmodule TcgCheapWeb.CrawlController do
  use TcgCheapWeb, :controller

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards
  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{
    Cache,
    Catalogue,
    Market,
    ProductFacets,
    ShopDirectory,
    Shops,
    Sitemap,
    Stock
  }

  alias TcgCheap.WebBotAuth

  alias TcgCheapWeb.{
    Article,
    Format,
    PageMarkdown,
    Paths,
    Region,
    SEO
  }

  # Every region's pages: each lists its home page, card list and set pages
  # alike; a product page where its region's shops have it in stock now
  # (`TcgCheapWeb.SEO.Product.metadata/1`), and the Polish articles. Card
  # pages only in Poland's, where the card is in stock: elsewhere they are
  # indexed too (`TcgCheapWeb.SEO.Single.metadata/1`) and their set pages link
  # them, but most of their offers are the same few Polish shops' offers
  # delivered abroad, so each region's copy of a card page reads much like the
  # others, and tens of thousands of them compete for the crawling the
  # regions' product and set pages need. `/sitemap.xml` is an index of one
  # sitemap per region.
  def sitemap(conn, _params) do
    entries =
      for region <- Region.all() do
        {"sitemap", [], [{"loc", [], [Paths.url("/sitemap-#{region.code}.xml")]}]}
      end

    conn
    |> put_resp_content_type("application/xml")
    |> send_resp(200, encode_sitemap("sitemapindex", entries))
  end

  # The bodies are a whole-site read that changes with the nightly fetches and
  # crawlers request them often, so they are shared like the other whole-site reads.
  # A body lists the products its region has in stock (`Stock.in_stock_ids/2`),
  # which the product pages read too: it is read again, at most once a minute,
  # when that set has changed, instead of naming products their pages no longer index.
  def region_sitemap(%{assigns: %{sitemap_region: code}} = conn, _params) do
    %{bodies: bodies} =
      Cache.fetch_covering(
        :sitemap_bodies,
        &sitemap_bodies/0,
        &(&1.stock == regional_stock(DateTime.utc_now())),
        :timer.minutes(1)
      )

    conn
    |> put_resp_content_type("application/xml")
    |> send_resp(200, Map.fetch!(bodies, code))
  end

  # The products each region outside Poland has in stock, by region code.
  defp regional_stock(now) do
    for region <- Region.all(), not Region.poland?(region), into: %{} do
      {region.code, Stock.in_stock_ids(region.market, now)}
    end
  end

  defp encode_sitemap(root, entries) do
    Saxy.encode!(
      {root, [{"xmlns", "http://www.sitemaps.org/schemas/sitemap/0.9"}], entries},
      version: "1.0",
      encoding: "UTF-8"
    )
  end

  # Each region's sitemap body, by region code, with the regional stock they list.
  defp sitemap_bodies do
    %{expansions: expansions, products: products, cards: cards} = listed_pages()
    stock = regional_stock(DateTime.utc_now())

    # A product page changes when its lowest price does. Card pages get no
    # date: the only daily card price we keep, the Cardmarket trend, moves a
    # little for most cards every day, and a date that is always today
    # teaches search engines to ignore the sitemap's dates altogether.
    # Another region's product pages carry no date.
    product_dates = products |> Enum.map(& &1.id) |> Sitemap.product_dates()

    # The guides read today's prices, so they change every day; the date
    # tells search engines to look again.
    today = Date.utc_today()

    bodies =
      Map.new(Region.all(), fn region ->
        products =
          if Region.poland?(region),
            do: Enum.map(products, &{&1, product_dates[&1.id]}),
            else: regional_products(stock[region.code])

        # Another region's set pages still follow the cards its shops have.
        {expansions, cards} =
          if Region.poland?(region),
            do: {regional_expansions(expansions, cards), cards},
            else: {regional_expansions(expansions, regional_cards(region)), []}

        entries =
          for {location, lastmod} <-
                region_locations(region, expansions, products, cards, today) do
            lastmod = lastmod && {"lastmod", [], [Date.to_iso8601(lastmod)]}
            {"url", [], [{"loc", [], [location]} | List.wrap(lastmod)]}
          end

        {region.code, encode_sitemap("urlset", entries)}
      end)

    %{bodies: bodies, stock: stock}
  end

  defp region_locations(region, expansions, products, cards, today) do
    at = &Paths.url(Paths.page_path(region, &1))

    # Every topic the region indexes: the three Poland already had (they read
    # today's prices, so they change every day), and its own articles, which
    # date themselves: today for a page that prices today, the day its facts
    # were checked for one that does not. An article a region keeps out of its
    # menus and does not release (`:articles_indexed`) stays out of the map:
    # the menus and the sitemap answer different questions.
    guides =
      for topic <- Article.indexed_topics(region),
          path = Paths.page_path(region, {:article, topic}),
          do: {Paths.url(path), guide_lastmod(region, topic, today)}

    # The graded list only where the region's shops have a graded card in
    # stock; it prices today, so it changes every day.
    graded =
      if Cards.Graded.any?(region.market), do: [{at.(:graded_cards), today}], else: []

    [{at.(:home), nil}, {at.(:products), nil}, {at.(:cards), nil}, {at.(:deck_price), today}] ++
      graded ++
      guides ++
      for(
        page <- [:shops],
        ShopDirectory.available?(region.market),
        path = Paths.page_path(region, page),
        is_binary(path),
        do: {Paths.url(path), today}
      ) ++
      Enum.map(expansions, fn {id, name} -> {at.({:expansion, Catalogue.slug(name, id)}), nil} end) ++
      Enum.map(products, fn {product, lastmod} -> {at.({:product, product.slug}), lastmod} end) ++
      Enum.map(cards, fn {_id, _name, path} ->
        {Paths.url(Paths.localize(region, path)), nil}
      end)
  end

  # Poland's released guides after its three pages above: the articles its
  # sitemap lists (`Article.indexed_topics/1`), each linked as the other
  # regions' lines link theirs.
  defp polish_guides do
    region = Region.poland()

    Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
      for topic <- Article.indexed_topics(region),
          not Map.has_key?(region.pages, topic),
          module = Article.for_topic(region, topic),
          into: "",
          do: "\n- " <> title_line(region, module)
    end)
  end

  # The other regions' articles, for the map: llms.txt is written in Polish, so
  # each line names the region in Polish and links the article under its own
  # title, in the language it is written in.
  defp other_regions do
    lines =
      for region <- Region.all(),
          not Region.poland?(region),
          modules = Article.modules(region),
          modules != [] do
        # llms.txt is Polish, so the region is named as the Polish chrome names it.
        name = Gettext.with_locale(TcgCheapWeb.Gettext, "pl", fn -> region.country.name() end)

        "- #{name} (#{String.upcase(region.language)}): #{region_titles(region, modules)}"
      end

    case lines do
      [] -> ""
      lines -> "## Inne regiony\n\n" <> Enum.join(lines, "\n") <> "\n"
    end
  end

  defp region_titles(region, modules) do
    # Both the titles and the links are the region's: a title may format a
    # date, and the URL is absolute like every other line of llms.txt.
    Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
      Enum.map_join(modules, " · ", &title_line(region, &1))
    end)
  end

  defp title_line(region, module) do
    url =
      region
      |> Article.path(module.topic())
      |> Paths.url()
      |> PageMarkdown.url_for()

    PageMarkdown.link(Article.link_title(module, region), url)
  end

  defp guide_lastmod(region, topic, today) do
    case Article.for_topic(region, topic) do
      nil -> today
      module -> module.updated_on(nil) || today
    end
  end

  # The cards a region's shops have in stock, where they sell singles at all
  # (`TcgCheapWeb.SEO.Single.metadata/1`: a region without singles shops keeps
  # its card pages out of search), for its set pages.
  defp regional_cards(region),
    do: if(Region.singles?(region), do: Cards.Guide.sitemap_cards(region.market), else: [])

  # A set whose cards the region's shops have in stock has its set page listed
  # there, whether or not the sealed products' list names it.
  defp regional_expansions(expansions, cards) do
    cards
    |> Enum.map(fn {id, name, _path} -> {id, name} end)
    |> Enum.concat(expansions)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp regional_products(in_stock) do
    [query: [filter: [id: [in: MapSet.to_list(in_stock)]], select: [:slug], sort: [:slug]]]
    |> Sealed.list_products!()
    |> Enum.map(&{&1, nil})
  end

  # Only products and cards a compared shop has in stock now, and their
  # expansions' set pages: the rest of the catalogue has no offer to compare,
  # so it stays reachable but isn't submitted.
  defp listed_pages do
    ids =
      DateTime.utc_now()
      |> Sealed.current_offers(:all, select: [:product_id, :price, :market_prices, :in_stock])
      |> Enum.filter(&(&1.in_stock and &1.product_id != nil))
      |> Shops.compared()
      |> Enum.map(& &1.product_id)
      |> Enum.uniq()

    products =
      Sealed.list_products!(
        query: [
          filter: [id: [in: ids]],
          select: [:slug, :cardmarket_expansion_id],
          sort: [:slug]
        ]
      )

    # Set pages under the names they are shown with: named expansions only.
    in_stock = MapSet.new(products, & &1.cardmarket_expansion_id)

    sealed_sets =
      %{query: "", kind: nil, edition: nil, expansion: nil}
      |> ProductFacets.read(Market.poland())
      |> Map.fetch!(:expansions)
      |> Enum.filter(&MapSet.member?(in_stock, &1.id))
      |> Map.new(&{&1.id, &1.name})

    cards = Cards.Guide.sitemap_cards(Market.poland())

    # A set whose cards are in stock but whose sealed products are not still
    # lists those cards, under the name their paths use.
    expansions =
      cards
      |> Map.new(fn {id, name, _path} -> {id, name} end)
      |> Map.merge(sealed_sets)
      |> Enum.sort()

    %{expansions: expansions, products: products, cards: cards}
  end

  # A map of the guide for AI agents (llmstxt.org): what it is, how it rates
  # a price, and the set pages of the sitemap, newest first, as markdown.
  # Keep in sync with robots.txt and the sitemap.
  def llms(conn, _params) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, Cache.fetch(:llms_txt, &llms_body/0))
  end

  defp llms_body do
    %{expansions: expansions, products: products, cards: cards} = listed_pages()
    products = Enum.frequencies_by(products, & &1.cardmarket_expansion_id)
    cards = Enum.frequencies_by(cards, &elem(&1, 0))

    sets =
      expansions
      |> Enum.reverse()
      |> Enum.map_join("\n", fn {id, name} ->
        counts =
          [
            Map.get(products, id) && in_stock_products(Map.fetch!(products, id)),
            Map.get(cards, id) && in_stock_cards(Map.fetch!(cards, id))
          ]
          |> Enum.reject(&is_nil/1)
          |> Enum.join(", ")

        "- #{PageMarkdown.link(name, PageMarkdown.url_for(SEO.Expansion.url(id, name)))}: #{counts}"
      end)

    """
    # TCG Cheap

    > Niezależna porównywarka cen Pokémon TCG w sklepach wysyłających do Polski: dla każdego produktu zamkniętego (boostery, booster boxy, Elite Trainer Boxy, puszki, kolekcje) i angielskiej karty pokazuje, gdzie jest teraz najtaniej i czy to dobra cena.

    #{Enum.join(PageMarkdown.method(), " ")} Bez kont. Strona jest po polsku.

    Każda strona ma wersję markdown: dodaj `.md` do adresu (strona główna: #{PageMarkdown.url_for(Paths.url(Paths.home()))}) albo wyślij nagłówek `Accept: text/markdown`.

    ## Strony

    - [Strona główna](#{PageMarkdown.url_for(Paths.url(Paths.home()))}): dzisiejsze okazje w sklepach i sieciówkach, wyszukiwarka produktów i kart, poradniki
    - [Ceny produktów](#{PageMarkdown.url_for(Paths.url(Paths.products()))}): produkty na stanie w sklepach z najniższą ceną i oceną
    - [Ceny kart](#{PageMarkdown.url_for(Paths.url(Paths.cards()))}): wszystkie angielskie karty z trendem Cardmarket, bez wysyłki, w przedziałach cenowych; przełącznik „Tylko w sklepach” zawęża do kart na stanie w sklepach
    - [Ile kosztuje booster Pokémon](#{PageMarkdown.url_for(Paths.url(Paths.page(:booster_prices)))}): poradnik zakupowy – co jest w blistrach, Booster Bundle, Elite Trainer Boxach, Booster Boxach, puszkach i kolekcjach, ile dopłacasz za dodatki ponad cenę boosterów (na przykładzie najnowszego setu) i kiedy co kupić; najtańszy booster każdego z ostatnich setów i okazje w sieciówkach
    - [Najdroższe karty Pokémon](#{PageMarkdown.url_for(Paths.url(Paths.page(:expensive_cards)))}): rekordy aukcji ze źródłami i najdroższe angielskie karty dziś z cenami w polskich sklepach
    - [Jak sprawdzić wartość karty Pokémon](#{PageMarkdown.url_for(Paths.url(Paths.page(:card_value)))}): jak znaleźć numer, wersję i stan karty, rozkład cen kart w polskich sklepach i kiedy opłaca się grading#{polish_guides()}

    ## Rozszerzenia

    #{sets}

    #{other_regions()}

    ## Optional

    - [Sitemap](#{url(~p"/sitemap.xml")}): wszystkie strony produktów, rozszerzeń i kart z ofertą na stanie
    """
  end

  defp in_stock_products(count),
    do:
      ngettext("%{number} produkt na stanie", "%{number} produkty na stanie", count,
        number: Format.number(count)
      )

  defp in_stock_cards(count),
    do:
      ngettext("%{number} karta na stanie", "%{number} karty na stanie", count,
        number: Format.number(count)
      )

  def robots(conn, _params) do
    body = """
    User-agent: *
    Disallow: /admin
    Disallow: /mcp
    Disallow: /health
    Disallow: /lang/
    Disallow: /region/
    # Each list's filters are their own uncached lists, and a crawler has the
    # list without them.
    Disallow: /*?*cena=
    Disallow: /*?*sort=

    Sitemap: #{url(~p"/sitemap.xml")}
    # A map of the guide for AI agents: #{url(~p"/llms.txt")}
    """

    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, body)
  end

  # The public key our requests to shops are signed with (TcgCheap.WebBotAuth),
  # itself signed for the authority it was asked at, as the directory draft
  # requires; only on our own host, so no other site can pass it off as its own.
  def signatures_directory(conn, _params) do
    with true <- conn.host == TcgCheapWeb.Endpoint.host(),
         {:ok, body, headers} <- conn |> request_url() |> URI.parse() |> WebBotAuth.directory() do
      conn
      |> merge_resp_headers(headers)
      |> put_resp_content_type("application/http-message-signatures-directory+json", nil)
      |> send_resp(200, body)
    else
      _no_directory -> send_resp(conn, 404, "")
    end
  end
end
