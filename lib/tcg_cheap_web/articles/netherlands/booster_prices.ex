defmodule TcgCheapWeb.Articles.Netherlands.BoosterPrices do
  @moduledoc """
  Nederland: "Wat is een eerlijke prijs voor een Pokémon-booster?" — de losse
  boosters per set, met de prijs bij een Nederlandse winkel zonder verzending
  en de prijs uit het buitenland met verzending naar Nederland, plus de
  verpakkingen van de nieuwste set.

  Elke prijs, winkel en telling komt bij elke render uit
  `TcgCheap.Sealed.BoosterGuide.guide/1`. Een Nederlandse winkelprijs is de
  artikelprijs zonder verzending; een prijs uit het buitenland is met
  verzending naar Nederland. De twee bases staan in aparte kolommen en aparte
  tabellen, zodat geen enkele per-booster-vergelijking ze mengt.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "eerlijke-prijs-pokemon-booster"

  @impl true
  def title(_data), do: "Wat is een eerlijke prijs voor een Pokémon-booster?"

  @impl true
  def description(%{cheapest_domestic: %{price: price, shop: shop}}) do
    "De goedkoopste losse booster kost vandaag #{Format.price(price)} bij " <>
      "#{Shops.name(shop)}, zonder verzending. Bekijk de prijs per set en per verpakking."
  end

  def description(%{cheapest_abroad: %{price: price, shop: shop}}) do
    "Alleen buitenlandse winkels hebben vandaag losse boosters; met verzending " <>
      "vanaf #{Format.price(price)} (#{Shops.name(shop)}). Bekijk de prijs per set."
  end

  def description(_no_offers) do
    "Vandaag heeft geen winkel die we volgen een losse booster op voorraad. " <>
      "Bekijk de prijs per set en per verpakking."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)

    %{
      today: page.today,
      cheapest_domestic: page.cheapest_domestic,
      cheapest_abroad: page.cheapest_abroad,
      rows: rows(region, page.boosters),
      packaging: packaging(region, page.latest),
      products_path: Paths.page_path(region, :products),
      sets_path: sets_path(region)
    }
  end

  # One loose booster per set, with both bases kept apart.
  defp rows(region, summaries) do
    summaries
    |> Enum.map(fn summary ->
      %{
        name: summary.product.name,
        path: Paths.page_path(region, {:product, summary.product.slug}),
        domestic: summary.domestic,
        abroad: summary.abroad
      }
    end)
    |> Enum.filter(&(&1.domestic || &1.abroad))
  end

  defp sets_path(region) do
    case Paths.page_path(region, :shops) do
      nil -> nil
      path -> path <> "#sety"
    end
  end

  # The newest set's packaging, split by the basis of its price.
  defp packaging(region, %{set: set, products: products}) do
    rows =
      products
      |> Enum.map(&pack_row(region, &1))
      |> Enum.filter(&(&1.domestic || &1.abroad))

    %{
      set: set,
      domestic: Enum.filter(rows, & &1.domestic),
      abroad: Enum.filter(rows, & &1.abroad)
    }
  end

  defp packaging(_region, _no_latest), do: %{set: nil, domestic: [], abroad: []}

  defp pack_row(region, product) do
    %{
      name: product.product.name,
      path: Paths.page_path(region, {:product, product.product.slug}),
      domestic: product.domestic,
      abroad: product.abroad,
      per_pack: per_pack(product)
    }
  end

  # A per-booster figure is printed only when the offer that produced it is the
  # domestic one, so every figure in the domestic table is on the same basis.
  defp per_pack(%{
         domestic: %{shop: shop},
         cheapest: %{shop: shop},
         cheapest_per_pack: %Decimal{} = value
       }),
       do: value

  defp per_pack(_product), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      rows_section(data),
      packaging_section(data),
      prices_section(data)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{
         cheapest_domestic: %{price: price, shop: shop, product: product},
         cheapest_abroad: abroad
       }) do
    "De goedkoopste losse booster bij een Nederlandse winkel is de #{product.name}: " <>
      "#{Format.price(price)} bij #{Shops.name(shop)}, zonder verzending." <>
      abroad_sentence(abroad)
  end

  defp lead(%{
         cheapest_domestic: nil,
         cheapest_abroad: %{price: price, shop: shop, product: product}
       }) do
    "Vandaag heeft geen Nederlandse winkel die we volgen een losse booster op " <>
      "voorraad. Alleen winkels in het buitenland hebben ze: de #{product.name} kost " <>
      "#{Format.price(price)} bij #{Shops.name(shop)}#{origin(shop)}, met verzending naar " <>
      "Nederland."
  end

  defp lead(_no_offers) do
    "Vandaag heeft geen enkele winkel die we volgen een losse booster op voorraad. " <>
      "Zodra er weer voorraad is, staat de prijs hier."
  end

  defp abroad_sentence(nil), do: ""

  defp abroad_sentence(%{price: price, shop: shop}) do
    " Uit het buitenland met verzending naar Nederland: #{Format.price(price)} bij " <>
      "#{Shops.name(shop)}#{origin(shop)}."
  end

  defp origin(shop) do
    case Format.ships_from(shop) do
      nil -> ""
      phrase -> " " <> phrase
    end
  end

  defp rows_section(%{rows: []}), do: []

  defp rows_section(%{rows: rows}) do
    [
      {:h2, "Wat een losse booster per set kost"},
      {:p,
       "Per set de laagste prijs bij een Nederlandse winkel zonder verzending, en de " <>
         "laagste prijs uit het buitenland met verzending naar Nederland."},
      {:table, ["Set", "Nederland, zonder verzending", "Buitenland, met verzending"],
       Enum.map(rows, &row_cells/1)},
      {:note,
       "Een Nederlandse prijs is de artikelprijs zonder verzending; een buitenlandse " <>
         "prijs is met verzending naar Nederland."}
    ]
  end

  defp row_cells(row) do
    [label(row.name, row.path), domestic_cell(row.domestic), abroad_cell(row.abroad)]
  end

  defp domestic_cell(nil), do: "geen aanbod"
  defp domestic_cell(%{price: price}), do: Format.price(price)

  defp abroad_cell(nil), do: "geen aanbod"

  defp abroad_cell(%{price: price, shop: shop}) do
    Format.price(price) <> " (" <> Shops.name(shop) <> country_suffix(shop) <> ")"
  end

  defp country_suffix(shop) do
    case Format.ships_from(shop) do
      nil -> ""
      "uit " <> country -> ", " <> country
      other -> ", " <> other
    end
  end

  defp packaging_section(%{packaging: %{domestic: [], abroad: []}}), do: []

  defp packaging_section(%{packaging: packaging}) do
    [
      {:h2, "Wat de verpakkingen van de nieuwste set kosten"},
      latest_sentence(packaging.set),
      domestic_packaging(packaging.domestic),
      abroad_packaging(packaging.abroad),
      sleeved_note(packaging.domestic ++ packaging.abroad)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp latest_sentence(nil), do: nil

  defp latest_sentence(set) do
    {:p, "Van de nieuwste set, #{set}, staan vandaag deze verpakkingen op voorraad."}
  end

  defp domestic_packaging([]), do: []

  defp domestic_packaging(rows) do
    with_per_pack = Enum.any?(rows, &(&1.per_pack != nil))

    [
      {:p, "**Bij Nederlandse winkels, zonder verzending**"},
      {:table, domestic_header(with_per_pack), Enum.map(rows, &domestic_row(&1, with_per_pack))},
      pack_note(rows, with_per_pack)
    ]
  end

  defp domestic_header(true),
    do: ["Verpakking", "Winkel (Nederland)", "Prijs", "Per booster"]

  defp domestic_header(false), do: ["Verpakking", "Winkel (Nederland)", "Prijs"]

  defp domestic_row(row, with_per_pack) do
    cells = [
      label(row.name, row.path),
      row.domestic.shop |> Shops.name(),
      Format.price(row.domestic.price)
    ]

    if with_per_pack, do: cells ++ [per_pack_cell(row.per_pack)], else: cells
  end

  defp abroad_packaging([]), do: []

  defp abroad_packaging(rows) do
    [
      {:p, "**Uit het buitenland, met verzending naar Nederland**"},
      {:table, ["Verpakking", "Winkel en land", "Prijs"],
       Enum.map(rows, fn row ->
         [
           label(row.name, row.path),
           Shops.name(row.abroad.shop) <> country_suffix(row.abroad.shop),
           Format.price(row.abroad.price)
         ]
       end)}
    ]
  end

  # "Sleeved Booster" is the product's own name; the note says once what it is.
  defp sleeved_note(rows) do
    if Enum.any?(rows, &String.contains?(&1.name, "Sleeved Booster")) do
      {:note, "Een Sleeved Booster is één booster in een kartonnen sleeve."}
    end
  end

  defp per_pack_cell(%Decimal{} = value), do: Format.price(value)
  defp per_pack_cell(_unknown), do: "—"

  defp pack_note(_rows, false), do: nil

  defp pack_note(rows, true) do
    if Enum.any?(rows, &is_nil(&1.per_pack)) do
      {:p,
       "Een prijs per booster staat er alleen als het aantal boosters bekend is en " <>
         "de aanbieding de goedkoopste van die verpakking is; anders zouden we twee " <>
         "prijzen op een andere basis naast elkaar zetten."}
    end
  end

  defp prices_section(data) do
    [
      {:h2, "Zo lezen we de prijzen"},
      {:p,
       "Een prijs bij een Nederlandse winkel is de artikelprijs zonder verzending. " <>
         "Een prijs uit het buitenland is met verzending naar Nederland; de winkel en " <>
         "het land staan ernaast."},
      {:p,
       "De verzendkosten per winkel en de sets die op voorraad zijn, staan op de " <>
         link_or_text("winkelpagina met de sets", data.sets_path) <> "."},
      products_block(data)
    ]
  end

  defp products_block(%{products_path: path}) when is_binary(path) do
    {:p,
     "Alle edities en de aanbiedingen per winkel staan in de " <>
       ArticleText.link("productenlijst", path) <> "."}
  end

  defp products_block(_no_path), do: nil

  defp label(text, path) when is_binary(path), do: ArticleText.link(text, path)
  defp label(text, _no_path), do: text

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
