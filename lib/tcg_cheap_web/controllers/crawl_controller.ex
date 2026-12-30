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
    Sitemap,
    Stock
  }

  alias TcgCheap.WebBotAuth

  alias TcgCheapWeb.{
    Article,
    PageMarkdown,
    Paths,
    Region,
    RegionText,
    SEO,
    SiteComponents
  }

  # Every region's pages: each lists its home page, card list and set pages
  # alike; a product page where its region's shops sell it now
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
  # A body lists the products its region's shops sell (`Stock.offered_ids/2`),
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

  # The products each region's shops outside Poland sell, by region code.
  defp regional_stock(now) do
    for region <- Region.all(), not Region.poland?(region), into: %{} do
      {region.code, Stock.offered_ids(region.market, now)}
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
    %{expansions: expansions, products: products, cards: cards, set_names: set_names} =
      listed_pages()

    stock = regional_stock(DateTime.utc_now())

    # A product page changes when its lowest price does. Card pages get no
    # date: the only daily card price we keep, the Cardmarket trend, moves a
    # little for most cards every day, and a date that is always today
    # teaches search engines to ignore the sitemap's dates altogether.
    product_dates = products |> Enum.map(& &1.id) |> Sitemap.product_dates(Market.poland())

    # The guides read today's prices, so they change every day; the date
    # tells search engines to look again.
    today = Date.utc_today()

    bodies =
      Map.new(Region.all(), fn region ->
        products =
          if Region.poland?(region),
            do: Enum.map(products, &{&1, product_dates[&1.id]}),
            else: regional_products(stock[region.code], region.market)

        # Another region's set pages still follow the cards its shops have,
        # and its products: a pre-order may start there before it does here.
        {expansions, cards} =
          if Region.poland?(region),
            do: {regional_expansions(expansions, cards), cards},
            else:
              {regional_expansions(
                 expansions ++ named_expansions(products, set_names),
                 regional_cards(region)
               ), []}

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

  defp named_expansions(products, set_names) do
    for {product, _lastmod} <- products,
        name = set_names[product.cardmarket_expansion_id],
        uniq: true,
        do: {product.cardmarket_expansion_id, name}
  end

  defp regional_products(offered, market) do
    ids = MapSet.to_list(offered)
    dates = Sitemap.product_dates(ids, market)

    [
      query: [
        filter: [id: [in: ids]],
        select: [:slug, :cardmarket_expansion_id],
        sort: [:slug]
      ]
    ]
    |> Sealed.list_products!()
    |> Enum.map(&{&1, dates[&1.id]})
  end

  # Only products a compared shop sells now, a pre-order included, cards one
  # has in stock, and their expansions' set pages: the rest of the catalogue
  # has no offer to compare, so it stays reachable but isn't submitted.
  defp listed_pages do
    ids = Market.poland() |> Stock.offered_ids(DateTime.utc_now()) |> MapSet.to_list()

    products =
      Sealed.list_products!(
        query: [
          filter: [id: [in: ids]],
          select: [:slug, :cardmarket_expansion_id],
          sort: [:slug]
        ]
      )

    # Set pages under the names they are shown with: named expansions only.
    set_names =
      %{query: "", kind: nil, edition: nil, expansion: nil}
      |> ProductFacets.read(Market.poland())
      |> Map.fetch!(:expansions)
      |> Map.new(&{&1.id, &1.name})

    sealed_sets = Map.take(set_names, Enum.map(products, & &1.cardmarket_expansion_id))

    cards = Cards.Guide.sitemap_cards(Market.poland())

    # A set whose cards are in stock but whose sealed products are not still
    # lists those cards, under the name their paths use.
    expansions =
      cards
      |> Map.new(fn {id, name, _path} -> {id, name} end)
      |> Map.merge(sealed_sets)
      |> Enum.sort()

    %{expansions: expansions, products: products, cards: cards, set_names: set_names}
  end

  # A map of the guide for AI agents (llmstxt.org), in English as it covers every
  # region: what the guide is, each region's pages as Markdown under their own
  # titles, and Poland's set pages, newest first. Keep in sync with robots.txt
  # and the sitemap.
  def llms(conn, _params) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, Cache.fetch(:llms_txt, &llms_body/0))
  end

  defp llms_body do
    """
    # TCG Cheap

    > Independent price comparison for the Pokémon TCG in #{length(Region.all())} European countries. For sealed products and English single cards it shows which shop delivering to the buyer's country is cheapest now, and whether that is a good price. It is not a shop.

    Each country has its own pages, in its language and currency, with the shops that deliver there. Prices come from the shops' public product feeds, read once a day. A sealed product's price is rated against what shops ask today and asked in the last 30 days, or against Cardmarket when too few shops have it; a card's price is rated against Cardmarket. The publisher's suggested price is never used. Missing data is shown as missing.

    The product, set, card and guide pages also come as Markdown: add `.md` to the address, or send the header `Accept: text/markdown`.

    #{Enum.map_join(Region.all(), "\n\n", &region_pages/1)}

    ## Sets, prices in Poland

    #{polish_sets()}

    ## Optional

    - [Sitemap](#{url(~p"/sitemap.xml")}): each country's pages, with its set pages and the products its shops have in stock or on pre-order; single card pages are listed for Poland only
    """
  end

  defp region_pages(region) do
    country = Gettext.with_locale(TcgCheapWeb.Gettext, "en", fn -> region.country.name() end)

    pages =
      Region.with(region, fn ->
        Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn -> own_pages(region) end)
      end)

    links =
      Enum.map_join(pages, "\n", fn {title, path} ->
        "- " <> PageMarkdown.link(title, PageMarkdown.url_for(Paths.url(path)))
      end)

    "## #{country} (#{region.language}, #{region.market.currency})\n\n" <> links
  end

  # Titles and paths follow the current region and its locale.
  defp own_pages(region) do
    shops =
      if ShopDirectory.available?(region.market),
        do: [{RegionText.shops_title(), Paths.page(:shops)}],
        else: []

    guides =
      for guide <- region |> Article.indexed_topics() |> SiteComponents.guides(),
          do: {guide.title, guide.path}

    graded =
      if Cards.Graded.any?(region.market),
        do: [{gettext("Gradowane karty Pokémon w sklepach"), Paths.graded_cards()}],
        else: []

    [
      {gettext("Pokémon TCG – ceny kart, boosterów i boxów"), Paths.home()},
      {gettext("Ceny produktów"), Paths.products()},
      {gettext("Ceny kart"), Paths.cards()},
      {gettext("Cena talii"), Paths.page(:deck_price)}
    ] ++ graded ++ shops ++ guides
  end

  defp polish_sets do
    %{expansions: expansions, products: products, cards: cards} = listed_pages()
    products = Enum.frequencies_by(products, & &1.cardmarket_expansion_id)
    cards = Enum.frequencies_by(cards, &elem(&1, 0))

    expansions
    |> Enum.reverse()
    |> Enum.map_join("\n", fn {id, name} ->
      counts =
        [
          Map.get(products, id) && "sealed products in stock or on pre-order: #{products[id]}",
          Map.get(cards, id) && "cards in stock: #{cards[id]}"
        ]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(", ")

      "- #{PageMarkdown.link(name, PageMarkdown.url_for(SEO.Expansion.url(id, name)))}: #{counts}"
    end)
  end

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
