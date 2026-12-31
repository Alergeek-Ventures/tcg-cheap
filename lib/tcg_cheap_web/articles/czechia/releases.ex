defmodule TcgCheapWeb.Articles.Czechia.Releases do
  @moduledoc """
  Czechia's "Kdy vyjde další set Pokémon?": the next set with a known release
  day, how many days are left to it, and the cheapest pre-order of each kind
  today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Czech market
  in TcgCheapWeb.Article.Rows.releases/1: the publisher's release days, the
  set pages' product reads for the pre-orders, and SetStock's in-stock boosters
  for the released sets. The layout (Layouts.releases/2) writes the numbers;
  this module only supplies the Czech words.

  A Czech shop's price is without delivery; a shop abroad's price includes
  its delivery to Czechia.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "Datum vydání dalšího setu Pokémon TCG, nejlevnější předobjednávky a poslední vydání."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "kdy-vyjde-dalsi-pokemon-set"

  @impl true
  def title(_data), do: "Kdy vyjde další set Pokémon?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "Další set Pokémon TCG je #{name} a vychází #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Podívej se na poslední vydání a dnešní ceny boosterů.",
        else: "Podívej se na nejlevnější předobjednávku a poslední vydání."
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

  # The Czech words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("dnes", "zítra", "za N
  # dní"), so it stands in brackets after the date, where all three read
  # right. The basis phrases are the site's own: a Czech shop's price is
  # without delivery, a shop abroad's carries its delivery to Czechia.
  defp text do
    %{
      lead_booster:
        "Další set je %{set} a vyjde %{day} (%{days}). Nejlevnější booster " <>
          "v předobjednávce stojí %{price} (%{basis}).",
      lead_other:
        "Další set je %{set} a vyjde %{day} (%{days}). Jednotlivé boostery " <>
          "zatím nejsou v předobjednávce. %{product} stojí od %{price} (%{basis}).",
      lead_no_preorder:
        "Další set je %{set} a vyjde %{day} (%{days}). Obchody, které sledujeme, " <>
          "zatím nemají boostery ani boxy v předobjednávce.",
      lead_last:
        "Datum dalšího vydání zatím neznáme. Poslední set byl %{set}, " <>
          "vyšel %{day}.",
      lead_none: "Datum dalšího vydání zatím neznáme.",
      day_label: "Datum vydání",
      cheapest_label: "Nejlevnější booster v předobjednávce",
      cheapest_other_label: "Nejlevnější produkt v předobjednávce",
      shops_label: "Obchody s předobjednávkou",
      set_heading: "%{set} – vychází %{day}",
      recent_heading: "Poslední vydání",
      set_column: "Set",
      day_column: "Vydání",
      booster_column: "Booster dnes",
      recent_booster: "%{price} (%{basis})",
      recent_none: "není skladem",
      basis_domestic: "bez dopravy",
      basis_abroad: "s dopravou do Česka",
      note:
        "Datum vydání určuje vydavatel. Obchody mohou předobjednávky " <>
          "odeslat i po tomto datu a ceny se ještě mohou změnit."
    }
  end
end
