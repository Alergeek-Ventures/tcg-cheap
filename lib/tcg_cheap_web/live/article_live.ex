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

  alias Plug.Conn.Status
  alias TcgCheapWeb.{Article, Format, Locale, SEO, SiteSearch, VisitorLocation}

  defmodule NotFound do
    @moduledoc false
    defexception message: "article not found", plug_status: 404
  end

  # An article whose own read fails: the request is answered with a 503, the
  # status the failure is, instead of the repeated drops of a crashing mount.
  defmodule NotAvailable do
    @moduledoc false
    defexception message: "article unavailable", plug_status: 503
  end

  @impl true
  def mount(%{"slug" => slug}, _session, socket) do
    case page(socket, slug) do
      {:ok, socket} ->
        {:ok, socket}

      # A request for a slug no article has: the dead render answers it with a
      # 404 like the other missing pages, and nothing is left running to retry.
      # A live navigation stays on the page and says it found nothing.
      :not_found ->
        if connected?(socket),
          do: {:ok, error_page(socket, slug, 404)},
          else: raise(NotFound)

      :unavailable ->
        if connected?(socket),
          do: {:ok, error_page(socket, slug, 503)},
          else: raise(NotAvailable)
    end
  end

  @impl true
  def handle_params(%{"slug" => slug}, _uri, socket) do
    if socket.assigns[:slug] == slug do
      {:noreply, socket}
    else
      case page(socket, slug) do
        {:ok, socket} -> {:noreply, socket}
        :not_found -> {:noreply, error_page(socket, slug, 404)}
        :unavailable -> {:noreply, error_page(socket, slug, 503)}
      end
    end
  end

  @impl true
  def handle_event("location-" <> _ = event, params, socket),
    do: {:noreply, VisitorLocation.handle_event(event, params, socket)}

  defp page(socket, slug) do
    case Article.fetch(socket.assigns.region, slug) do
      nil -> :not_found
      module -> read(socket, module, slug)
    end
  end

  defp read(socket, module, slug) do
    region = socket.assigns.region

    # Only the article's own read is rescued: its data, blocks, title and
    # answer. A bug in the page around it (search metadata, the notice, the
    # assigns) is a plain 500, not a quiet "unavailable" that hides it.
    case read_article(module, region) do
      {:ok, article} ->
        seo =
          Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
            Article.seo(module, region, article.data)
          end)

        {:ok,
         socket
         |> assign(
           slug: slug,
           topic: module.topic(),
           article: article,
           seo: seo,
           page_title: seo.page_title,
           error_status: nil,
           notice: Article.notice(region, module.topic(), socket.assigns.locale)
         )
         |> Locale.put_article_language()
         |> VisitorLocation.assign_location()}

      {:error, error, stacktrace} ->
        TcgCheapWeb.ArticleFailure.report(:read, module, region, error, stacktrace)
        :unavailable
    end
  end

  defp read_article(module, region) do
    {:ok, Article.read(module, region)}
  rescue
    error -> {:error, error, __STACKTRACE__}
  end

  # A slug no article has, or an article whose read failed, reached by a live
  # navigation: the page keeps its chrome and names the status. The status
  # itself is on the dead render's exception; a live navigation cannot set one.
  defp error_page(socket, slug, status) do
    socket
    |> assign(
      slug: slug,
      topic: nil,
      article: nil,
      seo: nil,
      page_title: Status.reason_phrase(status),
      error_status: status,
      notice: nil
    )
    |> Locale.put_article_language()
    |> VisitorLocation.assign_location()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <SEO.sync :if={@seo} seo={@seo} />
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
        <main id={@topic && "article-#{@topic}"} class="guide-main expensive-cards">
          <SiteSearch.search_bar form={@site_search} />
          <%= if @article do %>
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
          <% else %>
            <%!-- The status line is Plug's English phrase, not the page's copy. --%>
            <article id="article-error" class="expensive-article" lang="en">
              <header class="expensive-intro expensive-column">
                <h1 id="article-error-title">{Status.reason_phrase(@error_status)}</h1>
              </header>
            </article>
          <% end %>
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
