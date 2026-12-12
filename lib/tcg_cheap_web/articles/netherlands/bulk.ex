defmodule TcgCheapWeb.Articles.Netherlands.Bulk do
  @moduledoc """
  Nederland: "Bulk Pokémon-kaarten: wat het oplevert en wat je ermee doet" —
  de kaartenlijst als eerste check: welke kaarten in de laagste prijsbanden
  vallen, en hoe je op de kaartpagina ziet of een kaart te veel waard is om
  weg te geven.

  De banden en hun aantallen komen bij elke render uit
  TcgCheap.Cards.Guide.browse/3, op één basis: de Cardmarket-trend zonder
  verzending. De gids noemt geen inkoopprijzen en leest geen advertenties; dat
  zegt de pagina ook.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Bands, Guide}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :bulk

  @impl true
  def slug, do: "bulk-pokemon-kaarten"

  @impl true
  def title(_data), do: "Bulk Pokémon-kaarten: wat het oplevert en wat je ermee doet"

  @impl true
  def description(%{lowest: %{total: total, under: under}}) when total > 0 do
    "#{Format.number(total)} kaarten in de kaartenlijst hebben een Cardmarket-trend " <>
      under <> ". Check een kaart op de kaartpagina voor je hem weggeeft."
  end

  def description(_no_prices) do
    "Wat bulk is, welke kaarten in de laagste prijsbanden vallen en hoe je op de " <>
      "kaartpagina checkt of een kaart te veel waard is om weg te geven."
  end

  @impl true
  def updated_on(_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    counts =
      region.market
      |> Bands.all()
      |> Enum.take(2)
      |> Enum.with_index()
      |> Enum.map(&band_count(&1, region.market))

    %{
      lowest: lowest(counts),
      cards_path: Paths.page_path(region, :cards)
    }
  end

  defp band_count({{_from, to} = band, index}, market) do
    {_cards, _more, count} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

    %{label: label(band), path: Paths.cards_in_band(index), count: count, to: to}
  end

  defp label({from, nil}), do: "vanaf " <> Format.band_price(from)

  defp label({from, to}) do
    if Decimal.equal?(from, Decimal.new("0")),
      do: "onder " <> Format.band_price(to),
      else: Format.band_range(from, to)
  end

  defp lowest([]), do: nil

  defp lowest(counts) do
    %{
      counts: counts,
      total: counts |> Enum.map(& &1.count) |> Enum.sum(),
      under: under_label(List.last(counts))
    }
  end

  defp under_label(%{to: nil, from: from}), do: "vanaf " <> Format.band_price(from)
  defp under_label(%{to: to}), do: "onder " <> Format.band_price(to)

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      band_blocks(data),
      {:h2, "Wat bulk is"},
      {:p, what_text()},
      {:h2, "Eerst de kaart opzoeken"},
      {:p, check_text(data)},
      {:h2, "Wat de gids niet heeft"},
      {:p, not_have_text()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{lowest: %{total: 0}} = data) do
    "De " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      " telt vandaag geen kaarten met een Cardmarket-trend in de twee laagste " <>
      "prijsbanden. Welke kaarten wel in een band vallen, zie je op dezelfde lijst."
  end

  defp lead(%{lowest: %{total: total, under: under}} = data) do
    "De " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      " telt vandaag #{Format.number(total)} kaarten met een Cardmarket-trend " <>
      under <>
      ", in de twee laagste prijsbanden. De links in de tabel openen de " <>
      "lijst met die band."
  end

  defp lead(_no_prices) do
    "De gids leest vandaag geen kaartprijzen, dus hoeveel kaarten er in de laagste " <>
      "banden vallen weten we niet."
  end

  defp band_blocks(%{lowest: nil}), do: []

  defp band_blocks(data) do
    case band_section(data) do
      [] -> []
      section -> [{:h2, "De twee laagste banden"} | section]
    end
  end

  defp band_section(%{lowest: %{counts: counts}}) do
    case Enum.reject(counts, &(&1.count == 0)) do
      [] ->
        [
          {:p,
           "In de twee laagste banden staat vandaag geen kaart met een " <>
             "Cardmarket-trend."}
        ]

      [only] ->
        [
          {:p,
           "De laagste band met kaarten: " <>
             ArticleText.link(only.label, only.path) <> "."},
          {:table, ["Prijsband", "Kaarten"],
           [[ArticleText.link(only.label, only.path), Format.number(only.count)]]},
          band_note()
        ]

      [first, second] ->
        [
          {:p,
           "De twee laagste banden samen: " <>
             ArticleText.link(first.label, first.path) <>
             " en " <> ArticleText.link(second.label, second.path) <> "."},
          {:table, ["Prijsband", "Kaarten"],
           Enum.map([first, second], fn row ->
             [ArticleText.link(row.label, row.path), Format.number(row.count)]
           end)},
          band_note()
        ]
    end
  end

  defp band_section(_data), do: []

  defp band_note do
    {:p,
     "De banden volgen de Cardmarket-trend, niet de winkelprijs. Een kaart zonder " <>
       "trend valt in geen band, ook als een winkel hem wel heeft."}
  end

  defp what_text do
    "Bulk is de stapel kaarten die je niet per stuk verkoopt: commons, uncommons, " <>
      "energie en duplicaten. Welke daarvan nog iets waard zijn, zie je aan de " <>
      "Cardmarket-trend in de kaartenlijst."
  end

  defp check_text(%{cards_path: path}) do
    "Open de " <>
      link_or_text("kaartenlijst", path) <>
      " en zoek de kaart op zijn Engelse naam. De kaartpagina noemt de " <>
      "Cardmarket-trend zonder verzending, de aanbiedingen van winkels met hun " <>
      "verzending ernaast en een oordeel over de prijs."
  end

  defp not_have_text do
    "De gids heeft geen inkoopprijzen en leest geen advertenties op marktplaatsen. Je " <>
      "ziet alleen wat winkels voor een kaart vragen en wat Cardmarket als trend noemt."
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
