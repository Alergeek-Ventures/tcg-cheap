defmodule TcgCheapWeb.MarkdownController do
  @moduledoc """
  Markdown versions of the guide's pages (`TcgCheapWeb.PageMarkdown`), routed
  here by `TcgCheapWeb.MarkdownNegotiation`. They are alternates of the HTML
  pages: kept out of the index and pointing to the HTML as canonical. Each
  in its region's default language (`TcgCheapWeb.Locale` puts the region).
  """

  use TcgCheapWeb, :controller

  alias Plug.Conn.Status

  alias TcgCheap.Cards

  alias TcgCheap.Sealed.{
    BoosterGuide,
    Catalogue,
    Deals,
    Expansions,
    Market,
    ProductFacets,
    ProductList,
    ProductPage,
    SetPage,
    SetStock,
    ShopDirectory
  }

  alias TcgCheapWeb.BrowseLive.Filters

  alias TcgCheapWeb.{
    Article,
    ArticleMarkdown,
    CardRecords,
    PageMarkdown,
    Paths,
    Region,
    SEO,
    SetCanonical
  }

  # The home page, with today's deals in the region's market.
  def home(conn, _params) do
    deals = Deals.current(conn.assigns.region.market)
    seo = SEO.Home.metadata(%{})

    send_markdown(conn, seo, PageMarkdown.home(seo, deals, Date.utc_today()))
  end

  # The products list's first page, filtered as the HTML one is: a search, a
  # kind and an edition, English editions by default. A chosen expansion is
  # its set page, as it is there.
  def products(conn, params) do
    case expansion_param(params) do
      nil ->
        now = DateTime.utc_now()
        market = conn.assigns.region.market
        filters = list_filters(params, nil)
        {summaries, more?, count} = ProductList.browse(filters, 0, now, market)
        other_editions = other_editions(filters, market)
        seo = SEO.Products.metadata(params)

        send_markdown(
          conn,
          seo,
          PageMarkdown.products(seo, summaries, DateTime.to_date(now),
            count: count,
            more?: more?,
            edition: filters.edition,
            other_editions: other_editions
          )
        )

      expansion ->
        case Map.get(Expansions.names([expansion]), expansion) do
          name when is_binary(name) ->
            moved(conn, canonical_path(conn, expansion, name))

          _unknown ->
            not_found(conn)
        end
    end
  end

  # A search's products in the editions the chosen language leaves out, with
  # the path of the list that shows them. With every edition chosen there is
  # nothing to add, and no facet read.
  defp other_editions(%{query: ""}, _market), do: nil
  defp other_editions(%{edition: nil}, _market), do: nil

  defp other_editions(filters, market) do
    %{editions: editions} = ProductFacets.read(filters, market)
    count = ProductFacets.other_edition_count(filters, editions)

    if count > 0,
      do: {count, Filters.list_path(Map.put(filters, :mode, :products), edition: nil)}
  end

  # The current path of the list or set page this request belongs at, with the
  # query parameters as they came – `wersja` too. With `widok=karty` that path
  # is the card list, not the set page. A nested parameter has no place in a
  # redirect target, so it is left out and the other top-level parameters stay;
  # the HTML plug answers such a request with no redirect instead, and its
  # LiveView then patches to the list's own filters.
  defp canonical_path(conn, expansion, name) do
    params = for {key, value} <- conn.query_params, is_binary(value), into: %{}, do: {key, value}

    case SetCanonical.resolve(conn.path_params, params) do
      {:ok, path, kept} ->
        query = URI.encode_query(kept)
        if(query == "", do: path, else: path <> "?" <> query)

      :error ->
        SEO.Expansion.path(expansion, name)
    end
  end

  # The card list, as the HTML opens it: a search's cards, the chosen
  # expansion's cards when `rozszerzenie` names one, else the first page.
  def cards(conn, params) do
    region = conn.assigns.region
    query = query_param(params)
    expansion = expansion_param(params)
    band = band_param(params, region.market)
    name = expansion && Map.get(Expansions.names([expansion]), expansion)

    shops_only = params["dostepne"] == "1" and Region.singles?(region)
    {cards, more?, count} = cards_on_list(query, expansion, band, shops_only, region)

    rate = Market.cardmarket_rate(region.market, Date.utc_today())
    counts = card_counts(query, expansion, band, count, rate, region.market, shops_only)

    market = if Region.singles?(region), do: Cards.SinglesBanner.market(region.market)
    seo = SEO.Cards.metadata(%{}, market, count)

    send_markdown(
      conn,
      seo,
      PageMarkdown.cards(seo, cards, Date.utc_today(),
        count: count,
        more?: more?,
        set?: is_binary(name),
        set_banner: set_banner(name, expansion, region),
        filtered?:
          Region.singles?(region) and
            (query != "" or expansion != nil or band != nil or shops_only),
        shops_only: shops_only,
        band: band,
        counts: counts,
        rate_missing?: band != nil and is_nil(rate)
      )
    )
  end

  # The band counts the page prints: the plain list's, already cached with its
  # first page; the chosen band's own count for the missing-price filter; the
  # filtered list's otherwise. A numeric band's page prints none, so none are
  # read, and without an exchange rate no card has a band to count.
  defp card_counts(_query, _expansion, {_from, _to}, _count, _rate, _market, _shops_only),
    do: nil

  defp card_counts(_query, _expansion, _band, _count, nil, _market, _shops_only), do: nil

  defp card_counts(_query, _expansion, :missing, count, _rate, _market, _shops_only),
    do: %{bands: [], missing: count, total: count}

  defp card_counts("", nil, _band, _count, _rate, market, shops_only),
    do: Cards.Guide.discovery(market, shops_only).bands

  defp card_counts(query, expansion, _band, _count, _rate, market, shops_only),
    do:
      Cards.Guide.band_counts(
        %{query: query, expansion: expansion, shops_only: shops_only},
        market
      )

  # The chosen set's banner above its card list: its figures, the line on
  # delivery and its best deal, from the same set page the HTML list reads.
  defp set_banner(nil, _expansion, _region), do: nil

  defp set_banner(name, expansion, region) when is_binary(name) do
    with true <- Region.singles?(region),
         %{set: %{singles: %{} = singles, top_cards: top_cards}} <-
           SetPage.read(expansion, name, DateTime.utc_now(), region.market) do
      {name, singles, List.first(top_cards)}
    else
      _no_banner -> nil
    end
  end

  defp cards_on_list("", nil, nil, shops_only, region) do
    %{available: available} = Cards.Guide.discovery(region.market, shops_only)
    available
  end

  defp cards_on_list(query, expansion, band, shops_only, region),
    do:
      Cards.Guide.browse(
        %{
          query: query,
          expansion: expansion,
          band: band,
          shops_only: shops_only
        },
        0,
        region.market
      )

  # The HTML list reads a search only from a binary `q`, trims it and keeps
  # this many characters of it; `q[a]=1` and `q[]=x` read as no search.
  @max_query_length 100
  defp query_param(%{"q" => query}) when is_binary(query),
    do: query |> String.trim() |> String.slice(0, @max_query_length)

  defp query_param(_params), do: ""

  defp expansion_param(%{"rozszerzenie" => id}) when is_binary(id) do
    case Paths.expansion_id_param(id) do
      {:ok, expansion} -> expansion
      :error -> nil
    end
  end

  defp expansion_param(_params), do: nil

  # The card list's price band, as its HTML page reads `cena`; `:missing` for
  # the cards without a Cardmarket price.
  defp band_param(%{"cena" => value}, market) when is_binary(value),
    do: Cards.Bands.parse(value, market)

  defp band_param(_params, _market), do: nil

  def booster_prices(conn, _params) do
    page = BoosterGuide.guide()
    seo = SEO.BoosterPrices.metadata(page)

    send_markdown(conn, seo, PageMarkdown.booster_prices(seo, page))
  end

  # The shops page: the market's shops and their stock, as the HTML page reads
  # them; a region without a shop has none.
  def shops(conn, _params) do
    market = conn.assigns.region.market

    if ShopDirectory.available?(market) do
      page = ShopDirectory.directory(market) |> Map.put(:sets, SetStock.stock(market).sets)
      seo = SEO.Shops.metadata(page)

      send_markdown(conn, seo, PageMarkdown.shops(seo, page))
    else
      send_resp(conn, 404, "")
    end
  end

  # The article as its HTML opens: the records, then the unfiltered ranking's
  # first page.
  def expensive_cards(conn, _params) do
    filters = %{set: nil, stock: :all}
    overview = Cards.Expensive.overview()
    records = CardRecords.all()
    %{cards: ranking} = Cards.Expensive.ranking(filters, 0, 30)
    seo = SEO.ExpensiveCards.metadata(overview, records, filters)

    send_markdown(conn, seo, PageMarkdown.expensive_cards(seo, overview, records, ranking))
  end

  def card_value(conn, _params) do
    guide = Cards.Value.guide()
    seo = SEO.CardValue.metadata(guide)

    send_markdown(conn, seo, PageMarkdown.card_value(seo, guide))
  end

  def deck_price(conn, _params) do
    seo = SEO.DeckPrice.metadata()
    examples = Cards.DeckExamples.priced(conn.assigns.region.market)

    send_markdown(conn, seo, PageMarkdown.deck_price(seo, examples))
  end

  def graded_cards(conn, _params) do
    result = Cards.Graded.graded(conn.assigns.region.market)

    # The same 404 as the page: a region whose shops have no slab has no list.
    if result.graded == 0 do
      not_found(conn)
    else
      seo = SEO.GradedCards.metadata(result)

      send_markdown(conn, seo, PageMarkdown.graded_cards(seo, result))
    end
  end

  # A region's article, in the region's language, which the region prefix put
  # in the process; the article's own blocks are the page's (TcgCheapWeb.Article).
  def article(conn, %{"slug" => slug}) do
    case Article.fetch(conn.assigns.region, slug) do
      nil -> not_found(conn)
      module -> article_page(conn, module)
    end
  end

  defp article_page(conn, module) do
    region = conn.assigns.region

    case Article.read_or_error(module, region) do
      {:ok, read} -> send_article(conn, module, region, read)
      {:error, error, stacktrace} -> article_unavailable(conn, module, region, error, stacktrace)
    end
  end

  defp send_article(conn, module, region, read) do
    seo =
      Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
        Article.seo(module, region, read.data)
      end)

    send_markdown(conn, seo, ArticleMarkdown.body(read, seo))
  end

  # A failed read is reported and answered with the same 503 the article's HTML
  # page gives, instead of a bare 500.
  defp article_unavailable(conn, module, region, error, stacktrace) do
    TcgCheapWeb.ArticleFailure.report(:read, module, region, error, stacktrace)
    unavailable(conn)
  end

  def product(conn, %{"slug" => slug}) do
    case ProductPage.read(slug, DateTime.utc_now(), conn.assigns.region.market) do
      {:ok, page} ->
        seo = SEO.Product.metadata(page)
        send_markdown(conn, seo, PageMarkdown.product(seo, page))

      :error ->
        case ProductPage.moved_slug(slug) do
          nil ->
            not_found(conn)

          current ->
            moved(
              conn,
              Paths.page_path(conn.assigns.region, {:product, current}),
              conn.query_string
            )
        end
    end
  end

  # As the HTML set page: every edition of the expansion's products, under
  # the expansion's current name.
  def expansion(conn, %{"slug" => slug}) do
    with {:ok, id} <- Paths.expansion_id(slug),
         name when is_binary(name) <- Map.get(Expansions.names([id]), id) do
      if slug == Catalogue.slug(name, id) do
        now = DateTime.utc_now()
        market = conn.assigns.region.market
        query = query_param(conn.params)

        set_page = SetPage.read(id, name, now, market)
        seo = SEO.Expansion.metadata(%{}, %{id: id, name: name}, set_page)
        set_page = %{set_page | set: search_set(set_page.set, id, query)}

        filters = Map.put(list_filters(conn.params, id), :expansion_name, name)
        {summaries, _more?, count} = ProductList.browse(filters, 0, now, market)

        send_markdown(
          conn,
          seo,
          PageMarkdown.expansion(
            seo,
            DateTime.to_date(now),
            set_page,
            summaries,
            query,
            count,
            other_editions(filters, market)
          )
        )
      else
        moved(conn, SEO.Expansion.path(id, name))
      end
    else
      _not_found -> not_found(conn)
    end
  end

  def single(conn, %{"slug" => set, "card_slug" => slug}) do
    case Cards.Guide.find(set, slug) do
      {:ok, card, name, path} ->
        path = Paths.localize(path)

        if path == Paths.page_path(conn.assigns.region, {:card, set, slug}) do
          market = conn.assigns.region.market
          page = Cards.Guide.page(card, name, path, market)
          seo = SEO.Single.metadata(page)

          history =
            Cards.History.of(
              card,
              Cards.Guide.primary(page).variant,
              page.rate,
              market
            )

          send_markdown(conn, seo, PageMarkdown.single(seo, page, history))
        else
          moved(conn, path)
        end

      :error ->
        not_found(conn)
    end
  end

  defp search_set(nil, _id, _query), do: nil
  defp search_set(set, _id, ""), do: set
  defp search_set(set, id, query), do: SetPage.search(set, id, query)

  # The Markdown list is the plain list's alternate, so a `sort` in its URL is
  # ignored: the sorted HTML variants are noindex and kept out of robots.txt,
  # and a text alternate of their order would be one more address for the same
  # thing.
  defp list_filters(params, expansion) do
    %{
      query: query_param(params),
      kind: Filters.kind_param(params["rodzaj"]),
      edition: Filters.edition_param(params["wersja"], expansion),
      expansion: expansion
    }
  end

  defp send_markdown(conn, seo, body) do
    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header("x-robots-tag", "noindex, follow")
    |> put_resp_header("link", ~s(<#{seo.canonical}>; rel="canonical"))
    |> send_resp(200, body)
  end

  # A renamed expansion or card moves to its current name's markdown version;
  # the path already carries the parameters it keeps, so only the product's
  # own rename passes the query the visitor followed.
  defp moved(conn, path, query \\ "") do
    location = if query == "", do: path, else: path <> "?" <> query

    conn
    |> put_status(:moved_permanently)
    |> redirect(to: PageMarkdown.url_for(location))
  end

  defp not_found(conn) do
    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header("x-robots-tag", "noindex")
    |> send_resp(404, PageMarkdown.not_found())
  end

  # An article the site has but cannot read today: its HTML page's 503, with
  # the status's own phrase (which that page also prints).
  defp unavailable(conn) do
    conn
    |> put_resp_content_type("text/markdown")
    |> put_resp_header("x-robots-tag", "noindex")
    |> send_resp(503, "# #{Status.reason_phrase(503)}\n")
  end
end
