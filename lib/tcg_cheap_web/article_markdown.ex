defmodule TcgCheapWeb.ArticleMarkdown do
  @moduledoc """
  An article as Markdown for AI agents (`TcgCheapWeb.MarkdownController`), from
  the same blocks as its HTML page (`TcgCheapWeb.Article`): the same title,
  answer, headings, lists, tables and sources. The page's title and answer stay
  the page's; a `:sources` block is a list of the pages a claim came from.

  Links the writer built as the guide's own paths are written out as full URLs:
  the Markdown pages point to the HTML pages, which stay canonical. Call it
  under the region's language, which dates and names the page as its HTML does.
  """

  use TcgCheapWeb, :verified_routes

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Article, ArticleText, PageMarkdown, Paths, SEO}

  @doc "The article's Markdown, dated to the day its facts were checked."
  @spec body(Article.read(), SEO.t()) :: String.t()
  def body(read, seo) do
    intro = read.intro |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)

    sections =
      for {title, blocks} <- read.sections do
        PageMarkdown.section(
          absolute(title),
          blocks |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)
        )
      end

    PageMarkdown.page(seo, read.updated_on || Date.utc_today(), [preface(intro) | sections])
  end

  defp preface([]), do: nil
  defp preface(lines), do: Enum.join(lines, "\n\n")

  defp block({:lead, text}), do: absolute(text)
  defp block({:h2, _title}), do: nil
  defp block({:p, text}), do: absolute(text)
  defp block({:list, items}), do: PageMarkdown.list(Enum.map(items, &absolute/1))

  defp block({:table, header, rows}),
    do: PageMarkdown.table(Enum.map(header, &absolute/1), absolute_rows(rows))

  defp block({:note, text}), do: "> " <> absolute(text)

  defp block({:sources, sources}),
    do: PageMarkdown.list(sources |> Enum.map(&source/1) |> Enum.reject(&is_nil/1))

  defp absolute_rows(rows), do: Enum.map(rows, fn row -> Enum.map(row, &absolute/1) end)

  # A source is a link on its label; a label alone when the URL is not one.
  defp source({label, url}) do
    cond do
      ArticleText.safe_url?(url) -> PageMarkdown.link(label, url)
      label == "" -> nil
      true -> label
    end
  end

  # The guide's own links are absolute in Markdown: "/cz/produkty/x" becomes
  # the page's full URL, which Markdown can carry.
  defp absolute(text) do
    Regex.replace(~r/\]\((\/[^)\s]+)\)/, text, fn _, path ->
      "](" <> Paths.url(path) <> ")"
    end)
  end
end
