defmodule TcgCheapWeb.Articles.Netherlands.SecondHand do
  @moduledoc """
  Nederland: "Tweedehands Pokémon-kaarten kopen zonder spijt" — eerst de kaart
  opzoeken op de kaartpagina, hem desnoods scannen, en pas dan betalen. De
  gids leest geen vraagprijzen op marktplaatsen; wat je van een particulier
  koopt, staat hier dus niet als prijs.

  De uitleg van de kaartpagina volgt wat single_live.ex en de Nederlandse
  methode-tekst daarvan schrijven. De regels over particuliere verkopers komen
  van Your Europe en zijn op één dag gelezen, met die datum in de notitie.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  @impl true
  def topic, do: :second_hand

  @impl true
  def slug, do: "tweedehands-pokemon-kaarten"

  @impl true
  def title(_data), do: "Tweedehands Pokémon-kaarten kopen zonder spijt"

  @impl true
  def description(_data) do
    "Zoek de kaart op: trend, winkelprijzen en oordeel op de kaartpagina, en scan hem " <>
      "met je camera. De gids heeft geen vraagprijzen van marktplaatsen."
  end

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      cards_path: Paths.page_path(region, :cards),
      card_value_path: Paths.page_path(region, :card_value),
      scanner_path: Paths.page_path(region, :scanner),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:h2, "Eerst de kaart opzoeken"},
      {:p, lookup_text(data)},
      {:h2, "Zo lees je de kaartpagina"},
      {:p, trend_text()},
      {:p, offers_text()},
      {:p, verdict_text()},
      {:p, history_text()},
      scanner_section(data),
      {:h2, "Wat de gids niet heeft"},
      {:p, not_have_text()},
      {:h2, "Van een particulier"},
      {:p, private_text()},
      {:h2, "Bij een winkel"},
      {:p, shop_text()},
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead do
    "Zoek de kaart eerst op: de kaartpagina noemt de Cardmarket-trend zonder " <>
      "verzending, de aanbiedingen van winkels met hun verzending en een oordeel. De " <>
      "gids leest geen vraagprijzen op marktplaatsen, dus een tweedehands prijs moet je " <>
      "zelf naast die cijfers leggen."
  end

  defp lookup_text(%{cards_path: cards_path}) do
    "Open de " <>
      link_or_text("kaartenlijst", cards_path) <>
      " en zoek de kaart op zijn Engelse naam. Weet je de naam niet, dan scant de " <>
      "scanner het beeld op de voorkant. De kaartpagina is dezelfde pagina die je " <>
      "gebruikt bij een winkel, dus je vergelijkt een tweedehands aanbod met precies " <>
      "de cijfers die de gids zelf gebruikt."
  end

  defp trend_text do
    "Bovenaan staat de Cardmarket-trend, zonder verzending, voor alle talen en " <>
      "kaartstaten. Dat is geen verkoopprijs: het is het bedrag waarmee de pagina " <>
      "winkelprijzen vergelijkt."
  end

  defp offers_text do
    "Daaronder staat Aanbod van winkels: per winkel de prijs van de kaart en de " <>
      "verzending ernaast. Prijzen van Nederlandse winkels zijn zonder verzending, die " <>
      "van buitenlandse winkels inclusief verzending naar Nederland. Zo zie je wat de " <>
      "kaart bij een winkel kost voordat je met een particulier onderhandelt."
  end

  defp verdict_text do
    "De pagina geeft ook een oordeel. Een goede prijs ligt minstens 5% onder de " <>
      "Cardmarket-prijs met verzending en onder de prijs zonder verzending, normaal is " <>
      "hooguit 10% boven de prijs met verzending, hoger is duur. Zonder " <>
      "Cardmarket-prijs staat er Geen Cardmarket-prijs; dan heb je alleen de " <>
      "winkelprijzen om op te varen."
  end

  defp history_text do
    "Onder Cardmarket-prijsgeschiedenis zie je de laatste 90 dagen, maar alleen de " <>
      "dagen dat we de prijs hebben opgeslagen. Met minder dan zeven dagen staat er " <>
      "een zin in plaats van de grafiek; vanaf zeven dagen tekent de pagina de grafiek."
  end

  defp scanner_section(%{scanner_path: nil}), do: []

  defp scanner_section(%{scanner_path: path}) do
    [
      {:h2, "Scannen"},
      {:p,
       "Op de " <>
         ArticleText.link("scannerpagina", path) <>
         " zet je de camera aan of kies je een foto van de kaart. Herkent de scanner " <>
         "hem, dan verschijnt de kaart met de prijs. Is de kaart in een andere taal, dan " <>
         "zegt de scanner dat de prijzen voor de Engelse editie gelden."}
    ]
  end

  defp not_have_text do
    "De gids leest geen vraagprijzen op marktplaatsen en beoordeelt geen verkopers. Wat " <>
      "een particulier voor een kaart vraagt, staat hier dus niet; je ziet alleen de " <>
      "trend, de winkelprijzen en het oordeel van de kaartpagina."
  end

  defp private_text do
    "Your Europe zegt: goederen die van een particulier worden gekocht, vallen niet " <>
      "onder het herroepingsrecht. Let dus op de status van de verkoper, professioneel " <>
      "of particulier, als je op een online marktplaats koopt."
  end

  defp shop_text do
    "Koop je online bij een winkel in de EU, dan mag je de koop binnen 14 dagen na " <>
      "levering zonder opgave van redenen ongedaan maken; de verzend- en " <>
      "verpakkingskosten van de retour betaal je zelf, tenzij de winkel die kosten op " <>
      "zich neemt."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "De regels over retourneren en particuliere verkopers zijn op " <>
      Format.date(date) <> " gelezen bij Your Europe."
  end

  defp sources do
    {:sources,
     [
       {"Your Europe: retour en herroepingsrecht",
        "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_nl.htm"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
