defmodule TcgCheapWeb.Articles.Netherlands.Bulk do
  @moduledoc """
  Nederland: "Bulk Pokémon-kaarten: welke kaarten je eruit haalt" — wat een
  stapel kaarten is die je niet per stuk verkoopt, welke kaarten van de
  kaartenlijst zo weinig waard zijn dat ze in zo'n stapel horen, en hoe je op de
  kaartpagina ziet of één kaart te veel waard is om weg te geven.

  Geen winkel die de gids leest, publiceert een inkooptarief voor bulk, dus de
  pagina noemt geen bedrag per kaart en leest geen advertenties. De banden, hun
  labels, hun aantallen en de voorbeeldkaarten komen bij elke render uit
  TcgCheap.Cards.Guide.browse/3, op één basis: de Cardmarket-trend zonder
  verzending, van kaarten die vandaag bij een winkel op voorraad zijn.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Bands, Guide, Set}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :bulk

  @impl true
  def slug, do: "bulk-pokemon-kaarten"

  @impl true
  def title(_data), do: "Bulk Pokémon-kaarten: welke kaarten je eruit haalt"

  @impl true
  def description(%{total: total, under: under}) when total > 0 do
    "Geen winkel die we lezen publiceert een bulk-tarief. De twee laagste banden " <>
      "tellen #{Format.cards(total)} op voorraad met een trend " <> under <> "."
  end

  def description(_no_prices) do
    "Wat bulk is, wat de kaartenlijst aan kaarten in de laagste prijsbanden laat " <>
      "zien en waarom geen winkel die we lezen een bulk-tarief publiceert."
  end

  @impl true
  def updated_on(_data), do: Date.utc_today()

  # The two rarity classes the page contrasts: bulk is commons and uncommons,
  # so both sides of the comparison come from these classes.
  @bulk_rarities ["Common", "Uncommon"]

  @impl true
  def data(region, _now) do
    lowest_bands = region.market |> Bands.all() |> Enum.take(2)

    bands =
      lowest_bands
      |> Enum.map(&band_row(&1, region.market))

    ceiling = lowest_bands |> List.last() |> then(&(&1 && elem(&1, 1)))
    bulk = bulk_rows(lowest_bands, region.market)
    above = above_rows(bulk, ceiling, region.market)

    bulk_tiles = Enum.map(bulk, &example_tile(&1, region, :bulk))
    above_tiles = Enum.map(above, &example_tile(&1, region, :above))

    %{
      bands: bands,
      total: bands |> Enum.map(& &1.count) |> Enum.sum(),
      under: under_label(List.last(bands)),
      ceiling: ceiling,
      examples: bulk_tiles ++ above_tiles,
      above: above_tiles,
      rarities: above |> Enum.map(& &1.card.rarity) |> Enum.uniq(),
      cards_path: Paths.page_path(region, :cards)
    }
  end

  # The link opens the list with its in-stock filter on, so it shows the cards
  # counted here.
  defp band_row({_from, _to} = band, market) do
    {_cards, _more, count} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

    %{
      label: label(band),
      from: elem(band, 0),
      to: elem(band, 1),
      path: Paths.cards(cena: Bands.value(band), dostepne: "1"),
      count: count
    }
  end

  # Two cards of the two lowest bands, with their trend as the tile's price:
  # the page's own basis, not a shop's asking price. One common and one
  # uncommon, the classes the page contrasts, so the bulk pair cannot be a
  # rare card that the contrast side would also claim. The examples on both
  # sides leave out old cards, whose trend does not say what they cost.
  defp bulk_rows(bands, market) do
    cards =
      Enum.flat_map(bands, fn band ->
        {cards, _more, _count} =
          Guide.browse(
            %{query: "", stock: :in, expansion: nil, band: band, rated?: true},
            0,
            market
          )

        Enum.filter(cards, &(from_boosters?(&1) and &1.card.rarity in @bulk_rarities))
      end)

    Enum.uniq_by(cards, & &1.card.rarity)
    |> Enum.take(2)
  end

  # The dearest in-stock card of each of those classes above the bulk ceiling:
  # the cards a stack should not keep. Each row comes from the same in-stock
  # read as the bands, so the two sides of the contrast share one basis.
  defp above_rows(_bulk, nil, _market), do: []

  defp above_rows(bulk, ceiling, market) do
    bulk
    |> Enum.map(& &1.card.rarity)
    |> Enum.uniq()
    |> Enum.flat_map(fn rarity ->
      {cards, _more, _count} =
        Guide.browse(
          %{
            query: "",
            stock: :in,
            expansion: nil,
            band: {ceiling, nil},
            rarity: rarity,
            rated?: true,
            sort: :desc
          },
          0,
          market
        )

      cards
      |> Enum.filter(&from_boosters?/1)
      |> Enum.take(1)
    end)
    |> Enum.take(2)
  end

  # A priced card that a stack from boosters can hold: a promo's rarity says
  # nothing about sorting one.
  defp from_boosters?(row),
    do: row.cardmarket_trend != nil and not Set.promo?(%{name: row.expansion_name})

  defp example_tile(row, region, side) do
    %{
      name: row.card.name,
      price: Format.price(row.cardmarket_trend),
      meta:
        [row.card.rarity, row.card.number, row.expansion_name]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" · "),
      note: "Cardmarket-trend · " <> side_label(side),
      path: Paths.localize(region, row.path),
      image: row.image
    }
  end

  defp side_label(:bulk), do: "bulk"
  defp side_label(:above), do: "boven bulk"

  defp label({from, nil}), do: "vanaf " <> Format.band_price(from)

  defp label({from, to}) do
    if Decimal.equal?(from, Decimal.new("0")),
      do: "onder " <> Format.band_price(to),
      else: Format.band_range(from, to)
  end

  defp under_label(nil), do: ""

  defp under_label(%{to: nil, from: from}), do: "vanaf " <> Format.band_price(from)
  defp under_label(%{to: to}), do: "onder " <> Format.band_price(to)

  # The home page's cover: one of the cheapest cards the page shows, so the
  # tile carries a picture of the band it talks about.
  @impl true
  def cover(%{examples: examples}) do
    case Enum.find(examples, & &1.image) do
      nil -> nil
      tile -> %{picture: tile.image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      chips_section(data),
      example_section(data),
      what_section(data),
      use_section()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer the title asks for: which cards of a stack are worth pulling
  # out, counted by the list. The buy-back rate for the rest is the one figure
  # the page would need and cannot quote, so the lead says the page does not
  # have it rather than letting the stack's worth go unmentioned.
  defp lead(%{total: 0} = data) do
    "Een stapel bulk verkoop je niet per kaart, en wat een winkel voor de rest " <>
      "betaalt, publiceert geen winkel die we lezen. Welke kaarten er te weinig " <>
      "waard zijn om apart te verkopen, zie je op de " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      ". In de twee laagste banden staat vandaag geen kaart op voorraad met een " <>
      "Cardmarket-trend."
  end

  defp lead(%{total: total, under: under} = data) do
    "Een stapel bulk verkoop je niet per kaart, en wat een winkel voor de rest " <>
      "betaalt, publiceert geen winkel die we lezen. Welke kaarten er te weinig " <>
      "waard zijn om apart te verkopen, zie je op de " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      ": de twee laagste banden tellen #{Format.cards(total)} op voorraad met een " <>
      "Cardmarket-trend " <>
      under <> "."
  end

  # The two bands' counts, each label opening the list filtered on that band.
  defp chips_section(%{total: 0}), do: []

  defp chips_section(%{bands: bands}) do
    chips =
      bands
      |> Enum.reject(&(&1.count == 0))
      |> Enum.map(fn band ->
        %{
          label: ArticleText.link(band.label, band.path),
          value: Format.number(band.count),
          caption: "op voorraad, met een trend",
          detail: nil
        }
      end)

    if chips == [], do: [], else: [{:chips, chips}]
  end

  defp example_section(%{examples: []}), do: []

  defp example_section(%{examples: examples} = data) do
    [
      {:h2, "Bulk en wat je eruit haalt"},
      {:p,
       "De prijs op de tegel is de Cardmarket-trend zonder verzending; de link " <>
         "opent de kaartpagina met de trend, de winkelprijzen en het oordeel."},
      {:cards, examples}
    ] ++ above_note(data)
  end

  # The one line the contrast rests on: which cards each side holds, naming
  # the classes the two sides actually found.
  defp above_note(%{above: []}), do: []

  defp above_note(%{ceiling: ceiling, rarities: rarities}) do
    [
      {:p,
       "Bij bulk staat per zeldzaamheid een kaart uit de twee laagste banden; " <>
         "boven bulk de duurste kaart op voorraad per zeldzaamheid vanaf het " <>
         "Sword & Shield-tijdperk (" <>
         Enum.join(rarities, " en ") <>
         ") boven " <> Format.band_price(ceiling) <> "."}
    ]
  end

  # What a bulk is, and the one basis its numbers share, so a count never
  # promises stock or a shop price it does not have.
  defp what_section(data) do
    [
      {:h2, "Wat bulk is"},
      {:p, what_text()},
      {:p, count_text(data)}
    ]
  end

  defp what_text do
    "Bulk is de stapel commons, uncommons, energie en duplicaten die je niet " <>
      "per stuk verkoopt."
  end

  defp count_text(data) do
    "De aantallen komen uit de " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      ": geteld zijn kaarten met een Cardmarket-trend die vandaag bij een van de " <>
      "winkels op voorraad zijn. De band bepaalt de trend, niet de winkelprijs."
  end

  # The way out of the stack: one card at a time, on its own page.
  defp use_section do
    [
      {:h2, "Wat je ermee doet"},
      {:p,
       "Elke kaart in de lijst opent zijn kaartpagina met de Cardmarket-prijs, de " <>
         "winkelprijzen en het oordeel. Is een kaart meer waard dan de rest van de " <>
         "stapel, verkoop hem dan los; de rest is bulk."}
    ]
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
