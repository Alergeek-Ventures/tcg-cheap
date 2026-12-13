defmodule TcgCheapWeb.ArticleText do
  @moduledoc """
  The articles' inline markup: `[label](url)` and `**bold**`, nothing else.

  A block's text is split into text, bold and link segments so both renderers
  (`TcgCheapWeb.ArticleComponents` for HTML, `TcgCheapWeb.ArticleMarkdown` for
  Markdown) write the same words. Links are only the guide's own paths (built
  with `TcgCheapWeb.Paths`) and `https` sources; any other URL renders as its
  label alone. Bold text itself holds no `*`.
  """

  @token ~r/\*\*[^*]+\*\*|\[[^\]]+\]\([^)\s]+\)/

  @type segment ::
          {:text, String.t()}
          | {:bold, String.t()}
          | {:link, String.t(), String.t()}

  @doc """
  The form a count takes, indexed by the page language's Gettext plural
  rule (`Gettext.Plural.plural/2`), never by a fixed singular-first order.
  Polish, Czech and Croatian use one (0), few for 2–4 (1) and many (2);
  Portuguese, Dutch, Swedish and English use one (0) and other (1).

  Slovenian has four forms: other (0, also 5 and more), one (1), two (2) and
  three–four (3), so its list starts with the plural:
  `["trgovin", "trgovina", "trgovini", "trgovine"]` gives "trgovina" for 1,
  "trgovini" for 2, "trgovine" for 3 and "trgovin" for 5.

  Hungarian is the exception the helper handles itself: a Hungarian number is
  followed by the singular noun ("3 bolt", not "3 boltok"), so it returns the
  first form for every count and a second form is ignored.

  The forms are the wording around the number, not the number itself:
  `ArticleText.plural(3, ["obchod", "obchody", "obchodů"])` is "obchody", so
  the sentence supplies the count ("3 obchody"). A list must carry every form
  the language uses; a shorter list falls back to its last form, which hides a
  writing bug rather than applying a plural rule.
  """
  @spec plural(integer(), [String.t()]) :: String.t()
  def plural(count, forms) when is_integer(count) and count >= 0 and forms != [] do
    Enum.at(forms, form_index(Gettext.get_locale(TcgCheapWeb.Gettext), count), List.last(forms))
  end

  # A Hungarian number takes the singular noun, whatever its count: the
  # catalogue's `Format.shops` carries "bolt" in both plural forms for this.
  defp form_index("hu", _count), do: 0
  defp form_index(locale, count), do: Gettext.Plural.plural(locale, count)

  @doc "A block's text as its segments, in order."
  @spec segments(String.t()) :: [segment()]
  def segments(text) do
    @token
    |> Regex.split(text, include_captures: true, trim: true)
    |> Enum.flat_map(&segment/1)
  end

  defp segment("**" <> rest) do
    case String.split(rest, "**", parts: 2) do
      [bold, ""] -> [{:bold, bold}]
      _unclosed -> [{:text, "**" <> rest}]
    end
  end

  # A segment that starts like a link but is not one is plain text: text such
  # as "[PSA 10] cards" must render, not raise.
  defp segment("[" <> rest) do
    case Regex.run(~r/^\[([^\]]+)\]\(([^)\s]+)\)$/, "[" <> rest) do
      [_, label, url] ->
        if safe_url?(url), do: [{:link, label, url}], else: [{:text, "[" <> rest}]

      _not_a_link ->
        [{:text, "[" <> rest}]
    end
  end

  defp segment(text), do: [{:text, text}]

  @doc """
  A link for a block's text, safe whatever the label holds: a label's brackets
  are dropped and a URL that would end the markup (whitespace or `)`) or is
  not safe is not linked at all, leaving the label as text.

  Write links with this rather than `"[\#{label}](\#{path})"`: a shop or product
  name from the data can hold the characters that break the markup.
  """
  @spec link(String.t(), String.t()) :: String.t()
  def link(label, url) do
    label = String.replace(label, ["[", "]"], "")

    if safe_url?(url) and not String.match?(url, ~r/[)\s]/) do
      "[" <> label <> "](" <> url <> ")"
    else
      label
    end
  end

  @doc "Whether a link may be rendered: a local path or an `https` source."
  @spec safe_url?(String.t()) :: boolean()
  def safe_url?(url) do
    local? =
      String.starts_with?(url, "/") and not String.starts_with?(url, "//") and
        not String.contains?(url, "\\")

    local? or String.starts_with?(url, "https://")
  end

  @doc """
  A block list split into what comes before the first heading and its sections:
  each `:h2` opens a section of the blocks that follow it.
  """
  @spec sections([{atom(), term()}]) :: {[{atom(), term()}], [{String.t(), [{atom(), term()}]}]}
  def sections(blocks) do
    {intro, sections} = Enum.reduce(blocks, {[], []}, &split/2)

    {Enum.reverse(intro),
     sections |> Enum.reverse() |> Enum.map(fn {title, rev} -> {title, Enum.reverse(rev)} end)}
  end

  defp split({:h2, title}, {intro, sections}), do: {intro, [{title, []} | sections]}

  defp split(block, {intro, []}), do: {[block | intro], []}

  defp split(block, {intro, [{title, rev} | rest]}), do: {intro, [{title, [block | rev]} | rest]}
end
