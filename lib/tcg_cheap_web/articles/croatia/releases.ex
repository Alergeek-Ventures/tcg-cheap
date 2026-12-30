defmodule TcgCheapWeb.Articles.Croatia.Releases do
  @moduledoc """
  Croatia's "Kada izlazi sljedeći Pokémon set?": the next set with a known
  release day, how many days are left to it, and the cheapest pre-order of
  each kind today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Croatian
  market in TcgCheapWeb.Article.Rows.releases/1: the publisher's release
  days, the set pages' product reads for the pre-orders, and SetStock's
  in-stock boosters for the released sets. The layout (Layouts.releases/2)
  writes the numbers; this module only supplies the Croatian words.

  A Croatian shop's price is without delivery; a shop abroad's price
  includes its delivery to Croatia.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Najnoviji Pokémon TCG setovi s datumom izlaska i današnjom " <>
                 "cijenom boostera."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "kada-izlazi-sljedeci-pokemon-set"

  @impl true
  def title(_data), do: "Kada izlazi sljedeći Pokémon set?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    Format.sentence(
      "Sljedeći Pokémon TCG set je #{name} i izlazi #{Format.date(day)}. " <>
        if(tiles == [],
          do: "Pogledaj zadnja izdanja i današnje cijene boostera.",
          else: "Pogledaj najjeftiniju prednarudžbu i zadnja izdanja."
        )
    )
  end

  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.releases(region)

    %{today: rows.today, region: region, rows: rows}
  end

  @impl true
  def blocks(data), do: Layouts.releases(data.rows, text())

  # The Croatian words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("danas", "sutra", "za N
  # dana"), so it stands in brackets after the date, where all three read
  # right. A Croatian date ends with its own full stop, so the last-release
  # lead ends at the date without another one. The basis phrases are the
  # site's own: a Croatian shop's price is without delivery, a shop abroad's
  # carries its delivery to Croatia.
  defp text do
    %{
      lead_booster:
        "Sljedeći set je %{set} i izlazi %{day} (%{days}). Najjeftiniji " <>
          "booster u prednarudžbi košta %{price} (%{basis}).",
      lead_other:
        "Sljedeći set je %{set} i izlazi %{day} (%{days}). Pojedinačni boosteri još nisu dostupni za prednarudžbu. " <>
          "%{product}: prednarudžba od %{price} (%{basis}).",
      lead_no_preorder:
        "Sljedeći set je %{set} i izlazi %{day} (%{days}). Trgovine koje pratimo " <>
          "još nemaju boostere ni kutije u prednarudžbi.",
      lead_last:
        "Datum sljedećeg izlaska još ne znamo. Zadnji set bio je %{set}, " <>
          "izašao je %{day}",
      lead_none: "Datum sljedećeg izlaska još ne znamo.",
      day_label: "Datum izlaska",
      cheapest_label: "Najjeftiniji booster u prednarudžbi",
      cheapest_other_label: "Najjeftiniji proizvod u prednarudžbi",
      shops_label: "Trgovine s prednarudžbom",
      set_heading: "%{set} – izlazi %{day}",
      recent_heading: "Zadnja izdanja",
      set_column: "Set",
      day_column: "Izlazak",
      booster_column: "Booster danas",
      recent_booster: "%{price} (%{basis})",
      recent_none: "nema na stanju",
      basis_domestic: "bez dostave",
      basis_abroad: "s dostavom u Hrvatsku",
      note:
        "Datum izlaska objavljuje izdavač. Trgovine mogu poslati prednarudžbe " <>
          "i nakon tog datuma, a cijene se još mogu promijeniti."
    }
  end
end
