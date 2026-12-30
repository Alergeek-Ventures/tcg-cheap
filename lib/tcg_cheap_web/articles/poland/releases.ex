defmodule TcgCheapWeb.Articles.Poland.Releases do
  @moduledoc """
  Poland's "Kiedy premiera nowych kart Pokémon?": the next set with a known
  release day, how many days are left to it, and the cheapest pre-order of
  each kind today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Polish market
  in TcgCheapWeb.Article.Rows.releases/1: the publisher's release days, the
  set pages' product reads for the pre-orders, and SetStock's in-stock
  boosters for the released sets. The layout (Layouts.releases/2) writes the
  numbers; this module only supplies the Polish words.

  Polish articles are not listed in the region's menus
  (TcgCheap.Countries.Poland.region/0): this one is named in its
  articles_indexed, so search engines and the sitemap carry it while the
  home page keeps the three guides it always had.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Kiedy wychodzi następny set Pokémon TCG, gdzie jest najtańsza przedsprzedaż " <>
                 "i ile kosztują dziś boostery z ostatnich setów."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "premiery-kart-pokemon"

  @impl true
  def title(_data), do: "Kiedy premiera nowych kart Pokémon?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "Następny set Pokémon TCG to #{name}, premiera #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Zobacz też ostatnie premiery i dzisiejsze ceny boosterów.",
        else: "Zobacz najtańszą przedsprzedaż i ostatnie premiery."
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

  # The Polish words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The basis phrases are the site's own: a Polish shop's price
  # is without delivery, a shop abroad's carries its delivery to Poland.
  defp text do
    %{
      lead_booster:
        "Następny set to %{set}. Premiera %{day}, %{days}. Najtańszy booster " <>
          "w przedsprzedaży kosztuje %{price} (%{basis}).",
      lead_other:
        "Następny set to %{set}. Premiera %{day}, %{days}. Pojedynczych " <>
          "boosterów w przedsprzedaży jeszcze nie ma. %{product} kosztuje " <>
          "od %{price} (%{basis}).",
      lead_no_preorder:
        "Następny set to %{set}. Premiera %{day}, %{days}. Sklepy, które " <>
          "sprawdzamy, nie mają jeszcze boosterów ani boxów w przedsprzedaży.",
      lead_last:
        "Nie znamy jeszcze daty następnej premiery. Ostatni set to %{set}, " <>
          "premiera %{day}.",
      lead_none: "Nie znamy jeszcze daty następnej premiery.",
      day_label: "Premiera",
      days_label: "Do premiery",
      cheapest_label: "Najtańszy booster w przedsprzedaży",
      cheapest_other_label: "Najtańszy produkt w przedsprzedaży",
      shops_label: "Sklepy z przedsprzedażą",
      set_heading: "%{set} – premiera %{day}",
      recent_heading: "Ostatnie premiery",
      set_column: "Set",
      day_column: "Premiera",
      booster_column: "Booster dziś",
      recent_booster: "%{price} (%{basis})",
      recent_none: "brak na stanie",
      basis_domestic: "bez dostawy",
      note:
        "Dzień premiery podaje wydawca. Sklep może wysłać zamówienie " <>
          "z przedsprzedaży później, a cena może się jeszcze zmienić."
    }
  end
end
