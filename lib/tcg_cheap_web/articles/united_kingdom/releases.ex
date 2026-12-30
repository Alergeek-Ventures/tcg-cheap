defmodule TcgCheapWeb.Articles.UnitedKingdom.Releases do
  @moduledoc """
  The United Kingdom's "When does the next Pokémon TCG set come out?": the
  next set with a known release day, how many days are left to it, and the
  cheapest pre-order of each kind today, then the last releases with today's
  cheapest booster.

  Every figure is today's, from the guide's own reads for the UK market in
  TcgCheapWeb.Article.Rows.releases/1: the publisher's release days, the set
  pages' product reads for the pre-orders, and SetStock's in-stock boosters
  for the released sets. The layout (Layouts.releases/2) writes the numbers;
  this module only supplies the English words.

  A UK shop's price is without delivery; a shop abroad's price includes its
  delivery to the UK. While a price from abroad stands on the page, the
  import note the where-to-buy guide prints stands under it too: a parcel
  from outside the UK can arrive with import VAT, duty and a courier handling
  fee.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "The latest Pokémon TCG sets with their release dates and what a " <>
                 "booster costs today."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "next-pokemon-tcg-set-release-date"

  @impl true
  def title(_data), do: "When does the next Pokémon TCG set come out?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "The next Pokémon TCG set is #{name}, out on #{Format.date(day)}. " <>
      if(tiles == [],
        do: "See recent releases and today's booster prices.",
        else: "See the cheapest pre-order and recent releases."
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
  def blocks(data) do
    Layouts.releases(data.rows, text()) ++ abroad_note(data.rows)
  end

  # The import note stands only while a price from abroad stands on the page,
  # as on the where-to-buy guide: the parcel sentence is that guide's own.
  defp abroad_note(rows) do
    abroad? =
      Enum.any?(rows.upcoming, fn set ->
        Enum.any?(set.tiles, &(&1.basis == :abroad))
      end) or Enum.any?(rows.recent, &(&1.booster && &1.booster.basis == :abroad))

    if abroad? do
      [
        {:p,
         "A parcel from outside the UK can arrive with import VAT, duty and a " <>
           "courier handling fee."}
      ]
    else
      []
    end
  end

  # The English words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("today", "tomorrow", "in
  # N days"), so it stands in brackets after the date, where all three read
  # right. The basis phrases are the site's own: a UK shop's price is without
  # delivery, a shop abroad's carries its delivery to the UK.
  defp text do
    %{
      lead_booster:
        "The next set is %{set}. It comes out on %{day} (%{days}). The cheapest " <>
          "booster on pre-order is %{price} (%{basis}).",
      lead_other:
        "The next set is %{set}. It comes out on %{day} (%{days}). Single boosters " <>
          "are not on pre-order yet. %{product} starts at %{price} (%{basis}).",
      lead_no_preorder:
        "The next set is %{set}. It comes out on %{day} (%{days}). The shops we " <>
          "check have no boosters or boxes on pre-order yet.",
      lead_last:
        "We do not know the date of the next release yet. The last set was " <>
          "%{set}, which came out on %{day}.",
      lead_none: "We do not know the date of the next release yet.",
      day_label: "Release date",
      cheapest_label: "Cheapest booster on pre-order",
      cheapest_other_label: "Cheapest product on pre-order",
      shops_label: "Shops with pre-orders",
      set_heading: "%{set} – out on %{day}",
      recent_heading: "Recent releases",
      set_column: "Set",
      day_column: "Release date",
      booster_column: "Booster today",
      recent_booster: "%{price} (%{basis})",
      recent_none: "out of stock",
      basis_domestic: "without delivery",
      basis_abroad: "with delivery to the UK",
      note:
        "The release date comes from the publisher. Shops may send " <>
          "pre-orders after that date, and prices can still change."
    }
  end
end
