defmodule TcgCheapWeb.Articles.Netherlands.Grading do
  @moduledoc """
  Nederland: "Pokémon-kaarten laten graden: wat je op de kaartpagina ziet" — de
  kaartpagina en de hoogste prijsbanden van de kaartenlijst als check voor je
  een kaart instuurt, met wat een slab volgens TCGAL is.

  De tellingen komen bij elke render uit TcgCheap.Cards.Graded.graded/2 en
  TcgCheap.Cards.Guide.browse/3; ze tellen Engelse kaarten van winkels in
  Nederland en het buitenland samen. De pagina met gegradeerde kaarten linkt
  alleen als Graded.any?/1 waar is, want anders antwoordt die pagina 404. De
  gids zet geen tarievenlijst en geen verkoopprijzen van slabs neer; de twee
  bedragen van PSA Europe zijn met hun eigen datum en bron genoemd.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Bands, Graded, Guide}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  # What PSA Europe charges for a submission, as TCGAL reported it on
  # @facts_checked_on; the page dates the figures 6 November 2026.
  @psa_value Decimal.new("34.99")
  @psa_standard Decimal.new("49.99")

  @impl true
  def topic, do: :grading

  @impl true
  def slug, do: "pokemon-kaarten-laten-graden"

  @impl true
  def title(_data), do: "Pokémon-kaarten laten graden: wat je op de kaartpagina ziet"

  @impl true
  def description(%{graded: graded}) when graded > 0 do
    "#{Format.number(graded)} Engelse gegradeerde aanbiedingen in de kaartenlijst. Zo " <>
      "lees je de kaartpagina en wat een slab is."
  end

  def description(%{shops: 0}) do
    "De gids leest vandaag geen kaartaanbod bij winkels. Zo lees je de kaartpagina en " <>
      "wat een slab is."
  end

  def description(%{raw: 0, shops: shops}) do
    "#{Format.number(shops)} #{shop_word(shops)} in de kaartenlijst hebben vandaag geen " <>
      "Engelse ongegradeerde aanbiedingen. Zo lees je de kaartpagina voor je laat graden."
  end

  def description(%{graded: 0, raw: raw, shops: shops, top_total: 0}) do
    "#{Format.number(shops)} #{shop_word(shops)} in de kaartenlijst, #{raw_offers(raw)} " <>
      "en geen Engelse gegradeerde. Zo lees je de kaartpagina."
  end

  def description(%{graded: 0, raw: raw, shops: shops, top_total: top_total}) do
    "#{Format.number(shops)} #{shop_word(shops)} in de kaartenlijst, #{raw_offers(raw)} " <>
      "en geen Engelse gegradeerde. De hoogste banden tellen " <>
      "#{Format.number(top_total)} kaarten."
  end

  def description(_no_data) do
    "Zo lees je de kaartpagina en wat een slab is, met de hoogste prijsbanden van de " <>
      "kaartenlijst."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    market = region.market
    graded = Graded.graded(market, limit: 1)
    top = top_bands(market)

    %{
      today: graded.on,
      graded: graded.graded,
      raw: graded.raw,
      shops: graded.raw_shops,
      top: top,
      top_total: top |> Enum.map(& &1.count) |> Enum.sum(),
      top_from: top |> List.first() |> then(&(&1 && &1.from)),
      graded_path: if(Graded.any?(market), do: Paths.page_path(region, :graded_cards), else: nil),
      cards_path: Paths.page_path(region, :cards),
      card_value_path: Paths.page_path(region, :card_value),
      facts_checked_on: @facts_checked_on
    }
  end

  # The bands from € 50 up, chosen by their edge rather than by their position.
  defp top_bands(market) do
    fifty = Decimal.new("50")

    market
    |> Bands.all()
    |> Enum.with_index()
    |> Enum.filter(fn {{from, _to}, _index} -> Decimal.compare(from, fifty) != :lt end)
    |> Enum.map(fn {band, index} ->
      {_cards, _more, count} =
        Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

      %{
        from: elem(band, 0),
        label: label(band),
        path: Paths.cards_in_band(index),
        count: count
      }
    end)
  end

  defp label({from, nil}), do: "vanaf " <> Format.band_price(from)

  defp label({from, to}) do
    if Decimal.equal?(from, Decimal.new("0")),
      do: "onder " <> Format.band_price(to),
      else: Format.band_range(from, to)
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Eerst de kaartpagina"},
      {:p, page_text(data)},
      top_blocks(data),
      {:h2, "Wat een slab is"},
      {:p, slab_text()},
      {:h2, "Wat de gids niet heeft"},
      {:p, not_have_text()},
      {:p, graded_page_text(data)},
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{graded: 0, raw: 0, shops: 0}) do
    "De gids leest vandaag geen kaartaanbod bij winkels, dus over graden kunnen we je " <>
      "niets zeggen. Zoek een kaart op in de kaartenlijst en lees de kaartpagina."
  end

  defp lead(%{graded: 0, raw: 0, shops: shops, top_total: total, top_from: from}) do
    "#{Format.number(shops)} #{shop_word(shops)} in de kaartenlijst " <>
      "#{have_verb(shops)} vandaag geen Engelse ongegradeerde of gegradeerde " <>
      "aanbiedingen." <> top_sentence(total, from) <> last_sentence()
  end

  defp lead(%{graded: graded, raw: raw, shops: shops, top_total: total, top_from: from}) do
    counts = raw_counts(raw, shops) <> graded_tail(graded)

    counts <> top_sentence(total, from) <> last_sentence()
  end

  defp raw_counts(0, _shops) do
    "In de kaartenlijst staan vandaag geen Engelse ongegradeerde aanbiedingen"
  end

  defp raw_counts(raw, shops) do
    "In de kaartenlijst staan vandaag #{raw_offers(raw)} van #{Format.number(shops)} " <>
      "#{shop_word(shops)} in Nederland en het buitenland samen"
  end

  defp graded_tail(0), do: ", en geen Engelse gegradeerde."
  defp graded_tail(graded), do: ", en #{graded_offers(graded)} in het Engels."

  defp shop_word(1), do: "winkel"
  defp shop_word(_shops), do: "winkels"

  defp have_verb(1), do: "heeft"
  defp have_verb(_shops), do: "hebben"

  defp graded_offers(0), do: "geen gegradeerde aanbiedingen"
  defp graded_offers(1), do: "één gegradeerde aanbieding"
  defp graded_offers(count), do: "#{Format.number(count)} gegradeerde aanbiedingen"

  defp raw_offers(0), do: "geen ongegradeerde aanbiedingen"
  defp raw_offers(1), do: "één ongegradeerde aanbieding"
  defp raw_offers(count), do: "#{Format.number(count)} ongegradeerde aanbiedingen"

  defp top_sentence(0, _from), do: ""

  defp top_sentence(total, from) do
    " De kaartenlijst telt #{Format.number(total)} kaarten in de banden vanaf " <>
      "#{Format.price(from)}."
  end

  defp last_sentence do
    " Op de kaartpagina zie je per kaart de trend, de winkelprijzen en een oordeel."
  end

  defp page_text(%{cards_path: cards_path, card_value_path: card_value_path}) do
    "Open de kaart in de " <>
      link_or_text("kaartenlijst", cards_path) <>
      ". De kaartpagina noemt de Cardmarket-trend zonder verzending, voor alle talen en " <>
      "kaartstaten, en daaronder Aanbod van winkels: per winkel de prijs zonder " <>
      "verzending en de verzending van die winkel ernaast. Een oordeel zegt of de " <>
      "goedkoopste aanbieding een goede, normale of dure prijs is. Hoe je die waarde " <>
      "leest, staat op de pagina over " <>
      link_or_text("wat oude kaarten waard zijn", card_value_path) <>
      "; wat een slab toevoegt, rekent de kaartpagina niet voor je uit."
  end

  defp top_blocks(data) do
    case top_section(data) do
      [] -> []
      section -> [{:h2, "De hoogste prijsbanden"} | section]
    end
  end

  defp top_section(%{top: []}), do: []

  defp top_section(%{top_total: 0}) do
    [
      {:p,
       "De kaartenlijst groepeert kaarten met een Cardmarket-trend in prijsbanden; in " <>
         "de hoogste banden staat vandaag geen kaart."}
    ]
  end

  defp top_section(%{top: top, top_total: total, top_from: from}) do
    rows = Enum.reject(top, &(&1.count == 0))

    [
      {:p,
       "De kaartenlijst groepeert kaarten met een Cardmarket-trend in prijsbanden. " <>
         "In de banden vanaf #{Format.price(from)} staan samen #{Format.number(total)} " <>
         "kaarten."},
      {:table, ["Prijsband", "Kaarten"],
       Enum.map(rows, fn row ->
         [ArticleText.link(row.label, row.path), Format.number(row.count)]
       end)}
    ]
  end

  # Three sentences, each from the TCGAL page read on @facts_checked_on.
  defp slab_text do
    "Volgens TCGAL (gelezen op #{Format.date(@facts_checked_on)}) beoordeelt PSA de " <>
      "echtheid en de conditie en geeft het een cijfer van 1 tot en met 10; de kaart " <>
      "komt in een doorzichtige, verzegelde houder. Die pagina behandelt centrering, " <>
      "hoeken, randen en oppervlak. Voor een inzending noemt TCGAL een sleeve en een " <>
      "halfstijve Card Saver."
  end

  defp not_have_text do
    "De gids zet geen tarievenlijst en geen verkoopprijzen van gegradeerde kaarten " <>
      "neer, en volgt geen veilingen van slabs. Volgens TCGAL (gelezen op " <>
      "#{Format.date(@facts_checked_on)}) vermeldde PSA Europe op 6 november 2026 voor " <>
      "grading in Frankfurt #{Format.price(@psa_value)} per kaart voor Value (tot " <>
      "€ 450 verzekerde waarde) en #{Format.price(@psa_standard)} voor Standard (tot " <>
      "€ 900); de verzendkosten van de zending komen erbij."
  end

  defp graded_page_text(%{graded_path: nil}) do
    "Vandaag staan er geen Engelse gegradeerde aanbiedingen bij de winkels in de " <>
      "lijst, dus de pagina Gegradeerde Pokémon-kaarten in winkels is er niet."
  end

  defp graded_page_text(%{graded_path: path, graded: graded}) do
    "De " <>
      ArticleText.link("pagina Gegradeerde Pokémon-kaarten in winkels", path) <>
      " opent de #{Format.number(graded)} Engelse gegradeerde aanbiedingen, de duurste " <>
      "eerst; dat zijn vraagprijzen van winkels, geen taxatie."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "De tarieven van PSA staan op de pagina van TCGAL, die we op " <>
      Format.date(date) <>
      " lazen; de telling van gegradeerde en ongegradeerde aanbiedingen komt uit de " <>
      "gids van dezelfde dag."
  end

  defp sources do
    {:sources,
     [
       {"TCGAL: wat is PSA grading en wat kost het",
        "https://tcgal.nl/pokemon-informatie/pokemon-kaarten-graden/wat-is-psa-grading"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
