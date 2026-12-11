defmodule TcgCheapWeb.ArticleComponents do
  @moduledoc """
  The articles' blocks as HTML, in the guide's article layout
  (`TcgCheapWeb.BoosterPriceLive`'s classes): a lead, then a section per `:h2`
  with its paragraphs, lists, tables and notes. Inline markup is rendered by
  `TcgCheapWeb.ArticleText`; everything else is escaped.
  """

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.ArticleText

  # The language wrapper below walks the render tree LiveView keeps for change
  # tracking: `%Phoenix.LiveView.Rendered{dynamic: (changed? -> [dynamic])}`
  # and a comprehension's keyed entry `{key, vars, (vars_changed, track?) ->
  # [dynamic]}`. Both are documented and typed in LiveView's engine, but not an
  # API promise: `mix.exs` allows `phoenix_live_view ~> 1.2`, so a later minor
  # version may change either shape. On a LiveView upgrade, open an article page
  # with another language chosen and use it once; an unexpected shape raises
  # with this module named instead of rendering the visitor's language.
  #
  # A LiveComponent is not supported inside an article slot: LiveView renders
  # components outside its parent's dynamic closure, so the wrapper cannot set
  # the article's language while a component runs. There is none today; the
  # guard below makes adding one fail loudly rather than silently render in the
  # visitor's language.

  attr :read, :map,
    required: true,
    doc: "the article read for the page (`TcgCheapWeb.Article.read/2`)"

  def article_body(assigns) do
    ~H"""
    <div :if={@read.intro != []} class="expensive-section expensive-column expensive-prose">
      <.article_block :for={block <- @read.intro} block={block} />
    </div>
    <section
      :for={{title, blocks} <- @read.sections}
      class="expensive-section expensive-column expensive-prose"
    >
      <h2>{inline(title)}</h2>
      <.article_block :for={block <- blocks} block={block} />
    </section>
    """
  end

  attr :block, :any, required: true

  def article_block(%{block: {:lead, text}} = assigns) do
    assigns = assign(assigns, text: text)

    ~H"""
    <p class="expensive-lead">{inline(@text)}</p>
    """
  end

  def article_block(%{block: {:p, text}} = assigns) do
    assigns = assign(assigns, text: text)
    ~H|<p>{inline(@text)}</p>|
  end

  def article_block(%{block: {:list, items}} = assigns) do
    assigns = assign(assigns, items: items)

    ~H"""
    <ul>
      <li :for={item <- @items}>{inline(item)}</li>
    </ul>
    """
  end

  def article_block(%{block: {:table, header, rows}} = assigns) do
    assigns = assign(assigns, header: header, rows: rows)

    ~H"""
    <div class="article-table">
      <table class="pull-rates">
        <thead>
          <tr>
            <th :for={cell <- @header} scope="col">{inline(cell)}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @rows}>
            <td :for={cell <- row}>{inline(cell)}</td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  def article_block(%{block: {:note, text}} = assigns) do
    assigns = assign(assigns, text: text)
    ~H|<p class="table-note">{inline(@text)}</p>|
  end

  def article_block(%{block: {:sources, sources}} = assigns) do
    assigns = assign(assigns, sources: sources)

    ~H"""
    <ul class="article-sources">
      <li :for={{label, url} <- @sources}>
        <a :if={ArticleText.safe_url?(url)} href={url}>{label}</a>
        <span :if={!ArticleText.safe_url?(url)}>{label}</span>
      </li>
    </ul>
    """
  end

  @doc false
  # A block's text with its inline markup as HTML, escaped.
  def inline(text) do
    text
    |> ArticleText.segments()
    |> Enum.map_join(&segment/1)
    |> raw()
  end

  defp segment({:text, text}), do: escape(text)
  defp segment({:bold, text}), do: "<strong>" <> escape(text) <> "</strong>"

  defp segment({:link, label, url}),
    do: ~s(<a href=") <> escape(url) <> ~s(">) <> escape(label) <> "</a>"

  defp escape(value), do: value |> html_escape() |> Phoenix.HTML.safe_to_string()

  @doc """
  Runs a page's article-side work under the region's language: the data,
  prose, labels and search metadata that the article shows are computed in
  `fun`, so their `gettext` calls are the article's language whatever the
  visitor chose. The chrome around the article stays in the visitor's
  language.

  An article's template renders inside `article_language/1` and is therefore
  covered; anything the LiveView computes earlier (`mount`, `handle_params`,
  the assigns a page derives before rendering) must run in this.
  """
  @spec article_locale(map(), (-> result)) :: result when result: term()
  def article_locale(%{language: language}, fun) do
    Gettext.with_locale(TcgCheapWeb.Gettext, language, fun)
  end

  attr :region, :map, required: true
  slot :inner_block, required: true

  @doc """
  An article's part of a page, rendered under the region's language whatever
  the visitor chose: its prose, kicker, prices and dates are the article's,
  while the chrome around it keeps the visitor's language.

  The slot renders inside `Gettext.with_locale/3`, so every `gettext` call in
  it is the article's language; HEEx renders slots lazily, so the wrapper is
  what makes the language rule true for the three pages whose prose is a
  template of `gettext` calls, not only for an article module.

  It walks LiveView's private render tree (the comment on
  `article_locale_rendered/2` names what it relies on), which a LiveView minor
  upgrade may change: after one, open an article page with another language
  chosen and use it once. An unknown shape raises with this module named, and
  a LiveComponent in the slot is refused, instead of rendering the visitor's
  language.
  """
  def article_language(assigns) do
    ~H"""
    {article_locale_rendered(@region.language, render_slot(@inner_block))}
    """
  end

  # The slot stays a structured render. Flattening it to a string (to_iodata)
  # would put the language right and drop the stream metadata and change
  # tracking of everything inside it, so every later diff would resend the
  # whole article and `reset: true` could no longer clear a stream. Wrapping
  # each rendered part's dynamic function in `with_locale/3` instead keeps the
  # tree the engine diffs, with the article's language set while its
  # expressions run, on the first render and on every later one.
  defp article_locale_rendered(language, %Phoenix.LiveView.Rendered{} = rendered) do
    %{rendered | dynamic: fn changed? -> localized(language, rendered.dynamic, [changed?]) end}
  end

  defp article_locale_rendered(language, %Phoenix.LiveView.Comprehension{} = comprehension) do
    entries = Enum.map(comprehension.entries, fn entry -> localized_entry(language, entry) end)

    %{comprehension | entries: entries}
  end

  # Every other part of a dynamic list is iodata (or nil) that HEEx already
  # evaluated inside a wrapped closure: a binary, a nested list or an integer.
  defp article_locale_rendered(_language, value)
       when is_binary(value) or is_list(value) or is_nil(value) or is_integer(value),
       do: value

  defp article_locale_rendered(_language, %Phoenix.LiveView.Component{}) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.article_language/1 cannot render a LiveComponent " <>
            "inside an article slot: a component renders outside the slot's dynamic closure, " <>
            "so the article's language cannot be set while it runs. Use a function component instead."
  end

  defp article_locale_rendered(_language, value) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.article_locale_rendered/2 met an unexpected render " <>
            "shape, #{inspect(value)}. LiveView's render tree changed; check this wrapper " <>
            "against the installed phoenix_live_view version."
  end

  # A comprehension entry's render function has its own arity; wrap it so the
  # language is set while it runs, not only while the outer slot rendered.
  defp localized_entry(language, {key, vars, render}) when is_function(render, 2) do
    {key, vars,
     fn vars_changed, track_changes? ->
       localized(language, render, [vars_changed, track_changes?])
     end}
  end

  defp localized_entry(_language, entry) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.localized_entry/2 met an unexpected comprehension " <>
            "entry, #{inspect(entry)}. LiveView's render tree changed; check this wrapper " <>
            "against the installed phoenix_live_view version."
  end

  defp localized(language, render, args) do
    Gettext.with_locale(TcgCheapWeb.Gettext, language, fn ->
      apply(render, args)
      |> Enum.map(&article_locale_rendered(language, &1))
    end)
  end

  attr :notice, :map, required: true

  @doc """
  The notice of a page on a topic another region has in the chosen language
  (`TcgCheapWeb.Article.notice/3`): one sentence in the chosen language. It
  names the language the page is written in, then names the chosen language
  before the same page's title there, which is the link and carries its
  `lang` and `hreflang`.
  """
  def language_notice(assigns) do
    ~H"""
    <aside id="article-language" class="region-hint article-language">
      <p>
        {gettext("Ten artykuł jest %{article_language}. %{link_language}:",
          article_language: @notice.article_language,
          link_language: @notice.link_language
        )}
        <a
          id="article-language-link"
          href={@notice.path}
          hreflang={@notice.hreflang}
          lang={@notice.language}
        >{@notice.label}</a>
      </p>
    </aside>
    """
  end
end
