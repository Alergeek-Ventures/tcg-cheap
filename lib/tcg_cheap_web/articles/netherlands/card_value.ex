defmodule TcgCheapWeb.Articles.Netherlands.CardValue do
  @moduledoc """
  The Netherlands' "Oude Pokémon-kaarten gevonden: wat zijn ze waard?": how a
  reader identifies the exact printing of an old card - its name, set symbol
  and card number - how to look that print up, and what the card's page then
  shows.

  The page prices nothing itself: the example tiles come from the guide's
  market read, `TcgCheapWeb.Article.Rows.card_value/1` for the region's
  market, and a tile heads with the Cardmarket trend - the card's price, in
  euro, without delivery - with the cheapest in-stock shop offer under it. A
  card's page keeps the shop offer at the top with its verdict, and the verdict
  compares that offer with the same trend. The warning that the trend for cards
  before Sword & Shield mixes conditions and graded copies is the site's own,
  not a third party's.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  @description "Herken je oude kaart aan set-symbool en kaartnummer, zoek die " <>
                 "druk op en lees de Cardmarket-trend en de goedkoopste winkelprijs."

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "oude-pokemon-kaarten-waarde"

  @impl true
  def title(_data), do: "Oude Pokémon-kaarten gevonden: wat zijn ze waard?"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region)

    %{
      today: rows.today,
      tiles: tiles(rows.cards ++ List.wrap(Rows.old_card_example(region))),
      cards_path: rows.cards_path,
      scanner_path: rows.scanner_path,
      where_to_buy_path: rows.where_to_buy_path
    }
  end

  @impl true
  def cover(%{tiles: [%{image: image} | _rest]}) when is_binary(image), do: %{picture: image}

  def cover(_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:diagram, card_diagram()},
      {:h2, "Zo zoek je dezelfde druk op"},
      {:steps, steps(data)},
      {:h2, "Wat de kaartpagina toont"},
      {:p, price_text()}
    ] ++
      examples(data) ++
      [
        {:note, old_cards_note()},
        {:p, links(data)}
      ]
  end

  # The answer before the drawing: three marks name the print, and the card list
  # is where the card's price is.
  defp lead do
    "Een oude kaart herken je aan haar naam, het set-symbool en het " <>
      "kaartnummer. Daarmee zoek je precies dezelfde druk op in de " <>
      "kaartenlijst. Daar staat de Cardmarket-trend; bij oude kaarten is dat " <>
      "hooguit een richtprijs."
  end

  # The five points a reader reads on an old card, in the drawing's own order.
  defp card_diagram do
    %{
      kind: :card_checkpoints,
      title: "Wat je op de kaart leest",
      description:
        "Schematische kaart met vijf punten: de naam, het set-symbool, het " <>
          "kaartnummer, de uitgave en de afwerking.",
      marks: [
        {85, 10, 85, 42},
        {280, 318, 229, 289},
        {225, 318, 201, 290},
        {170, 318, 83, 148},
        {285, 70, 195, 80}
      ],
      stamp: true,
      callouts: [
        "Naam: bovenaan, in de taal van de druk.",
        "Set-symbool: rechtsonder, sinds Sun & Moon (2017) linksonder; vóór Expedition (2002) rechts onder de afbeelding. Base Set heeft er geen.",
        "Kaartnummer: rechtsonder, bijvoorbeeld 4/102; sinds Sun & Moon (2017) linksonder.",
        "Uitgave: eerste druk, unlimited of een latere reprint.",
        "Afwerking: holo, reverse holo of gewoon; dat scheelt veel in prijs."
      ]
    }
  end

  defp steps(data) do
    [
      %{
        title: "Zoek de naam",
        text:
          "Typ de naam in de kaartenlijst, of herken de kaart met de " <>
            ArticleText.link("scanner", data.scanner_path)
      },
      %{
        title: "Kies de set",
        text:
          "Filter op de set van het set-symbool, zonder symbool op Base Set; dezelfde " <>
            "naam kan in meerdere sets staan."
      },
      %{
        title: "Vergelijk het nummer",
        text: "Alleen de druk met hetzelfde kaartnummer is dezelfde kaart."
      },
      %{
        title: "Lees de kaartpagina",
        text: "Daar staat de goedkoopste aanbieding op voorraad."
      }
    ]
  end

  defp price_text do
    "Op de kaartpagina staat de goedkoopste aanbieding op voorraad bovenaan, " <>
      "met daaronder het oordeel over de prijs. De Cardmarket-prijs zie je zonder " <>
      "verzending, en ook met verzending als een Nederlandse winkel de kaart heeft. Een " <>
      "goede prijs ligt minstens 5% onder die zonder verzending. Kaarten van vóór Sword & Shield krijgen " <>
      "geen oordeel. De trend zegt wat de markt vraagt, " <>
      "niet wat een winkel voor jouw exemplaar betaalt."
  end

  defp examples(%{tiles: []}), do: []
  defp examples(%{tiles: [_one]}), do: []

  defp examples(%{tiles: tiles}) do
    [{:h2, "Voorbeelden van de lijst"}, {:cards, tiles}]
  end

  # The website's own warning, in the wording the card list and the dearest-cards
  # page use: a trend that mixes conditions and graded copies is a guide, not an
  # offer. The page gives the era a date, as those pages do.
  defp old_cards_note do
    "Bij kaarten van vóór Sword & Shield (vóór november 2019) mengt de " <>
      "Cardmarket-trend exemplaren in verschillende staat en met een gradering; " <>
      "lees hem als richtprijs."
  end

  # Only the pages this region has: a region without a dearest-cards page
  # links the card list and the buying guide alone.
  defp links(data) do
    [cards_sentence(data.cards_path), guide_sentence(data.where_to_buy_path)]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  defp cards_sentence(nil), do: "De kaarten staan in de kaartenlijst."

  defp cards_sentence(path) do
    "Alle kaarten staan in " <> ArticleText.link("de kaartenlijst", path) <> "."
  end

  defp guide_sentence(nil), do: nil

  defp guide_sentence(path) do
    "Waar je ze koopt, met verzending en losse kaarten, staat in " <>
      ArticleText.link("de koopgids", path) <> "."
  end

  # A tile heads with the trend, the card's one price, and prints the cheapest
  # shop offer under it; a card without a trend names the gap.
  defp tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        set: row.set,
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        price: price(row),
        note: Layouts.offer_line(row, offer_text()) || offer_text().no_offer,
        path: row.path,
        image: row.image
      }
    end)
  end

  defp price(%{price: nil}), do: offer_text().market_unknown
  defp price(%{price: price}), do: Format.price(price)

  defp offer_text do
    %{
      market_unknown: "geen Cardmarket-trend",
      no_offer: "geen aanbieding bij een winkel",
      basis_domestic: "zonder verzending",
      delivery_included: "met verzending naar Nederland",
      delivery_separate: "verzending op de kaartpagina"
    }
  end
end
