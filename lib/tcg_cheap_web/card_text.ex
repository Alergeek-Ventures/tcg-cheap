defmodule TcgCheapWeb.CardText do
  @moduledoc """
  The sentences that read the same on every page that prices a card: what an
  old card's Cardmarket trend does and does not say, and what its stamped
  versions are called. The card page, its Markdown version and the most
  expensive cards page show them.

  The example is the one the ranking's note records, kept beside the era it
  belongs to (`TcgCheap.Cards.Expensive.old_card_example/0`): it is a
  hand-recorded case, not a figure any page reads.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards.Expensive
  alias TcgCheapWeb.Format

  @doc """
  Why an old card's Cardmarket trend does not say what the card costs, with
  the example: a trend that mixes copies in different condition and graded
  ones counts for many times the cheapest copy on offer.
  """
  @spec old_card_note() :: String.t()
  def old_card_note do
    gettext(
      "Przy starszych kartach trend Cardmarket miesza egzemplarze w różnym stanie i z oceną, więc nie mówi, ile kosztuje karta. Przykład z %{date}: zwykły Gengar ze Skyridge miał trend %{trend}, a najtańszy egzemplarz kosztował %{cheapest}.",
      example()
    )
  end

  @doc """
  The ranking's note: which cards the page prices today, and the same caveat
  for the older ones.
  """
  @spec ranking_old_card_note() :: String.t()
  def ranking_old_card_note do
    gettext(
      "Ceny z dziś podajemy dla kart od ery Sword & Shield (od listopada 2019). Przy starszych kartach trend Cardmarket miesza egzemplarze w różnym stanie i z oceną, więc nie mówi, ile kosztuje karta. Przykład z %{date}: zwykły Gengar ze Skyridge miał trend %{trend}, a najtańszy egzemplarz kosztował %{cheapest}.",
      example()
    )
  end

  @doc """
  A stamped version's name (`TcgCheap.Cards.StampedVersions`). Most stamps are
  names or words printed on the card, the same in every language.
  """
  @spec stamp_label(String.t()) :: String.t()
  def stamp_label(stamp) do
    names = stamp |> String.split(", ") |> Enum.map_join(", ", &stamp_name/1)
    gettext("stempel: %{stamp}", stamp: names)
  end

  defp stamp_name("Set logo"), do: gettext("logo zestawu")
  defp stamp_name("Snowflake"), do: gettext("płatek śniegu")
  defp stamp_name(name), do: name

  @doc "How to tell a stamped version from the ordinary card."
  @spec stamp_note() :: String.t()
  def stamp_note,
    do: gettext("Stempel to nadrukowany na karcie znak lub napis, którego zwykła karta nie ma.")

  defp example do
    %{trend_eur: trend, cheapest_eur: cheapest, recorded_on: recorded_on} =
      Expensive.old_card_example()

    [
      date: Format.date(recorded_on),
      trend: Format.eur(trend, 0),
      cheapest: Format.eur(cheapest, 0)
    ]
  end
end
