defmodule TcgCheapWeb.ArticleMarkdown do
  @moduledoc """
  An article as Markdown for AI agents (`TcgCheapWeb.MarkdownController`), from
  the same blocks as its HTML page (`TcgCheapWeb.Article`): the same title,
  answer, headings, lists, tables and sources. The page's title and answer stay
  the page's; a `:sources` block is a list of the pages a claim came from.

  Every block's text goes through `TcgCheapWeb.ArticleText.segments/1`, as the
  HTML does: a link becomes a link and its label a label, and neither renderer
  reads markup the other one does not. The guide's own links are written out as
  full URLs: the Markdown pages point to the HTML pages, which stay canonical.
  Text that is not markup is escaped, so a paragraph cannot turn into a heading
  and a table cell cannot break the table. Call it under the region's language,
  which dates and names the page as its HTML does.
  """

  alias TcgCheapWeb.{Article, ArticleText, PageMarkdown, Paths, SEO}

  @doc "The article's Markdown, dated to the day its page shows."
  @spec body(Article.read(), SEO.t()) :: String.t()
  def body(read, seo) do
    intro = read.intro |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)

    sections =
      for {title, blocks} <- read.sections do
        PageMarkdown.section(
          title(title),
          blocks |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)
        )
      end

    PageMarkdown.page(seo, read.updated_on || Date.utc_today(), [preface(intro) | sections])
  end

  defp preface([]), do: nil
  defp preface(lines), do: Enum.join(lines, "\n\n")

  defp block({:lead, text}), do: inline(text)
  defp block({:h2, _title}), do: nil
  defp block({:p, text}), do: inline(text)

  defp block({:list, items}), do: PageMarkdown.list(Enum.map(items, &inline/1))

  defp block({:table, header, rows}),
    do: PageMarkdown.table(Enum.map(header, &inline/1), Enum.map(rows, &row/1))

  defp block({:note, text}), do: "> " <> inline(text)

  defp block({:sources, sources}),
    do: PageMarkdown.list(sources |> Enum.map(&source/1) |> Enum.reject(&is_nil/1))

  defp row(cells), do: Enum.map(cells, &inline/1)

  # A heading is one line: a newline in its text would end it.
  defp title(text), do: inline(text) |> String.replace(~r/\s*\n\s*/, " ")

  # A source is a link on its label; a label alone when the URL is not one.
  defp source({label, url}) do
    cond do
      ArticleText.safe_url?(url) -> PageMarkdown.link(escape(label), url)
      label == "" -> nil
      true -> escape(label)
    end
  end

  defp inline(text), do: text |> ArticleText.segments() |> Enum.map_join(&segment/1)

  defp segment({:text, text}), do: escape(text)
  defp segment({:bold, text}), do: "**" <> escape(text) <> "**"
  defp segment({:link, label, url}), do: PageMarkdown.link(escape(label), target(url))

  # The guide's own links are absolute in Markdown: "/cz/produkty/x" becomes
  # the page's full URL, which Markdown can carry. A source is already one.
  defp target("/" <> _ = path), do: Paths.url(path)
  defp target(url), do: url

  # Markdown's own characters in a writer's text stay text: no heading, list or
  # table starts where the writer meant a sentence, and no line of a cell ends
  # the row. A newline becomes a space, as in HTML.
  defp escape(text) do
    text
    |> String.replace(~r/\r?\n\s*/, " ")
    |> String.replace(~r/([\\`*_{}\[\]|<>])/, "\\\\\\1")
    |> String.replace(~r/\A(\s*)([#>+\-])/, "\\1\\\\\\2")
    |> String.replace(~r/\A(\s*\d+)([.)])/, "\\1\\\\\\2")
  end
end
