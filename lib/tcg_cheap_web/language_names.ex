defmodule TcgCheapWeb.LanguageNames do
  @moduledoc """
  A language's name as a sentence needs it: an adverb ("po czesku", "in
  Czech", "v češtině"), not the language's own name. A notice says which
  language a page is written in and which one the page it offers is in, so
  both names must fit the sentence around them.

  Every name is a `gettext` msgid written in Polish; each language's
  catalogue translates it. Call `adverb/1` under the language the sentence is
  written in.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.Languages

  @doc "The adverb for the language `code`, in the current language."
  @spec adverb(String.t()) :: String.t()
  def adverb("pl"), do: gettext("po polsku")
  def adverb("en"), do: gettext("po angielsku")
  def adverb("cs"), do: gettext("po czesku")
  def adverb("hr"), do: gettext("po chorwacku")
  def adverb("hu"), do: gettext("po węgiersku")
  def adverb("nl"), do: gettext("po niderlandzku")
  def adverb("pt"), do: gettext("po portugalsku")
  def adverb("sv"), do: gettext("po szwedzku")
  def adverb("sl"), do: gettext("po słoweńsku")

  # A language added without its clause still gets a notice: it falls back to
  # the default language's module, as every language lookup here does. Add the
  # clause with the new language.
  def adverb(code), do: Languages.get(code).name()
end
