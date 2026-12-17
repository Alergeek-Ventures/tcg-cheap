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

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Article, ArticleText, PageMarkdown, Paths, SEO}

  @doc "The article's Markdown, dated to the day its page shows."
  @spec body(Article.read(), SEO.t()) :: String.t()
  def body(read, seo) do
    intro = read.intro |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)

    sections =
      for %{title: heading, blocks: blocks} <- read.sections do
        PageMarkdown.section(
          title(heading),
          blocks |> Enum.map(&block/1) |> Enum.reject(&is_nil/1)
        )
      end

    PageMarkdown.page(seo, read.updated_on || Date.utc_today(), [preface(intro) | sections])
  end

  defp preface([]), do: nil
  defp preface(lines), do: Enum.join(lines, "\n\n")

  # The page draws nothing for an empty list (its component's `:if`), so the
  # twin prints nothing either: no header-only table and no empty list.
  defp block({kind, []})
       when kind in [:chips, :products, :cards, :bars, :shops, :marks, :scale_rows, :steps],
       do: nil

  defp block({:shops, [], _opts}), do: nil
  defp block({:compare_list, %{rows: []}}), do: nil
  defp block({:photos, %{items: []}}), do: nil

  defp block({:lead, text}), do: inline(text)
  defp block({:h2, _title}), do: nil

  # The contents list is the Markdown page's own table of contents; a twin does
  # not repeat it as a block.
  defp block({:toc, _label}), do: nil
  defp block({:p, text}), do: inline(text)

  defp block({:list, items}), do: PageMarkdown.list(Enum.map(items, &inline/1))

  defp block({:table, header, rows}),
    do: PageMarkdown.table(Enum.map(header, &inline/1), Enum.map(rows, &row/1))

  defp block({:table, header, rows, :figures}), do: block({:table, header, rows})

  defp block({:table, header, rows, :prose}), do: block({:table, header, rows})

  defp block({:note, text}), do: "> " <> inline(text)

  defp block({:caption, text}), do: "**" <> inline(text) <> "**"

  defp block({:sources, sources}),
    do: PageMarkdown.list(sources |> Enum.map(&source/1) |> Enum.reject(&is_nil/1))

  # The disclosure is a page's presentation: the Markdown twin keeps the whole
  # list, as it would without one.
  defp block({:sources, sources, _opts}),
    do: PageMarkdown.list(sources |> Enum.map(&source/1) |> Enum.reject(&is_nil/1))

  # The answer chips: one item a figure, its caption and its detail, so the
  # same numbers and links as the page's row.
  defp block({:chips, rows}), do: PageMarkdown.list(Enum.map(rows, &chip/1))

  # The lead, its opening figure and its figures: the same sentence as the
  # page's lead, the opening figure's own blocks, then the same chips as a list.
  defp block({:intro, intro}) do
    opening = intro |> Map.get(:opening, []) |> Enum.map(&block/1)

    ([inline(intro.lead)] ++
       opening ++
       [PageMarkdown.list(Enum.map(intro.chips, &chip/1))])
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # A disclosure is the page's presentation: its summary stays as a bold line
  # and its material follows in full, as it would without one.
  defp block({:details, summary, blocks}) do
    (["**" <> inline(summary) <> "**"] ++ Enum.map(blocks, &block/1))
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # Products, cards, bars and shops are tables: the Markdown page carries the
  # same names, prices and links as the tiles and rows, without their pictures.
  defp block({:products, rows}) do
    PageMarkdown.table(
      [gettext("Produkt"), gettext("Cena"), gettext("Sklep")],
      Enum.map(rows, fn row ->
        [linked(row.name, row[:path]), inline(row.price), literal(row[:note] || "")]
      end)
    )
  end

  # The three safe gifts: one tile a budget, with what it buys, why it cannot
  # disappoint and the total with its shop. A budget with nothing in stock is
  # its one sentence.
  defp block({:gifts, gifts}) do
    Enum.map_join(gifts, "

", fn
      %{label: label, empty: text} ->
        "**" <> inline(label) <> "**

" <> inline(text)

      gift ->
        [
          "**" <> inline(gift.label) <> "**",
          inline(gift.what),
          inline(gift.safety),
          inline(gift.total)
        ]
        |> Enum.join("

")
    end)
  end

  defp block({:cards, rows}) do
    PageMarkdown.table(
      [gettext("Karta"), gettext("Cena")],
      Enum.map(rows, fn row ->
        meta =
          [row[:meta], row[:note], row[:market] && "Cardmarket " <> row[:market]]
          |> Enum.reject(&is_nil/1)
          |> Enum.map(&literal/1)

        [join([linked(row.name, row[:path]) | meta], " — "), inline(row.price)]
      end)
    )
  end

  defp block({:bars, rows}) do
    PageMarkdown.table(
      [gettext("Položka"), gettext("Hodnota")],
      Enum.map(rows, fn row ->
        label = join([linked(row.label, row[:path]), literal(row[:note] || "")], " — ")
        [label, inline(row[:value] || "")]
      end)
    )
  end

  # The delivery column only where a row carries a delivery figure: a row about
  # a buy-back desk states its terms in the note and prints no delivery.
  defp block({:shops, rows}), do: shops_table(rows)
  defp block({:shops, rows, _opts}), do: shops_table(rows)

  defp block({:kind, kind}) do
    # A kind without a price names its product on its own line; one with a
    # price names it in the price line.
    product =
      case {kind[:price], kind[:product]} do
        {nil, name} when is_binary(name) and name != "" -> [linked(name, kind[:path])]
        _priced_or_unnamed -> []
      end

    price =
      if kind[:price] do
        line =
          [
            inline(kind.price),
            linked(kind[:product] || "", kind[:path]),
            kind[:note] && inline(kind[:note])
          ]
          |> Enum.reject(&(&1 in [nil, ""]))
          |> Enum.join(" — ")

        [line]
      else
        []
      end

    ([inline("**" <> kind.name <> "**") | product ++ Enum.map(kind.text, &inline/1)] ++ price)
    |> Enum.join("\n\n")
  end

  # A drawing's statements without its shapes: the title, the text
  # alternative and the numbered legend, as the page shows them.
  defp block({:diagram, drawing}) do
    legend =
      if drawing[:numbered] == false do
        PageMarkdown.list(Enum.map(drawing.callouts, &inline/1))
      else
        drawing.callouts
        |> Enum.with_index(1)
        |> Enum.map_join("\n", fn {callout, number} -> "#{number}. " <> inline(callout) end)
      end

    ["**" <> inline(drawing.title) <> "**", inline(drawing.description), legend]
    |> Enum.join("\n\n")
  end

  # Each path and its dated steps: the same deadlines, written as lists.
  defp block({:timeline, timeline}) do
    paths =
      Enum.map_join(timeline.paths, "\n\n", fn path ->
        steps =
          PageMarkdown.list(
            Enum.map(path.steps, fn step -> inline(step.when) <> " — " <> inline(step.text) end)
          )

        "**" <> inline(path.label) <> "**\n\n" <> steps
      end)

    "**" <> inline(timeline.title) <> "**\n\n" <> paths
  end

  # Each deadline and its one line: the same dates the page's tiles carry.
  defp block({:deadlines, deadlines}) do
    paths =
      Enum.map_join(deadlines.paths, "\n", fn path ->
        step = hd(path.steps)
        "- **" <> inline(path.label) <> "** — " <> inline(step.when) <> ": " <> inline(step.text)
      end)

    "**" <> inline(deadlines.title) <> "**\n\n" <> paths
  end

  # The comparison as its table: the first column the aspect, then one column
  # per option.
  defp block({:compare, compare}) do
    PageMarkdown.table(
      ["" | Enum.map(compare.columns, &inline/1)],
      Enum.map(compare.rows, fn row -> Enum.map(row, &inline/1) end)
    )
  end

  # The compact comparison list as its table: the place with its key fact and
  # muted line in the first cell, then one column per short cell.
  defp block({:compare_list, list}) do
    head = fn row ->
      join(
        [
          linked(row.name, row[:url]),
          inline(row[:key] || ""),
          inline(row[:line] || ""),
          inline(row[:fact] || "")
        ],
        " — "
      )
    end

    PageMarkdown.table(
      [gettext("Miejsce") | Enum.map(list[:columns] || [], &inline/1)],
      Enum.map(list.rows, fn row -> [head.(row) | Enum.map(row[:cells] || [], &inline/1)] end)
    )
  end

  # A scale as plain bullets: each grade with its definition, which is the whole
  # content of the rows.
  defp block({:scale_rows, rows}) do
    PageMarkdown.list(
      Enum.map(rows, fn row -> "**" <> inline(row.label) <> "** — " <> inline(row.text) end)
    )
  end

  # The checklist as plain bullets: the marks are decoration, the words are the
  # content.
  defp block({:marks, marks}) do
    PageMarkdown.list(
      Enum.map(marks, fn mark -> "**" <> inline(mark.title) <> "** — " <> inline(mark.text) end)
    )
  end

  # The basket's sum as the same numbers: one line per row, then the total.
  defp block({:basket, basket}) do
    rows =
      Enum.map(basket.rows, fn row ->
        "**" <>
          inline(row.label) <>
          "** — " <>
          inline(row.value) <> if row[:note], do: " (" <> inline(row.note) <> ")", else: ""
      end)

    total = "**" <> inline(basket.total.label) <> "** — " <> inline(basket.total.value)

    [PageMarkdown.list(rows), total, basket[:caption] && inline(basket.caption)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("

")
  end

  # The photographs as the same files the page shows: one image per item, then
  # the caption's lines and the credit the licence asks for.
  defp block({:photos, photos}) do
    images =
      Enum.map(photos.items, fn item ->
        "!" <> PageMarkdown.link(escape_label(item.alt), target(item.src))
      end)

    (images ++ Enum.map(photos.caption, &inline/1) ++ [photos[:credit] && inline(photos[:credit])])
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # The opening mosaic of real cards: its pictures carry no words of their
  # own, so the twin keeps the one line under them, which names what they are
  # and how many the read held.
  defp block({:card_mosaic, mosaic}) do
    case mosaic.cards do
      [] -> nil
      _cards -> inline(mosaic.caption)
    end
  end

  # The real slabs as one line each — the card, its grade, the shop and, for an
  # offer in stock today, the price — then the line about a gallery with nothing
  # for sale: the same words the captions under the pictures carry.
  defp block({:slab_gallery, gallery}) do
    case gallery.items do
      [] ->
        nil

      items ->
        [
          PageMarkdown.list(Enum.map(items, &inline(&1.caption))),
          gallery[:note] && inline(gallery.note)
        ]
        |> Enum.reject(&(&1 in [nil, ""]))
        |> Enum.join("

")
    end
  end

  # The money's path as the same panels: label, state and its line, then the
  # note under them.
  defp block({:flow, flow}) do
    steps =
      Enum.map_join(flow.steps, "\n", fn step ->
        "- **" <> inline(step.label) <> "** — " <> inline(step.text)
      end)

    ["**" <> inline(flow.title) <> "**", steps, flow[:note] && inline(flow.note)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # The cases side by side, one table column each: the aspects name the rows.
  defp block({:cases, %{cases: []}}), do: nil

  # Cases that name the same aspects in the same order become one table. Cases
  # that do not (one side has fewer things to say) keep their own heading and
  # their own lines, so nothing is dropped to fit a grid.
  defp block({:cases, cases}) do
    labels = cases.cases |> hd() |> Map.fetch!(:lines) |> Enum.map(& &1.label)

    body =
      if Enum.all?(cases.cases, &(Enum.map(&1.lines, fn line -> line.label end) == labels)) do
        PageMarkdown.table(
          ["" | Enum.map(cases.cases, &inline(&1.title))],
          Enum.map(Enum.with_index(labels), fn {label, index} ->
            [inline(label) | Enum.map(cases.cases, &case_text(Enum.at(&1.lines, index)))]
          end)
        )
      else
        Enum.map_join(cases.cases, "\n\n", &case_lines/1)
      end

    [body, cases[:explanation] && inline(cases.explanation)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # The bar's rows as a list: the same labels, counts and links, then the line
  # above the bar and the note under its legend.
  defp block({:spread, spread}) do
    rows =
      PageMarkdown.list(
        Enum.map(spread.rows, fn row -> inline(row.label) <> " — " <> inline(row.value) end)
      )

    [spread[:total] && inline(spread.total), rows, spread[:note] && inline(spread.note)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # The sum as one line, then the reason under it.
  defp block({:tally, tally}) do
    [
      inline(tally.count) <> " × " <> inline(tally.rate) <> " = " <> inline(tally.total),
      tally[:caption] && inline(tally.caption)
    ]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
  end

  # The steps in order, each with its one line.
  defp block({:steps, steps}) do
    steps
    |> Enum.with_index(1)
    |> Enum.map_join("\n", fn {step, number} ->
      "#{number}. **" <> inline(step.title) <> "** — " <> inline(step.text)
    end)
  end

  # One case with aspects of its own: its title, then its lines.
  defp case_lines(c) do
    lines = PageMarkdown.list(Enum.map(c.lines, &case_line/1))
    "**" <> inline(c.title) <> "**\n\n" <> lines
  end

  defp case_line(line), do: inline(line.label) <> " — " <> case_text(line)

  # A line whose text is recorded data rather than the guide's prose (a
  # leaflet title) prints as it is: stars in it stay characters, not markup.
  defp case_text(%{literal?: true, text: text}), do: literal(text)
  defp case_text(%{text: text}), do: inline(text)

  defp shops_table(rows) do
    shop = fn row -> join([linked(row.name, row[:url]), inline(row[:note] || "")], " — ") end

    if Enum.any?(rows, & &1[:delivery]) do
      PageMarkdown.table(
        [gettext("Sklep"), gettext("Dostawa")],
        Enum.map(rows, &[shop.(&1), inline(&1[:delivery] || "")])
      )
    else
      PageMarkdown.table([gettext("Sklep")], Enum.map(rows, &[shop.(&1)]))
    end
  end

  defp chip(row) do
    caption =
      [row[:caption], row[:detail]]
      |> Enum.reject(&(&1 in [nil, ""]))
      |> Enum.map_join(" · ", &inline/1)

    String.trim(chip_label(row.label) <> " — " <> inline(row.value) <> " " <> caption)
  end

  # A chip's label is bold text, except where the label is itself a link: bold
  # wrapped around a link would print its brackets as text, so a linked label
  # keeps its link and stands on its own.
  defp chip_label(label) do
    label
    |> ArticleText.segments()
    |> Enum.map_join(fn
      {:link, text, url} -> PageMarkdown.link(escape_label(text), target(url))
      {:text, text} -> "**" <> escape(text) <> "**"
      {:bold, text} -> "**" <> escape(text) <> "**"
    end)
  end

  # A name linked to its page, or the name alone when there is no page.
  defp linked(label, nil), do: escape(label)

  defp linked(label, url) do
    if ArticleText.safe_url?(url),
      do: PageMarkdown.link(escape_label(label), target(url)),
      else: escape(label)
  end

  defp join(parts, separator), do: parts |> Enum.reject(&(&1 == "")) |> Enum.join(separator)

  defp row(cells), do: Enum.map(cells, &inline/1)

  # A heading is one line: a newline in its text would end it.
  defp title(text), do: inline(text) |> String.replace(~r/\s*\n\s*/, " ")

  # A source is a link on its label; a label alone when the URL is not one.
  defp source({label, url}) do
    cond do
      ArticleText.safe_url?(url) -> PageMarkdown.link(escape_label(label), url)
      label == "" -> nil
      true -> escape(label)
    end
  end

  defp inline(text), do: text |> ArticleText.segments() |> Enum.map_join(&segment/1)

  # A row's own data - a set's name and number, a shop's note, a price's basis -
  # is not the writer's markup: the HTML prints it as it is, so its stars and
  # brackets stay text here too. Only the page's words go through `inline/1`.
  @doc false
  def literal(text), do: escape(text)

  @doc false
  def link_label(text), do: escape_label(text)

  defp segment({:text, text}), do: escape(text)
  defp segment({:bold, text}), do: "**" <> escape(text) <> "**"

  defp segment({:link, label, url}),
    do: PageMarkdown.link(escape_label(label), target(url))

  # The guide's own links are absolute in Markdown: "/cz/produkty/x" becomes
  # the page's full URL, which Markdown can carry. A source is already one.
  defp target("/" <> _ = path), do: Paths.url(path)
  defp target(url), do: url

  # A link's label: `PageMarkdown.link/2` escapes its brackets and a table's
  # `PageMarkdown.table/2` its pipe, so escaping those here too would leave a
  # literal backslash in front of each.
  defp escape_label(text) do
    text
    |> String.replace(~r/\r?\n\s*/, " ")
    |> String.replace(~r/([\\`*_{}<>])/, "\\\\\\1")
    |> String.replace(~r/\A(\s*)([#>+\-])/, "\\1\\\\\\2")
    |> String.replace(~r/\A(\s*\d+)([.)])/, "\\1\\\\\\2")
    |> escape_entities()
  end

  # Markdown's own characters in a writer's text stay text: no heading or list
  # starts where the writer meant a sentence. A newline becomes a space, as in
  # HTML, and a table escapes the pipe in its own cells.
  defp escape(text) do
    text
    |> String.replace(~r/\r?\n\s*/, " ")
    |> String.replace(~r/([\\`*_{}\[\]<>])/, "\\\\\\1")
    |> String.replace(~r/\A(\s*)([#>+\-])/, "\\1\\\\\\2")
    |> String.replace(~r/\A(\s*\d+)([.)])/, "\\1\\\\\\2")
    |> escape_entities()
  end

  # An ampersand that starts an entity would be read as one: the HTML prints
  # the field's text as it is, so the Markdown keeps it text too.
  defp escape_entities(text) do
    String.replace(text, ~r/&(?=#\d+;|#[xX][0-9A-Fa-f]+;|[A-Za-z][A-Za-z0-9]*;)/, "\\&")
  end
end
