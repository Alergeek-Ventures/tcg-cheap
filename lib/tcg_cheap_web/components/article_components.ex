defmodule TcgCheapWeb.ArticleComponents do
  @moduledoc """
  The articles' blocks as HTML, in the guide's article layout
  (`TcgCheapWeb.BoosterPriceLive`'s classes): a lead, then a section per `:h2`
  with its paragraphs, lists, tables and notes. Inline markup is rendered by
  `TcgCheapWeb.ArticleText`; everything else is escaped.
  """

  use TcgCheapWeb, :html

  alias TcgCheapWeb.ArticleText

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

  attr :notice, :map, required: true

  @doc """
  The notice of a page on a topic another region has in the chosen language
  (`TcgCheapWeb.Article.notice/3`): the text in the chosen language, the link
  named in the target language.
  """
  def language_notice(assigns) do
    ~H"""
    <aside id="article-language" class="region-hint">
      <p>{@notice.text}</p>
      <a
        id="article-language-link"
        class="region-hint-switch"
        href={@notice.path}
        hreflang={@notice.hreflang}
      ><span lang={@notice.language}>{@notice.label}</span></a>
    </aside>
    """
  end
end
