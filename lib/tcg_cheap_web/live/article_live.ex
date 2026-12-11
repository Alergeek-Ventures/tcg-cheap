defmodule TcgCheapWeb.ArticleLive do
  @moduledoc """
  A region's article (`TcgCheapWeb.Article`): the article is chosen by the
  page's slug in the region's own path, so every article of every region is
  one route and adding an article adds no route.

  The article, its data and its search metadata are read under the region's
  language, so its prices, numbers and dates are the region's; the chrome keeps
  the visitor's chosen language (`TcgCheapWeb.Locale`). The page's `lang` is
  the region's language, and when the chosen language has an article on the
  same topic it is offered above the article.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ArticleComponents
  import TcgCheapWeb.SiteComponents

  alias TcgCheapWeb.{Article, Format, Locale, SEO, SiteSearch, VisitorLocation}

  defmodule NotFound do
    @moduledoc false
    defexception message: "article not found", plug_status: 404
  end

  @impl true
  def mount(%{"slug" => slug}, _session, socket),
    do: {:ok, read(socket, slug)}

  @impl true
  def handle_params(%{"slug" => slug}, _uri, socket) do
    if socket.assigns[:slug] == slug,
      do: {:noreply, socket},
      else: {:noreply, read(socket, slug)}
  end

  @impl true
  def handle_event("location-" <> _ = event, params, socket),
    do: {:noreply, VisitorLocation.handle_event(event, params, socket)}

  defp read(socket, slug) do
    region = socket.assigns.region
    module = Article.fetch(region, slug) || raise NotFound
    article = Article.read(module, region)

    seo =
      Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
        Article.seo(module, region, article.data)
      end)

    socket
    |> assign(
      slug: slug,
      topic: module.topic(),
      article: article,
      seo: seo,
      page_title: seo.page_title,
      notice: Article.notice(region, module.topic(), socket.assigns.locale)
    )
    |> Locale.put_article_language()
    |> VisitorLocation.assign_location()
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
            location={@location}
            ready={@location_ready?}
            form={@town_form}
            matches={@town_matches}
            error={@location_error}
          />
        </.site_header>
        <main id={"article-#{@topic}"} class="guide-main expensive-cards">
          <SiteSearch.search_bar form={@site_search} />
          <.language_notice :if={@notice} notice={@notice} />
          <.article_language region={@region}>
            <article class="expensive-article" lang={@region.language}>
              <header class="expensive-intro expensive-column">
                <p class="expensive-kicker">{kicker(@article)}</p>
                <h1 id={"article-#{@topic}-title"}>{@article.title}</h1>
              </header>
              <.article_body read={@article} />
            </article>
          </.article_language>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end

  # The chrome's line over the title: a guide, and when its facts were checked.
  defp kicker(article) do
    case article.updated_on do
      nil -> gettext("Poradnik")
      date -> gettext("Poradnik · zaktualizowano %{date}", date: Format.date(date))
    end
  end
end
