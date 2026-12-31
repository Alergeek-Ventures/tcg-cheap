defmodule TcgCheapWeb.Articles.Slovenia.Releases do
  @moduledoc """
  Slovenia's "Kdaj izide naslednji Pokémon set?": the next set with a known
  release day, how many days are left to it, and the cheapest pre-order of
  each kind today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Slovenian
  market in TcgCheapWeb.Article.Rows.releases/1: the publisher's release
  days, the set pages' product reads for the pre-orders, and SetStock's
  in-stock boosters for the released sets. The layout (Layouts.releases/2)
  writes the numbers; this module only supplies the Slovenian words.

  A Slovenian shop's price is without delivery; a shop abroad's price
  includes its delivery to Slovenia.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Dan izida naslednjega seta Pokémon TCG, najcenejša prednaročila in zadnji izidi."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "kdaj-izide-naslednji-pokemon-set"

  @impl true
  def title(_data), do: "Kdaj izide naslednji Pokémon set?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "Naslednji set Pokémon TCG je #{name} in izide #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Poglej zadnje izide in današnje cene boosterjev.",
        else: "Poglej najcenejše prednaročilo in zadnje izide."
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

  # The Slovenian words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("danes", "jutri", "čez N
  # dni"), so it stands in brackets after the date, where all three read
  # right. The basis phrases are the site's own: a Slovenian shop's price is
  # without delivery, a shop abroad's carries its delivery to Slovenia.
  defp text do
    %{
      lead_booster:
        "Naslednji set je %{set} in izide %{day} (%{days}). Najcenejši booster " <>
          "v prednaročilu stane %{price} (%{basis}).",
      lead_other:
        "Naslednji set je %{set} in izide %{day} (%{days}). Posamezni boosterji " <>
          "še niso v prednaročilu. %{product} stane od %{price} (%{basis}).",
      lead_no_preorder:
        "Naslednji set je %{set} in izide %{day} (%{days}). Trgovine, ki jih spremljamo, še ne sprejemajo prednaročil niti " <>
          "za boosterje niti za škatle.",
      lead_last:
        "Datuma naslednjega izida še ne poznamo. Zadnji set je bil %{set} " <>
          "in je izšel %{day}.",
      lead_none: "Datuma naslednjega izida še ne poznamo.",
      day_label: "Datum izida",
      cheapest_label: "Najcenejši booster v prednaročilu",
      cheapest_other_label: "Najcenejši izdelek v prednaročilu",
      shops_label: "Trgovine s prednaročili",
      set_heading: "%{set} – izid %{day}",
      recent_heading: "Zadnji izidi",
      set_column: "Set",
      day_column: "Izid",
      booster_column: "Booster danes",
      recent_booster: "%{price} (%{basis})",
      recent_none: "ni na zalogi",
      basis_domestic: "brez dostave",
      basis_abroad: "z dostavo v Slovenijo",
      note:
        "Datum izida določi založnik. Trgovine lahko prednaročila " <>
          "odpošljejo tudi po tem datumu, cene pa se lahko še spremenijo."
    }
  end
end
