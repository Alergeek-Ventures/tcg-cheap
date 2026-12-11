defmodule TcgCheapWeb.ArticleRoute do
  @moduledoc """
  The 404 for a one-segment path that names no article, before `ArticleLive`
  mounts.

  A region's articles are one route (`live "/:slug"`) and take every path the
  region's other pages do not, so a crawler's probe such as `/cz/wp-login.php`
  reaches it. Without this check the LiveView mounts, runs its session hooks
  and raises in mount: the request still answers 404, but Phoenix re-raises the
  mount's exception after rendering it, and the web server logs a crashed
  request for every probe. Raising the router's own "no route" error instead
  keeps the answer the path had before articles existed: a 404 rendered at
  debug level and not re-raised.
  """

  alias TcgCheapWeb.Article

  def init(opts), do: opts

  def call(conn, _opts) do
    # The scope routes exactly `/:slug`; this plug runs it before the LiveView.
    if Article.fetch(conn.assigns.region, List.last(conn.path_info)),
      do: conn,
      else: raise(Phoenix.Router.NoRouteError, conn: conn, router: TcgCheapWeb.Router)
  end
end
