defmodule TcgCheapWeb.Articles.Netherlands.Releases do
  @moduledoc """
  The Netherlands' "Wanneer komt de nieuwe Pokémon-set uit?": the next set
  with a known release day, how many days are left to it, and the cheapest
  pre-order of each kind today, then the last releases with today's cheapest
  booster.

  Every figure is today's, from the guide's own reads for the Dutch market in
  TcgCheapWeb.Article.Rows.releases/1: the publisher's release days, the set
  pages' product reads for the pre-orders, and SetStock's in-stock boosters
  for the released sets. The layout (Layouts.releases/2) writes the numbers;
  this module only supplies the Dutch words.

  A Dutch shop's price is without delivery; a shop abroad's price includes
  its delivery to the Netherlands.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "De laatste Pokémon-sets met hun releasedatum en wat een booster " <>
                 "vandaag kost."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "wanneer-komt-de-nieuwe-pokemon-set-uit"

  @impl true
  def title(_data), do: "Wanneer komt de nieuwe Pokémon-set uit?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "De volgende Pokémon-set is #{name} en komt uit op #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Bekijk recente releases en de boosterprijzen van vandaag.",
        else: "Bekijk de goedkoopste pre-order en recente releases."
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

  # The Dutch words of the releases layout: the lead's forms for a booster on
  # pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("vandaag", "morgen",
  # "over N dag/dagen"), so it stands in brackets after the date, where all
  # three read right. The basis phrases are the site's own: a Dutch shop's
  # price is without delivery, a shop abroad's carries its delivery to the
  # Netherlands.
  defp text do
    %{
      lead_booster:
        "De volgende set is %{set} en komt uit op %{day} (%{days}). De " <>
          "goedkoopste booster als pre-order kost %{price} (%{basis}).",
      lead_other:
        "De volgende set is %{set} en komt uit op %{day} (%{days}). Losse " <>
          "boosters zijn nog niet als pre-order te koop. %{product} is " <>
          "te bestellen vanaf %{price} (%{basis}).",
      lead_no_preorder:
        "De volgende set is %{set} en komt uit op %{day} (%{days}). De winkels " <>
          "die we volgen hebben nog geen boosters of boxen als pre-order.",
      lead_last:
        "We weten de datum van de volgende release nog niet. De laatste set " <>
          "was %{set}, uitgekomen op %{day}.",
      lead_none: "We weten de datum van de volgende release nog niet.",
      day_label: "Release",
      cheapest_label: "Goedkoopste booster als pre-order",
      cheapest_other_label: "Goedkoopste product als pre-order",
      shops_label: "Winkels met pre-order",
      set_heading: "%{set} – release %{day}",
      recent_heading: "Recente releases",
      set_column: "Set",
      day_column: "Release",
      booster_column: "Booster vandaag",
      recent_booster: "%{price} (%{basis})",
      recent_none: "niet op voorraad",
      basis_domestic: "zonder verzending",
      basis_abroad: "met verzending naar Nederland",
      note:
        "De releasedatum komt van de uitgever. Winkels kunnen pre-orders ook " <>
          "na de releasedatum versturen en de prijs kan nog veranderen."
    }
  end
end
