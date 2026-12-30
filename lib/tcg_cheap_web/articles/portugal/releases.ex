defmodule TcgCheapWeb.Articles.Portugal.Releases do
  @moduledoc """
  Portugal's "Quando sai a próxima expansão Pokémon?": the next set with a known
  release day, how many days are left to it, and the cheapest pre-order of
  each kind today, then the last releases with today's cheapest booster.

  Every figure is today's, from the guide's own reads for the Portuguese
  market in TcgCheapWeb.Article.Rows.releases/1: the publisher's release
  days, the set pages' product reads for the pre-orders, and SetStock's
  in-stock boosters for the released sets. The layout (Layouts.releases/2)
  writes the numbers; this module only supplies the Portuguese words.

  A Portuguese shop's price is without delivery; a shop abroad's price
  includes its delivery to Portugal.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @description "As expansões Pokémon TCG mais recentes com a data de lançamento e o " <>
                 "preço do booster hoje."

  @impl true
  def topic, do: :releases

  @impl true
  def slug, do: "quando-sai-a-proxima-expansao-pokemon"

  @impl true
  def title(_data), do: "Quando sai a próxima expansão Pokémon?"

  @impl true
  def description(%{rows: %{next: %{name: name, released_on: day, tiles: tiles}}}) do
    "A próxima expansão Pokémon TCG é #{name} e sai a #{Format.date(day)}. " <>
      if(tiles == [],
        do: "Vê os lançamentos recentes e os preços atuais dos boosters.",
        else: "Vê a pré-venda mais barata e os lançamentos recentes."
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

  # The Portuguese words of the releases layout: the lead's forms for a booster
  # on pre-order, another kind, no pre-order at all, and no coming set; the
  # chips' labels; the tile rows' headings; the last releases' table; and the
  # closing note. The days figure is the site's own ("hoje", "amanhã", "dentro
  # de N dias"), so it stands in brackets after the date, where all three read
  # right. The basis phrases are the site's own: a Portuguese shop's price is
  # without delivery, a shop abroad's carries its delivery to Portugal.
  defp text do
    %{
      lead_booster:
        "A próxima expansão é %{set} e sai a %{day} (%{days}). O booster mais " <>
          "barato em pré-venda custa %{price} (%{basis}).",
      lead_other:
        "A próxima expansão é %{set} e sai a %{day} (%{days}). Ainda não há " <>
          "boosters avulsos em pré-venda. %{product} está em pré-venda " <>
          "a partir de %{price} (%{basis}).",
      lead_no_preorder:
        "A próxima expansão é %{set} e sai a %{day} (%{days}). As lojas que " <>
          "acompanhamos ainda não têm boosters nem caixas em pré-venda.",
      lead_last:
        "Ainda não conhecemos a data do próximo lançamento. A última expansão " <>
          "foi %{set} e saiu a %{day}.",
      lead_none: "Ainda não conhecemos a data do próximo lançamento.",
      day_label: "Data de lançamento",
      cheapest_label: "Booster mais barato em pré-venda",
      cheapest_other_label: "Produto mais barato em pré-venda",
      shops_label: "Lojas com pré-vendas",
      set_heading: "%{set} – lançamento a %{day}",
      recent_heading: "Lançamentos recentes",
      set_column: "Expansão",
      day_column: "Lançamento",
      booster_column: "Booster hoje",
      recent_booster: "%{price} (%{basis})",
      recent_none: "sem stock",
      basis_domestic: "sem portes",
      basis_abroad: "com envio para Portugal",
      note:
        "A data de lançamento é anunciada pela editora. As lojas podem " <>
          "enviar os produtos comprados em pré-venda depois dessa data e " <>
          "os preços ainda podem mudar."
    }
  end
end
