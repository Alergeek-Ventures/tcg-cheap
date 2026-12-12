defmodule TcgCheapWeb.Articles.Netherlands.WhereToBuy do
  @moduledoc """
  Nederland: "Waar kun je Pokémon-kaarten kopen in Nederland?" — een gids naar
  de winkelpagina: welke Nederlandse winkels vandaag voorraad hebben, sealed
  of losse kaarten, wat de pagina per winkel aan verzending en sets laat zien,
  en welke winkels in het buitenland naar Nederland leveren.

  De aantallen en namen komen bij elke render uit
  ShopDirectory.directory/1 en dragen de dag van die read. Wat Intertoys op
  zijn eigen pagina zette en wat Your Europe over retourneren en particuliere
  verkopers zegt, is op één dag gelezen en heeft een eigen datum in de notitie.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  # The shelf price Intertoys showed for the newest Elite Trainer Box, with
  # the notice that it cannot be ordered online. Read on @facts_checked_on.
  @intertoys_etb Decimal.new("79.99")

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "waar-pokemon-kaarten-kopen"

  @impl true
  def title(_data), do: "Waar kun je Pokémon-kaarten kopen in Nederland?"

  @impl true
  def description(%{shops: 0}) do
    "De gids heeft vandaag geen Nederlandse winkel in de lijst. Bekijk de winkelpagina " <>
      "met verzendkosten en gratis drempels."
  end

  def description(%{stocked_count: 0, shops: shops}) do
    "Geen van de #{Format.number(shops)} Nederlandse winkels in onze lijst heeft vandaag " <>
      "voorraad. Bekijk de winkelpagina met verzendkosten en gratis drempels."
  end

  def description(%{stocked_count: 1, shops: 1}) do
    "De Nederlandse winkel in onze lijst heeft vandaag voorraad. Bekijk de winkelpagina " <>
      "met verzendkosten en gratis drempels."
  end

  def description(%{stocked_count: count, shops: shops}) when count == shops do
    "Alle #{Format.number(shops)} Nederlandse winkels in onze lijst hebben vandaag " <>
      "voorraad. Bekijk de winkelpagina met verzendkosten en gratis drempels."
  end

  def description(%{stocked_count: 1, shops: shops}) do
    "Eén van de #{Format.number(shops)} Nederlandse winkels in onze lijst heeft vandaag " <>
      "voorraad. Bekijk de winkelpagina met verzendkosten en gratis drempels."
  end

  def description(%{stocked_count: count, shops: shops}) do
    "#{Format.number(count)} van de #{Format.number(shops)} Nederlandse winkels in onze " <>
      "lijst hebben vandaag voorraad. Bekijk de winkelpagina met verzendkosten en " <>
      "gratis drempels."
  end

  def description(_no_data) do
    "Waar je Pokémon-kaarten koopt: de Nederlandse winkels in onze lijst, hun " <>
      "verzendkosten en de sets die ze op voorraad hebben."
  end

  # The counts carry the day of the read; the hand-checked facts have their
  # own date in the note.
  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)
    shops = directory.shops
    stocked = Enum.filter(shops, &has_stock?/1)
    sealed = Enum.filter(stocked, &(&1.sealed.in_stock > 0))
    singles = Enum.filter(stocked, &(&1.singles.in_stock > 0))

    abroad_stocked =
      Enum.filter(directory.abroad, &(&1.sealed.in_stock > 0 or &1.singles.in_stock > 0))

    %{
      today: directory.on,
      shops: length(shops),
      stocked_count: length(stocked),
      rest_count: length(shops) - length(stocked),
      sealed: Enum.map(sealed, & &1.name),
      singles: Enum.map(singles, & &1.name),
      abroad: length(directory.abroad),
      abroad_stocked: length(abroad_stocked),
      cheapest_abroad: cheapest_abroad(abroad_stocked),
      shops_path: Paths.page_path(region, :shops),
      second_hand_path: Paths.page_path(region, {:article, :second_hand}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The shops page's own split: a shop is in its stock table when it has a
  # sealed product or a single in stock; the rest wait under "Overige winkels".
  defp has_stock?(shop), do: shop.sealed.in_stock > 0 or shop.singles.in_stock > 0

  defp cheapest_abroad([]), do: nil

  defp cheapest_abroad(rows) do
    rows
    |> Enum.filter(&(&1.delivery != nil))
    |> Enum.min_by(&Decimal.to_float(&1.delivery.shipping_from), fn -> nil end)
    |> case do
      nil ->
        nil

      shop ->
        %{
          name: shop.name,
          ship: Format.ships_from(shop.key),
          price: shop.delivery.shipping_from,
          free: shop.delivery.free_shipping_from
        }
    end
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      shops_section(data),
      abroad_section(data),
      {:h2, "Intertoys"},
      {:p, intertoys_text()},
      second_hand_section(data),
      {:h2, "Terugsturen"},
      {:p, return_text()},
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{shops: 0, shops_path: path}) do
    "We kennen vandaag geen Nederlandse winkels in de lijst. Op de " <>
      link_or_text("winkelpagina", path) <> " staat wat er wel is."
  end

  defp lead(%{stocked_count: 0} = data) do
    "Vandaag heeft geen van de #{Format.number(data.shops)} Nederlandse winkels in onze " <>
      "lijst voorraad, sealed of los. De " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " zet ze onder Overige winkels, met per groep de laatste controle."
  end

  defp lead(%{stocked_count: 1, shops: 1} = data) do
    "Vandaag heeft de Nederlandse winkel in onze lijst voorraad: " <>
      stocked_part(data) <> "."
  end

  defp lead(%{stocked_count: count, shops: shops} = data) when count == shops do
    "Vandaag hebben alle #{Format.number(shops)} Nederlandse winkels in onze lijst " <>
      "voorraad: " <> stocked_part(data) <> "."
  end

  defp lead(%{stocked_count: 1} = data) do
    "Vandaag heeft één van de #{Format.number(data.shops)} Nederlandse winkels in onze " <>
      "lijst voorraad: " <>
      stocked_part(data) <>
      ". De andere " <>
      Format.number(data.rest_count) <>
      " staan op de " <>
      link_or_text("winkelpagina", data.shops_path) <> " onder Overige winkels."
  end

  defp lead(data) do
    "Vandaag hebben #{Format.number(data.stocked_count)} van de " <>
      Format.number(data.shops) <>
      " Nederlandse winkels in onze lijst voorraad: " <>
      stocked_part(data) <>
      ". De andere " <>
      Format.number(data.rest_count) <>
      " staan op de " <>
      link_or_text("winkelpagina", data.shops_path) <>
      " onder Overige winkels."
  end

  # What each stocked shop has, sealed and singles named apart, capped.
  defp stocked_part(%{sealed: sealed, singles: singles}) do
    [sealed_part(sealed), singles_part(singles)]
    |> Enum.reject(&is_nil/1)
    |> join_parts()
  end

  defp sealed_part([]), do: nil
  defp sealed_part(names), do: names_with_cap(names) <> " met sealed producten"

  defp singles_part([]), do: nil
  defp singles_part(names), do: names_with_cap(names) <> " met losse kaarten"

  defp join_parts([only]), do: only
  defp join_parts([first, second]), do: first <> " en " <> second

  defp names_with_cap(names) when length(names) <= 3, do: join_names(names)

  defp names_with_cap(names) do
    {shown, rest} = Enum.split(names, 3)
    join_names(shown) <> " en #{Format.number(length(rest))} andere"
  end

  defp join_names([only]), do: only

  defp join_names(names) do
    [last | rest] = Enum.reverse(names)
    rest |> Enum.reverse() |> Enum.join(", ") |> then(&(&1 <> " en " <> last))
  end

  defp shops_section(%{shops: 0}), do: []

  defp shops_section(data) do
    [
      {:h2, "De winkelpagina"},
      {:p,
       "De " <>
         link_or_text("winkelpagina", data.shops_path) <>
         " is de volledige lijst: de Nederlandse winkels met hun voorraad, " <>
         "verzendkosten en de drempel waarboven verzending gratis is, plus de winkels " <>
         "in het buitenland die naar Nederland leveren."},
      {:p,
       "Onder Sets in de winkels staat per set de booster: bij een Nederlandse winkel " <>
         "zonder verzending, uit het buitenland met verzending, in voorverkoop of " <>
         "laatst gezien."},
      {:p,
       "Prijzen en voorraad controleren we één keer per dag op de sites van de winkels. " <>
         "De leveringsvoorwaarden noteren we met de hand, dus ze kunnen verouderd zijn."}
    ]
  end

  defp abroad_section(%{abroad: 0}), do: []

  defp abroad_section(%{abroad: abroad, abroad_stocked: 0}) do
    [
      {:h2, "Buitenland"},
      {:p,
       "Naast de Nederlandse winkels leveren #{Format.number(abroad)} winkels uit het " <>
         "buitenland aan Nederland. Vandaag heeft geen van hen iets op voorraad dat we " <>
         "kunnen prijzen."}
    ]
  end

  defp abroad_section(%{abroad: abroad, abroad_stocked: stocked, cheapest_abroad: nil}) do
    [
      {:h2, "Buitenland"},
      {:p,
       "Naast de Nederlandse winkels leveren #{Format.number(abroad)} winkels uit het " <>
         "buitenland aan Nederland; #{Format.number(stocked)} daarvan hebben iets op " <>
         "voorraad. Geen van hen noemt een verzendbedrag dat we kunnen tonen."}
    ]
  end

  defp abroad_section(%{abroad: abroad, abroad_stocked: stocked, cheapest_abroad: cheapest}) do
    [
      {:h2, "Buitenland"},
      {:p,
       "Naast de Nederlandse winkels leveren #{Format.number(abroad)} winkels uit het " <>
         "buitenland aan Nederland; #{Format.number(stocked)} daarvan hebben iets op " <>
         "voorraad. De laagste verzendkosten naar Nederland beginnen bij " <>
         "#{Format.price(cheapest.price)} bij #{cheapest.name}#{ship_part(cheapest)}" <>
         free_from(cheapest) <> "."}
    ]
  end

  defp ship_part(%{ship: nil}), do: ""
  defp ship_part(%{ship: ship}), do: ", " <> ship

  defp free_from(%{free: %Decimal{} = free}),
    do: ", en vanaf #{Format.price(free)} is die verzending gratis"

  defp free_from(_unknown), do: ""

  defp intertoys_text do
    "Op #{Format.date(@facts_checked_on)} stond de Delta Reign Elite Trainer Box bij " <>
      "Intertoys voor #{Format.price(@intertoys_etb)}, met de melding dat het product " <>
      "online niet beschikbaar is om te bestellen."
  end

  defp second_hand_section(data) do
    [
      {:h2, "Tweedehands"},
      {:p,
       "Your Europe zegt: goederen die van een particulier worden gekocht, vallen niet " <>
         "onder het herroepingsrecht. Let dus op de status van de verkoper, " <>
         "professioneel of particulier, als je op een online marktplaats koopt. Wat je " <>
         "op de kaartpagina nakijkt voor je een tweedehands kaart koopt, staat op de " <>
         "pagina over " <>
         link_or_text("tweedehands kaarten", data.second_hand_path) <> "."}
    ]
  end

  defp return_text do
    "Koop je online bij een winkel in de EU, dan mag je de koop binnen 14 dagen na " <>
      "levering zonder opgave van redenen ongedaan maken. De verzend- en " <>
      "verpakkingskosten van de retour betaal je zelf, tenzij de winkel die kosten op " <>
      "zich neemt."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "De gegevens over Intertoys en het retourrecht zijn op " <>
      Format.date(date) <> " gelezen."
  end

  defp sources do
    {:sources,
     [
       {"Intertoys: Delta Reign Elite Trainer Box",
        "https://www.intertoys.nl/pokemon-tcg-mega-evolution-delta-reign-elite-trainer-box"},
       {"Your Europe: retour en herroepingsrecht",
        "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_nl.htm"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
