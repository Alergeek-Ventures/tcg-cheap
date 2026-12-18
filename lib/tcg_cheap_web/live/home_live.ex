defmodule TcgCheapWeb.HomeLive do
  @moduledoc """
  The region's home page, in the order a visitor needs it:

    1. one search across products and cards (`?q=`), its first results right
       here and the whole list one link away; narrowing it to products or
       cards (`?w=produkty`, `?w=karty`) leads to that list, the query with it;
    2. today's deals in the region's market in one row (`TcgCheap.Sealed.Deals`):
       its shops' and, in Poland, the retail chains' alike, a chain's price
       rated against the shops';
    3. our articles;
    4. the rest: the two lists' doors and the newest sets.

  The lists themselves live at `/produkty` and `/karty`.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ListingComponents
  import TcgCheapWeb.SiteComponents

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{BoosterGuide, Deals, Expansions, ProductList, RetailDeal}

  alias TcgCheapWeb.Article.Layouts, as: ArticleLayouts
  alias TcgCheapWeb.ArticleComponents

  alias TcgCheapWeb.{
    Analytics,
    Article,
    CardRecords,
    Format,
    OfferComponents,
    Paths,
    Region,
    RegionText,
    SEO,
    SiteSearch,
    VisitorLocation
  }

  # Each kind's first results: enough to recognise the right one.
  @results 4
  @sets 6
  @news_days 120
  # A search narrowed to one kind is its list's own search.
  @lists ~w(produkty karty)

  @impl true
  def mount(_params, _session, socket) do
    # The deals and the products door's numbers are the region's market's.
    # The cards door counts the region's singles, where shops sell them.
    region = socket.assigns.region
    today = Date.utc_today()

    {:ok,
     socket
     |> VisitorLocation.assign_location()
     |> assign(
       deals: Deals.current(region.market),
       sealed: Deals.market(region.market),
       singles: if(Region.singles?(region), do: Cards.SinglesBanner.market(region.market)),
       articles: articles(region),
       sets: news_sets(today)
     )
     |> stream_configure(:found_products, dom_id: &"home-product-#{&1.product.slug}")
     |> stream_configure(:found_cards, dom_id: &"home-card-#{&1.card.id}")}
  end

  @impl true
  # Also a search sent without LiveView, or an old link: the history entry is
  # replaced, so going back does not lead here again.
  def handle_params(%{"w" => list} = params, _uri, socket) when list in @lists,
    do: {:noreply, push_navigate(socket, to: SiteSearch.path(params), replace: true)}

  def handle_params(params, _uri, socket) do
    query = SiteSearch.query(params)
    seo = SEO.Home.metadata(params)

    previous = socket.assigns[:query]

    {:noreply,
     socket
     |> assign(seo: seo, page_title: seo.page_title, query: query)
     |> assign(:form, to_form(%{"q" => query, "w" => ""}))
     |> search(query)
     |> track_search(previous)}
  end

  # Only searches made on the page: the first render arrives with its
  # pageview, whose URL already holds the query.
  defp track_search(socket, nil), do: socket
  defp track_search(%{assigns: %{query: query}} = socket, query), do: socket

  defp track_search(%{assigns: %{query: ""}} = socket, _previous),
    do: Analytics.track(socket, "search_cleared", %{mode: :all})

  defp track_search(%{assigns: assigns} = socket, _previous),
    do:
      Analytics.track(socket, "search_performed", %{
        mode: :all,
        query: assigns.query,
        product_count: assigns.product_count,
        card_count: assigns.card_count
      })

  @impl true
  def handle_event("search", %{"w" => list} = params, socket) when list in @lists,
    do: {:noreply, push_navigate(socket, to: SiteSearch.path(params))}

  def handle_event("search", params, socket),
    do: {:noreply, push_patch(socket, to: SiteSearch.path(params), replace: true)}

  def handle_event("location-" <> _ = event, params, socket),
    do: {:noreply, VisitorLocation.handle_event(event, params, socket)}

  defp search(socket, "") do
    socket
    |> assign(product_count: 0, card_count: 0)
    |> stream(:found_products, [], reset: true)
    |> stream(:found_cards, [], reset: true)
  end

  defp search(socket, query) do
    {products, product_count} = find_products(query, socket.assigns.region)
    {cards, card_count} = find_cards(query, socket.assigns.region)

    socket
    |> assign(
      product_count: product_count,
      card_count: card_count
    )
    |> stream(:found_products, products, reset: true)
    |> stream(:found_cards, cards, reset: true)
  end

  # The products list's own search: English editions, as the list opens.
  defp find_products(query, region) do
    filters = %{query: query, kind: nil, edition: :en, expansion: nil}
    {summaries, _more?, count} = ProductList.browse(filters, 0, DateTime.utc_now(), region.market)
    {Enum.take(summaries, @results), count}
  end

  # The card list's own search: cards in stock first, as the list shows them.
  defp find_cards(query, region) do
    market = region.market

    {available, _more?, count} =
      Cards.Guide.browse(%{query: query, expansion: nil, stock: :in}, 0, market)

    {unavailable, _more?, out_count} =
      Cards.Guide.browse(%{query: query, expansion: nil, stock: :out}, 0, market)

    {Enum.take(available ++ unavailable, @results), count + out_count}
  end

  # Sets still to come or out for a few months: news, not the whole catalogue.
  defp news_sets(today) do
    since = Date.add(today, -@news_days)

    @sets
    |> Expansions.latest()
    |> Enum.filter(&(&1.released_on && Date.compare(&1.released_on, since) != :lt))
  end

  # The region's articles, each with a cover of its own drawn from what it
  # tells today: a leaflet of the cheapest boosters, the record card in a
  # showcase, the spread of what cards cost. Poland's three keep their covers;
  # a region's own article is named and teased in its language, and draws a
  # cover only when it implements the optional `cover/1`, which is what keeps
  # its topic from deciding the drawing. An article without it, or whose data
  # cannot be read, stays plain: the home page lists every listed article even
  # when one of them is broken. A region that keeps its articles out of its
  # menus (`TcgCheapWeb.Article.listed_topics/1`) shows only its own pages.
  defp articles(region) do
    for topic <- Article.listed_topics(region),
        path = Paths.page_path(region, {:article, topic}) do
      own? = not Map.has_key?(region.pages, topic)
      Map.merge(%{id: topic, path: path, lang: own? && region.language}, article(region, topic))
    end
  end

  defp article(region, topic) do
    if Map.has_key?(region.pages, topic) do
      built_in_article(topic)
    else
      Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
        module = Article.for_topic(region, topic)

        %{
          title: Article.link_title(module, region),
          text: Article.link_description(module, region),
          cover: article_cover(region, module)
        }
      end)
    end
  end

  # What a region's own article cover is drawn from: its optional `cover/1`,
  # given the data it read (the article's cached read, the same the page uses),
  # or nothing to draw.
  defp article_cover(region, module) do
    if Code.ensure_loaded?(module) and Article.draws_cover?(module) do
      case read_data(module, region) do
        {:ok, data} -> drawn_cover(module, region, data)
        :error -> %{}
      end
    else
      %{}
    end
  end

  # A cover callback that raises is a bug in one drawing, not a reason to lose
  # the whole home page: it goes plain and is reported once per cache period.
  # A map with an unknown or partial shape is refused the same way, because a
  # drawing reads keys this render cannot check for: a `%{spread: …}` without
  # `bars`, or a `cheapest` without a price, would otherwise raise in render.
  defp drawn_cover(module, region, data) do
    case Article.cover(module, data) do
      nil ->
        %{}

      cover ->
        if valid_cover?(cover) do
          cover
        else
          invalid_cover(module, region, cover)
        end
    end
  rescue
    error ->
      TcgCheapWeb.ArticleFailure.report(:cover, module, region, error, __STACKTRACE__)
      %{}
  end

  defp invalid_cover(module, region, cover) do
    error = %ArgumentError{
      message:
        "the article's cover returned #{inspect(cover)}; expected %{cheapest: priced offer | nil}, " <>
          "%{picture: url}, %{schematic: %{kind: atom, description: text}}, " <>
          "%{figures: [%{value: text, label: text}]}, %{spread: spread, bars: bars} with " <>
          "optional axis_from/axis_to edges and axis_to_open?, or no cover at all"
    }

    TcgCheapWeb.ArticleFailure.report(:cover, module, region, error, [])
    %{}
  end

  # The keys each drawing reads in render (:583-630): the leaflet a priced
  # offer or nil, the showcase a record with its dollar amount, an image and
  # today's card sources, the spread its max and HomeLive's own bars.
  defp valid_cover?(%{cheapest: cheapest} = cover) when map_size(cover) <= 2 do
    (is_nil(cheapest) or leaflet_price(cheapest) != nil) and
      (map_size(cover) == 1 or is_binary(Map.get(cover, :edition)))
  end

  defp valid_cover?(%{record: record, record_image: image, today: today} = cover)
       when map_size(cover) == 3 do
    is_map(record) and is_number(Map.get(record, :usd)) and
      (is_nil(image) or is_binary(image)) and is_list(today) and
      Enum.all?(today, &is_binary/1)
  end

  defp valid_cover?(%{picture: picture} = cover) when map_size(cover) == 1,
    do: is_binary(picture)

  defp valid_cover?(%{schematic: schematic} = cover) when map_size(cover) == 1 do
    match?(
      %{kind: kind, description: description} when is_atom(kind) and is_binary(description),
      schematic
    )
  end

  defp valid_cover?(%{figures: figures} = cover) when map_size(cover) == 1 do
    is_list(figures) and figures != [] and
      Enum.all?(
        figures,
        &match?(%{value: value, label: label} when is_binary(value) and is_binary(label), &1)
      )
  end

  defp valid_cover?(%{spread: spread, bars: bars} = cover) do
    cover_keys?(cover) and match?(%{max: %Decimal{}}, spread) and bars?(bars) and
      edges?(cover) and open_edge?(cover)
  end

  defp valid_cover?(_cover), do: false

  defp cover_keys?(cover) do
    keys = [:spread, :bars, :axis_from, :axis_to, :axis_to_open?]
    Map.keys(cover) == Map.keys(Map.take(cover, keys))
  end

  defp bars?(bars) do
    is_list(bars) and
      Enum.all?(
        bars,
        &(is_map(&1) and is_number(Map.get(&1, :height)) and
            is_boolean(Map.get(&1, :dearest?)))
      )
  end

  defp edges?(cover) do
    Enum.all?(Map.take(cover, [:axis_from, :axis_to]), fn {_key, edge} ->
      is_number(edge) or match?(%Decimal{}, edge)
    end)
  end

  defp open_edge?(cover), do: is_nil(cover[:axis_to_open?]) or is_boolean(cover[:axis_to_open?])

  # A `data/2` that raises costs the article its cover, not the home page: the
  # reader gets the article's title and answer, read without data, and the
  # failure is reported once per cache period instead of a 500 for the region.
  defp read_data(module, region) do
    {:ok, Article.read(module, region).data}
  rescue
    error ->
      TcgCheapWeb.ArticleFailure.report(:read, module, region, error, __STACKTRACE__)
      :error
  end

  defp built_in_article(:booster_prices) do
    guide = BoosterGuide.guide()

    %{
      title: gettext("Ile kosztuje booster Pokémon?"),
      text: gettext("Najtańszy booster każdego setu w sklepach i w sieciówkach."),
      cover: %{cheapest: guide.cheapest}
    }
  end

  defp built_in_article(:expensive_cards) do
    record = hd(CardRecords.all())

    %{
      title: gettext("Najdroższe karty Pokémon"),
      text: gettext("Rekordy aukcji i najdroższe karty, które kupisz dziś."),
      cover: %{
        record: record,
        record_image: record.image && ~p"/images/records/#{record.image}",
        # Today's two most expensive, behind the record.
        today:
          Cards.Expensive.overview().highlights
          |> Enum.map(& &1.image_large)
          |> Enum.reject(&is_nil/1)
          |> Enum.take(2)
      }
    }
  end

  defp built_in_article(:card_value) do
    %{spread: spread} = Cards.Value.guide()

    %{
      title: gettext("Ile jest warta twoja karta?"),
      text: gettext("Jak w kilka minut sprawdzić cenę karty, którą masz."),
      cover: %{spread: spread, bars: spread && ArticleLayouts.spread_bars(spread)}
    }
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <SEO.sync seo={@seo} />
      <div class="guide-world" lang={@locale}>
        <.site_header
          region={@region}
          locale={@locale}
          current_path={@current_path}
          region_hint={@region_hint}
        >
          <VisitorLocation.location_control
            :if={VisitorLocation.pickup?()}
            location={@location}
            ready={@location_ready?}
            form={@town_form}
            matches={@town_matches}
            error={@location_error}
          />
        </.site_header>
        <main id="home-main" class="guide-main home-main">
          <section id="home-intro" class="home-intro" aria-labelledby="guide-title">
            <h1 id="guide-title">{gettext("Czy to dobra cena?")}</h1>
            <p id="guide-promise">{RegionText.products_promise()}</p>
          </section>
          <%!-- The page's own child, so on a phone it stays stuck down the whole page.
               Without LiveView the form still searches: a GET to this page. --%>
          <SiteSearch.search_bar form={@form} id="home-search" event="search" />

          <div :if={@query != ""} id="home-results" class="home-results" aria-live="polite">
            <section
              id="home-results-products"
              class="home-results-kind"
              aria-labelledby="home-results-products-title"
            >
              <div class="home-results-head">
                <h2 id="home-results-products-title">{gettext("Produkty")}</h2>
                <.link :if={@product_count > 0} navigate={Paths.products(q: @query)}>
                  {gettext("Wszystkie: %{count}", count: Format.number(@product_count))}&nbsp;→
                </.link>
              </div>
              <ul
                id="home-found-products"
                class="guide-products"
                phx-update="stream"
                data-track-positions
              >
                <li id="home-found-products-empty" class="guide-empty hidden only:block">
                  {gettext("Nic nie znaleźliśmy.")}
                </li>
                <li
                  :for={{dom_id, summary} <- @streams.found_products}
                  id={dom_id}
                  class="guide-product"
                >
                  <.product_row summary={summary} />
                </li>
              </ul>
            </section>
            <section
              id="home-results-cards"
              class="home-results-kind"
              aria-labelledby="home-results-cards-title"
            >
              <div class="home-results-head">
                <h2 id="home-results-cards-title">{gettext("Karty")}</h2>
                <.link :if={@card_count > 0} navigate={Paths.cards(q: @query)}>
                  {gettext("Wszystkie: %{count}", count: Format.number(@card_count))}&nbsp;→
                </.link>
              </div>
              <ul
                id="home-found-cards"
                class="guide-products"
                phx-update="stream"
                data-track-positions
              >
                <li id="home-found-cards-empty" class="guide-empty hidden only:block">
                  {gettext("Nie znaleźliśmy takiej karty. Wpisz angielską nazwę, np. Pikachu.")}
                </li>
                <.card_row
                  :for={{dom_id, row} <- @streams.found_cards}
                  id={dom_id}
                  row={row}
                  placement="home"
                />
              </ul>
            </section>
          </div>

          <section
            :if={@deals != []}
            id="home-deals"
            class="home-section"
            aria-labelledby="home-deals-title"
          >
            <div class="home-section-head">
              <h2 id="home-deals-title">{gettext("Okazje dziś")}</h2>
              <.link :if={Paths.page(:booster_prices)} navigate={Paths.page(:booster_prices)}>
                {gettext("Wszystkie ceny boosterów")}&nbsp;→
              </.link>
            </div>
            <ul class="home-deals" data-track-positions>
              <.deal_card :for={deal <- @deals} deal={deal} />
            </ul>
          </section>

          <section
            :if={@articles != []}
            id="home-articles"
            class="home-section"
            aria-labelledby="home-articles-title"
          >
            <div class="home-section-head">
              <h2 id="home-articles-title">{gettext("Poradniki")}</h2>
            </div>
            <ul class="home-articles">
              <li
                :for={article <- @articles}
                id={"home-article-#{article.id}"}
                class={["home-article", "home-article-#{article.id}"]}
              >
                <.article_cover article={article} />
                <h3>
                  <.link
                    navigate={article.path}
                    lang={article.lang}
                    data-track="home_article_clicked"
                    data-track-article={article.id}
                  >{article.title}</.link>
                </h3>
                <p lang={article.lang}>{article.text}</p>
              </li>
            </ul>
          </section>

          <div id="home-doors" class="home-doors">
            <.door
              id="home-products"
              title={gettext("Produkty")}
              href={Paths.products()}
              text={gettext("Boostery, ETB, boxy, puszki i kolekcje: najtańszy sklep i ocena ceny.")}
            >
              <:fact :if={@sealed.in_stock > 0}>
                {gettext("%{count} w dobrej cenie dziś", count: Format.number(@sealed.good))}
              </:fact>
              <:fact :if={@sealed.in_stock > 0}>
                {ngettext(
                  "%{number} produkt na stanie",
                  "%{number} produkty na stanie",
                  @sealed.in_stock,
                  number: Format.number(@sealed.in_stock)
                )}
              </:fact>
            </.door>
            <.door
              id="home-cards"
              title={gettext("Karty")}
              href={Paths.cards()}
              text={
                # Shops' prices only where the region has singles shops.
                if(@singles,
                  do: gettext("Angielskie karty: ceny w sklepach i na Cardmarket."),
                  else: gettext("Angielskie karty: ceny na Cardmarket.")
                )
              }
            >
              <:fact :if={@singles}>
                {ngettext(
                  "%{number} karta na stanie",
                  "%{number} karty na stanie",
                  @singles.in_stock,
                  number: Format.number(@singles.in_stock)
                )}
              </:fact>
            </.door>
          </div>

          <section
            :if={@sets != []}
            id="home-sets"
            class="home-section"
            aria-labelledby="home-sets-title"
          >
            <div class="home-section-head">
              <h2 id="home-sets-title">{gettext("Nowe sety")}</h2>
            </div>
            <ul class="home-sets">
              <li :for={set <- @sets} id={"home-set-#{set.id}"}>
                <.link navigate={SEO.Expansion.path(set.id, set.name)} class="home-set">
                  <span :if={set.logo_url} class="home-set-logo">
                    <img src={set.logo_url} alt="" loading="lazy" />
                  </span>
                  <span class="home-set-name">{set.name}</span>
                  <span class="home-set-when">{release_line(set.released_on)}</span>
                </.link>
              </li>
            </ul>
          </section>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end

  attr :deal, :map, required: true

  # One deal of the row: where it is sold, the box, its price against the
  # shops' typical price; a chain's deal also its days and source.
  defp deal_card(assigns) do
    assigns = assign(assigns, retail: retail(assigns.deal.source))

    ~H"""
    <li id={"home-deal-#{@deal.id}"} class={["home-deal", @retail && "home-deal-retail"]}>
      <p class="home-deal-from">
        <%= if @retail do %>
          <img
            src={~p"/images/chains/#{Atom.to_string(@retail.chain) <> ".webp"}"}
            alt={RetailDeal.chain_name(@retail.chain)}
            width="96"
            height="32"
            loading="lazy"
            class={[
              "home-deal-chain",
              RetailDeal.square_logo?(@retail.chain) && "home-deal-chain-square"
            ]}
          />
        <% else %>
          {shop_name(@deal.source)}
        <% end %>
      </p>
      <div :if={@deal.photo} class="home-deal-photo">
        <img src={@deal.photo} alt="" loading="lazy" />
      </div>
      <h3 class="home-deal-name">
        <.link
          navigate={Paths.product(@deal.product.slug)}
          data-track="home_deal_clicked"
          data-track-product-slug={@deal.product.slug}
          data-track-source={if(@retail, do: @retail.chain, else: "shop")}
        >{@deal.product.name}</.link>
      </h3>
      <%!-- As in the lists: the kind, and the language edition unless English. --%>
      <p class="home-deal-meta">{product_meta(@deal.product)}</p>
      <p class="home-deal-price">
        <strong>{Format.price(@deal.price)}</strong>
        <span :if={@deal.percent} class="home-deal-percent">{"−#{@deal.percent}%"}</span>
      </p>
      <p :if={!@deal.delivered?} class="home-deal-typical">
        {gettext("zwykle %{price} w sklepach", price: Format.price(@deal.typical))}
      </p>
      <p :if={@retail} class="home-deal-when">
        {TcgCheapWeb.RetailComponents.deal_days(@retail)} ·
        <a
          href={@retail.source_url}
          target="_blank"
          rel="noopener nofollow"
          data-track="retail_deal_source_clicked"
          data-track-chain={@retail.chain}
          aria-label={
            gettext("%{chain}: źródło ceny (otwiera się w nowej karcie)",
              chain: RetailDeal.chain_name(@retail.chain)
            )
          }
        >{gettext("źródło")}&nbsp;↗</a>
      </p>
    </li>
    """
  end

  attr :article, :map, required: true

  # Each cover is drawn from what its map carries, not from the article's
  # topic: two regions' articles on one topic can draw different pictures, and
  # a region's own article that draws none stays plain.
  #
  # The leaflet's price: an article's own offer row carries it under `price`,
  # a booster summary under `verdict.cheapest`, as the Polish cover does.
  defp leaflet_price(%{verdict: %{cheapest: %{price: %Decimal{} = price}}}), do: price
  defp leaflet_price(%{price: %Decimal{} = price}), do: price
  defp leaflet_price(_offer), do: nil

  defp article_cover(%{article: %{cover: %{cheapest: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-leaflet" aria-hidden="true">
      <p :if={@cover.cheapest} class="home-cover-price">
        <span>{gettext("od")}</span>
        <strong>{Format.price(leaflet_price(@cover.cheapest))}</strong>
        <span :if={@cover[:edition]} class="home-cover-edition">{@cover.edition}</span>
      </p>
      <%!-- Drawn foil packs: shop photos of packs vary too much to stand side by side. --%>
      <div class="home-cover-packs">
        <.foil_pack :for={hue <- [25, 200, 300]} hue={hue} />
      </div>
    </div>
    """
  end

  defp article_cover(%{article: %{cover: %{record: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-showcase" aria-hidden="true">
      <p class="home-cover-record">{CardRecords.usd(@cover.record.usd)}</p>
      <div class="home-cover-cards">
        <img :for={src <- @cover.today} src={src} alt="" loading="lazy" class="home-cover-behind" />
        <img
          :if={@cover.record_image}
          src={@cover.record_image}
          alt=""
          loading="lazy"
          class="home-cover-front"
        />
      </div>
    </div>
    """
  end

  # A converted article's cover: the first picture its own layout shows, on the
  # bench, so a card article and a shop article carry their subject even where
  # the region wrote no cover.
  defp article_cover(%{article: %{cover: %{picture: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-picture" aria-hidden="true">
      <img src={@cover.picture} alt="" loading="lazy" class="home-cover-picture-img" />
    </div>
    """
  end

  defp article_cover(%{article: %{cover: %{spread: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-spread" aria-hidden="true">
      <p :if={@cover.spread} class="home-cover-half">
        <strong>{gettext("nawet %{price}", price: Format.whole_price(@cover.spread.max))}</strong>
        <span>{gettext("tyle kosztuje najdroższa karta w sklepach")}</span>
      </p>
      <ol :if={@cover.bars} class="home-cover-bars">
        <li
          :for={bar <- @cover.bars}
          class={bar.dearest? && "home-cover-bar-lit"}
          style={"--height: #{bar.height}%"}
        >
        </li>
      </ol>
      <p :if={@cover.spread} class="home-cover-axis">
        <span>{Format.band_price(Map.get(@cover, :axis_from, 0))}</span><span>{axis_to_text(@cover)}</span>
      </p>
      <%!-- Your card: somewhere on this spread. --%>
      <span class="home-cover-mystery">?</span>
    </div>
    """
  end

  # An article whose own first visual is a schematic: the home page draws the
  # same drawing, without the callouts its legend carries on the page.
  defp article_cover(%{article: %{cover: %{schematic: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-schematic" aria-hidden="true">
      <ArticleComponents.drawing
        kind={@cover.schematic.kind}
        description={@cover.schematic.description}
      />
    </div>
    """
  end

  # A page of rules, fees and deadlines with no picture and no schematic: the
  # cover prints the two figures it opens with, as the leaflet prints a price.
  defp article_cover(%{article: %{cover: %{figures: _} = cover}} = assigns) do
    assigns = assign(assigns, cover: cover)

    ~H"""
    <div class="home-article-cover home-cover-figures" aria-hidden="true">
      <p :for={figure <- @cover.figures} class="home-cover-figure">
        <strong>{figure.value}</strong>
        <span>{figure.label}</span>
      </p>
    </div>
    """
  end

  # An article with no drawing of its own: a card-shaped mark, not a picture
  # of numbers it does not read.
  defp article_cover(assigns) do
    ~H"""
    <div class="home-article-cover home-cover-plain" aria-hidden="true">
      <span class="home-cover-mystery">TCG</span>
    </div>
    """
  end

  # The axis' upper edge: a closed last band ends where it ends, an open one is
  # printed with a plus as the Polish cover always was.
  defp axis_to_text(cover) do
    price = Format.band_price(Map.get(cover, :axis_to, 1000))
    if Map.get(cover, :axis_to_open?, true), do: price <> "+", else: price
  end

  attr :hue, :integer, required: true

  # A booster pack's shape: crimped top and bottom, holographic foil running
  # from its hue to the next ones, a shine and a sparkle.
  defp foil_pack(assigns) do
    ~H"""
    <svg class="home-cover-pack" viewBox="0 0 100 160">
      <defs>
        <linearGradient id={"home-foil-#{@hue}"} x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stop-color={"oklch(0.72 0.17 #{@hue})"} />
          <stop offset="0.5" stop-color={"oklch(0.82 0.14 #{@hue + 50})"} />
          <stop offset="1" stop-color={"oklch(0.6 0.19 #{@hue + 100})"} />
        </linearGradient>
      </defs>
      <path
        class="home-cover-pack-foil"
        fill={"url(#home-foil-#{@hue})"}
        d="M4 10 L10 4 L16 10 L22 4 L28 10 L34 4 L40 10 L46 4 L52 10 L58 4 L64 10 L70 4 L76 10 L82 4 L88 10 L94 4 L96 10 L96 150 L90 156 L84 150 L78 156 L72 150 L66 156 L60 150 L54 156 L48 150 L42 156 L36 150 L30 156 L24 150 L18 156 L12 150 L6 156 L4 150 Z"
      />
      <path class="home-cover-pack-shine" d="M22 10 L44 10 L12 150 L4 150 L4 80 Z" />
      <path
        class="home-cover-pack-sparkle"
        d="M50 44 C52 58 56 62 70 64 C56 66 52 70 50 84 C48 70 44 66 30 64 C44 62 48 58 50 44 Z"
      />
      <rect class="home-cover-pack-band" x="4" y="112" width="92" height="14" />
    </svg>
    """
  end

  defp retail({:retail, deal}), do: deal
  defp retail({:shop, _shop}), do: nil

  # A shop abroad's price includes its delivery, and the name says so.
  defp shop_name({:shop, shop}), do: OfferComponents.priced_shop_name(%{shop: shop})

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :href, :string, required: true
  attr :text, :string, required: true
  slot :fact

  # A list's door: the whole card leads to the list.
  defp door(assigns) do
    ~H"""
    <section id={@id} class="home-door" aria-labelledby={"#{@id}-title"}>
      <h2 id={"#{@id}-title"}>
        <.link navigate={@href} class="home-door-link">{@title}&nbsp;→</.link>
      </h2>
      <p class="home-door-text">{@text}</p>
      <ul :if={@fact != []} class="home-door-facts">
        <li :for={fact <- @fact}>{render_slot(fact)}</li>
      </ul>
    </section>
    """
  end

  # A set's release day: still to come, or when it came out.
  defp release_line(released_on) do
    case Date.diff(released_on, Date.utc_today()) do
      days when days >= 0 -> gettext("premiera %{when}", when: Format.days_until(days))
      _past -> gettext("wydany %{date}", date: Format.date(released_on))
    end
  end
end
