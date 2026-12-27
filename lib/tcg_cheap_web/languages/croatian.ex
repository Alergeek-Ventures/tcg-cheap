defmodule TcgCheapWeb.Languages.Croatian do
  @moduledoc """
  Croatian (`TcgCheapWeb.Language`): an ordinal day with its period, then the
  month in the genitive, lower case ("14. studenoga 2026."), as CLDR writes it.
  """

  @behaviour TcgCheapWeb.Language

  @nbsp " "
  @months ~w(siječnja veljače ožujka travnja svibnja lipnja srpnja kolovoza rujna listopada studenoga prosinca)
  @short_months ~w(sij velj ožu tra svi lip srp kol ruj lis stu pro)

  @impl true
  def code, do: "hr"

  @impl true
  def name, do: "Hrvatski"

  @impl true
  def date(date), do: "#{day_month(date)} #{date.year}."

  @impl true
  def day_month(date), do: "#{date.day}.#{@nbsp}#{month(date)}"

  @impl true
  def days_in_month(from, to), do: "#{from.day}.–#{day_month(to)}"

  @impl true
  def short_date(date), do: "#{date.day}.#{@nbsp}#{Enum.at(@short_months, date.month - 1)}"

  @impl true
  def mid_sentence(name), do: String.downcase(name)

  @impl true
  def decimal_separator, do: ","

  # A price keeps a no-break space before its currency sign ("5,99 €"), as
  # prices were written before the language formatted them. This module's
  # @nbsp is a plain space, which its dates and thousands separator need.
  @impl true
  def with_currency(amount, symbol), do: amount <> "\u00A0" <> symbol

  @impl true
  def thousands_separator, do: @nbsp

  @impl true
  def percent_space, do: "\u00A0"

  defp month(date), do: Enum.at(@months, date.month - 1)
end
