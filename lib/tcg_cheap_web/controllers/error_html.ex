defmodule TcgCheapWeb.ErrorHTML do
  @moduledoc """
  The endpoint's error responses for HTML requests. A 404 is a page of the
  site itself: its region's masthead and search, and the way to the products
  and cards lists, rendered with the noindex the error status carries.
  Other statuses stay the plain status message.
  """
  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.SiteComponents, only: [site_header: 1]

  alias TcgCheapWeb.{Locale, Paths, Region, SiteSearch}

  @search %{"q" => "", "w" => ""}

  def render("404.html", assigns) do
    region = region(assigns)
    locale = locale(assigns, region)
    Locale.put(region, locale)

    assigns =
      assign(assigns,
        region: region,
        locale: locale,
        html_lang: locale,
        page_title: gettext("Nie znaleziono"),
        current_path: current_path(assigns),
        site_search: to_form(@search)
      )

    content = ~H"""
    <div class="guide-world" lang={@locale}>
      <.site_header region={@region} locale={@locale} current_path={@current_path} />
      <main id="not-found-main" class="guide-main not-found-main">
        <SiteSearch.search_bar form={@site_search} />
        <h1 id="not-found-title" class="not-found-title">{gettext("Nie znaleziono")}</h1>
        <p id="not-found-lead" class="not-found-lead">
          {gettext("Tej strony nie ma w TCG Cheap. Sprawdź adres albo poszukaj produktu lub karty.")}
        </p>
        <ul id="not-found-links" class="not-found-links">
          <li><.link href={Paths.products()}>{gettext("Ceny produktów")}</.link></li>
          <li><.link href={Paths.cards()}>{gettext("Ceny kart")}</.link></li>
        </ul>
      </main>
    </div>
    """

    Layouts.root(Map.put(assigns, :inner_content, content))
  end

  def render(template, _assigns) do
    Phoenix.Controller.status_message_from_template(template)
  end

  # The region the address belongs to: the one its first segment names, else
  # Poland's, as the router treats a path without a region (TcgCheapWeb.Region).
  defp region(%{region: %Region{} = region}), do: region

  defp region(assigns) do
    with path when is_binary(path) <- request_path(assigns),
         [first | _rest] <- String.split(path, "/", trim: true),
         {:ok, region} <- Region.fetch(first) do
      region
    else
      _no_region -> Region.fetch!("pl")
    end
  end

  # The language the request rendered in: the visitor's choice, or the
  # region's own when no language was read from the request. An address the
  # router does not match skips its locale pipeline, so the choice is read
  # from the request the way that pipeline reads it.
  defp locale(%{locale: locale}, region) when is_binary(locale),
    do: Region.language(locale) || region.language

  defp locale(%{conn: %Plug.Conn{} = conn}, region), do: Locale.language(conn, region)

  defp locale(_assigns, region), do: region.language

  defp current_path(assigns) do
    case request_path(assigns) do
      nil -> "/"
      path -> path <> query(assigns)
    end
  end

  defp request_path(%{conn: %Plug.Conn{request_path: path}}), do: path
  defp request_path(_assigns), do: nil

  defp query(%{conn: %Plug.Conn{query_string: query}}) when query not in [nil, ""],
    do: "?" <> query

  defp query(_assigns), do: ""
end
