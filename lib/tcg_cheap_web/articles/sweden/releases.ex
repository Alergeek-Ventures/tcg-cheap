defmodule TcgCheapWeb.Articles.Sweden.Releases do
  @moduledoc """
  Sweden's "När släpps nästa Pokémon-set?": the next set with a known release
  day, how many days are left to it, and the cheapest pre-order of each kind
  today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Swedish market
  in TcgCheapWeb.Article.Rows.releases/1: the publisher's release days, the
  set pages' product reads for the pre-orders, and SetStock's in-stock boosters
  for the released sets. The layout (Layouts.releases/2) writes the numbers;
  this module only supplies the Swedish words.

  A Swedish shop's price is without delivery; a shop abroad's price
  includes its delivery to Sweden.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "De senaste Pokémon TCG-seten med släppdatum och vad en " <>
                 "booster kostar i dag."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "nar-slapps-nasta-pokemon-set"

  @impl true
  def title(_data), do: "När släpps nästa Pokémon-set?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "Nästa Pokémon TCG-set är #{name} och släpps den #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Se de senaste släppen och dagens boosterpriser.",
        else: "Se den billigaste förbokningen och de senaste släppen."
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

  # The Swedish words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("i dag", "i morgon", "om
  # N dagar"), so it stands in brackets after the date, where all three read
  # right. The basis phrases are the site's own: a Swedish shop's price is
  # without delivery, a shop abroad's carries its delivery to Sweden.
  defp text do
    %{
      lead_booster:
        "Nästa set är %{set} och släpps den %{day} (%{days}). Den billigaste " <>
          "boostern att förboka kostar %{price} (%{basis}).",
      lead_other:
        "Nästa set är %{set} och släpps den %{day} (%{days}). Lösa boosters finns " <>
          "inte att förboka ännu. %{product} kostar från %{price} (%{basis}).",
      lead_no_preorder:
        "Nästa set är %{set} och släpps den %{day} (%{days}). Butikerna vi följer " <>
          "har inga boosters eller boxar att förboka ännu.",
      lead_last:
        "Vi vet ännu inte när nästa set släpps. Det senaste setet, %{set}, släpptes den %{day}.",
      lead_none: "Vi vet ännu inte när nästa set släpps.",
      day_label: "Släppdatum",
      cheapest_label: "Billigaste boostern att förboka",
      cheapest_other_label: "Billigaste produkten att förboka",
      shops_label: "Butiker med förbokning",
      set_heading: "%{set} – släpps den %{day}",
      recent_heading: "Senaste släpp",
      set_column: "Set",
      day_column: "Släppdatum",
      booster_column: "Booster i dag",
      recent_booster: "%{price} (%{basis})",
      recent_none: "inte i lager",
      basis_domestic: "utan frakt",
      basis_abroad: "med frakt till Sverige",
      note:
        "Släppdatumet kommer från utgivaren. Butikerna kan skicka förbokade produkter efter det datumet, " <>
          "och priserna kan fortfarande ändras."
    }
  end
end
