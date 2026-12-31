defmodule TcgCheapWeb.Articles.Hungary.Releases do
  @moduledoc """
  Hungary's "Mikor jön ki a következő Pokémon szett?": the next set with a
  known release day, how many days are left to it, and the cheapest pre-order
  of each kind today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Hungarian
  market in TcgCheapWeb.Article.Rows.releases/1: the publisher's release
  days, the set pages' product reads for the pre-orders, and SetStock's
  in-stock boosters for the released sets. The layout (Layouts.releases/2)
  writes the numbers; this module only supplies the Hungarian words.

  A Hungarian shop's price is without delivery; a shop abroad's price
  includes its delivery to Hungary. A set name, a price and a date stand
  bare in the sentences, so no suffix hangs on them.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "A következő Pokémon TCG szett megjelenési napja, a legolcsóbb előrendelések és a legutóbbi megjelenések."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "mikor-jon-ki-a-kovetkezo-pokemon-szett"

  @impl true
  def title(_data), do: "Mikor jön ki a következő Pokémon szett?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    Format.sentence(
      "A következő Pokémon TCG szett: #{name}, megjelenése: #{Format.date(day)}. " <>
        if(tiles == [],
          do: "Lásd a legutóbbi megjelenéseket és a mai boosterárakat.",
          else: "Lásd a legolcsóbb előrendelést és a legutóbbi megjelenéseket."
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

  # The Hungarian words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("ma", "holnap", "N nap
  # múlva"), so it stands in brackets after the date, where all three read
  # right. A Hungarian date ends with its own full stop, so the last-release
  # lead ends at the date without another one. The basis phrases are the
  # site's own: a Hungarian shop's price is without delivery, a shop abroad's
  # carries its delivery to Hungary.
  defp text do
    %{
      lead_booster:
        "A következő szett: %{set}. Megjelenés: %{day} (%{days}). Az " <>
          "előrendelhető boosterek közül a legolcsóbb %{price} (%{basis}).",
      lead_other:
        "A következő szett: %{set}. Megjelenés: %{day} (%{days}). Külön " <>
          "booster még nem rendelhető elő. %{product}: " <>
          "%{price} előrendelésben (%{basis}).",
      lead_no_preorder:
        "A következő szett: %{set}. Megjelenés: %{day} (%{days}). A figyelt " <>
          "boltokban még nem lehet boostert vagy dobozt előrendelni.",
      lead_last:
        "A következő megjelenés dátumát még nem ismerjük. A legutóbbi " <>
          "szett: %{set}, megjelenése: %{day}",
      lead_none: "A következő megjelenés dátumát még nem ismerjük.",
      day_label: "Megjelenés",
      cheapest_label: "Legolcsóbb előrendelhető booster",
      cheapest_other_label: "Legolcsóbb előrendelhető termék",
      shops_label: "Itt már előrendelhető",
      set_heading: "%{set} – megjelenés: %{day}",
      recent_heading: "Legutóbbi megjelenések",
      set_column: "Szett",
      day_column: "Megjelenés",
      booster_column: "Booster ára ma",
      recent_booster: "%{price} (%{basis})",
      recent_none: "nincs raktáron",
      basis_domestic: "szállítási díj nélkül",
      basis_abroad: "Magyarországra szállítással",
      note:
        "A megjelenési dátumot a kiadó adja meg. A boltok az " <>
          "előrendeléseket a megjelenés után is küldhetik, és az árak még változhatnak."
    }
  end
end
