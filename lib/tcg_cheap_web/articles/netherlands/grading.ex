defmodule TcgCheapWeb.Articles.Netherlands.Grading do
  @moduledoc """
  Nederland: "Pokémon-kaarten laten graden: wat het kost" — wat een slab is, wat
  PSA Europe per kaart rekent en wat je checkt voor je een kaart instuurt.

  Het slab, de cijferschaal en de tarieven komen van TCGAL's pagina over PSA
  grading, gelezen op @facts_checked_on en gelinkt in "Bronnen". De bedragen zijn
  PSA Europe's prijzen van 6 november 2026 in euro, zonder de verzending van de
  zending. De pagina prijst geen slab: de kaartenlijst prijst alleen ruwe
  kaarten, dus of graden loont hangt af van een verschil dat deze pagina niet
  kan laten zien.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]
  @psa_prices_on ~D[2026-11-06]

  # What PSA Europe asked for a submission, as TCGAL reported it: the fee per
  # card and the highest insured value of a card in that tier.
  @value_fee Decimal.new("34.99")
  @value_limit 450
  @standard_fee Decimal.new("49.99")
  @standard_limit 900

  @description "Wat een slab is, wat PSA Europe per kaart rekent en wat je checkt " <>
                 "voor je een kaart laat graden."

  @impl true
  def topic, do: :grading

  @impl true
  def slug, do: "pokemon-kaarten-laten-graden"

  @impl true
  def title(_data), do: "Pokémon-kaarten laten graden: wat het kost"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{cards_path: Paths.page_path(region, :cards)}
  end

  # The home page's cover: the slab this page explains, drawn as the page draws
  # it, without the callouts.
  @impl true
  def cover(_data) do
    %{schematic: %{kind: :slab, description: slab_diagram().description}}
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:h2, "Wat een slab is"},
      {:diagram, slab_diagram()},
      {:h2, "Wat graden kost"},
      {:table, fee_header(), fee_rows()},
      {:note, fee_note()},
      {:h2, "Voor je een kaart instuurt"},
      {:list, checks()},
      {:p, where_to_check(data)},
      {:h2, "Bronnen"},
      sources()
    ]
  end

  # The answer opens with what grading costs - the page's question - and then
  # names the one thing the guide cannot show: the gap between a raw card and
  # its slab.
  defp lead do
    "PSA Europe vroeg op " <>
      Format.date(@psa_prices_on) <>
      " " <>
      Format.price(@value_fee) <>
      " (Value) of " <>
      Format.price(@standard_fee) <>
      " (Standard) per kaart, zonder verzendkosten; daarvoor " <>
      "beoordeelt het echtheid en conditie en sluit de kaart in een doorzichtige, " <>
      "verzegelde houder. Of graden loont, hangt af van het verschil tussen de " <>
      "niet-gegradeerde kaart en de slab, en dat verschil kent deze gids niet: de " <>
      "kaartenlijst toont alleen prijzen van niet-gegradeerde kaarten."
  end

  # The drawing's spots, in its own order: the label, the card, the seal at the
  # foot and the holder around it.
  defp slab_diagram do
    %{
      kind: :slab,
      marks: [{24, 57, 78, 57}, {276, 190, 150, 180}, {276, 344, 200, 342}, {24, 280, 66, 280}],
      title: "Opbouw van een slab",
      description:
        "Tekening van een slab: etiket met cijfer, kaart, verzegelde rand en " <>
          "doorzichtige houder.",
      callouts: [
        "Het etiket noemt de kaart en het cijfer van 1 tot 10.",
        "De kaart zelf, zichtbaar door het plastic.",
        "De verzegelde rand onderaan.",
        "De doorzichtige houder eromheen."
      ]
    }
  end

  defp fee_header, do: ["Dienst", "Prijs per kaart", "Verzekerde waarde"]

  defp fee_rows do
    [
      ["Value", Format.price(@value_fee), Format.whole_price(@value_limit)],
      ["Standard", Format.price(@standard_fee), Format.whole_price(@standard_limit)]
    ]
  end

  # The figures are PSA Europe's own, read on our day: they are not the guide's
  # prices, and the shipment's postage is not in them. The lead names their day,
  # so the note gives only how they were read.
  defp fee_note do
    "De bedragen zijn per kaart, in euro's; de verzendkosten van de zending " <>
      "komen erbij. Gelezen op " <> Format.date(@facts_checked_on) <> "."
  end

  defp checks do
    [
      "Past de kaart binnen de verzekerde waarde van het niveau?",
      "Is de conditie goed genoeg? Een kras verlaagt het cijfer en de prijs."
    ]
  end

  defp where_to_check(data) do
    "Zoek de kaart eerst op in de " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      ": de kaartpagina noemt de Cardmarket-prijs en per winkel de prijs."
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label

  defp sources do
    {:sources,
     [
       {"TCGAL: wat is PSA grading en wat kost het",
        "https://tcgal.nl/pokemon-informatie/pokemon-kaarten-graden/wat-is-psa-grading"}
     ]}
  end
end
