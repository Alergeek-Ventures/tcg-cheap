defmodule TcgCheapWeb.Articles.Hungary.BoosterPrices do
  @moduledoc """
  Hungary's "Mennyibe kerül egy Pokémon booster?": today's cheapest boosters,
  the newest set's Booster Bundle, Elite Trainer Box and Booster Box, and what
  each kind of box holds.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market, in the rows `TcgCheapWeb.Article.Rows.booster_prices/1`
  builds; the layout writes them. Nothing is quoted from a price list or a
  publisher's recommendation, and the page carries no third-party fact: the
  customs rules a foreign order meets are the buying-abroad article's.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Hungarian, Layouts, Rows}
  alias TcgCheapWeb.Format

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "mennyibe-kerul-egy-pokemon-booster"

  @impl true
  def title(_data), do: "Mennyibe kerül egy Pokémon booster?"

  @impl true
  def description(nil) do
    "A mai magyar bolti árak: mennyibe kerül egy booster szettenként, és mennyi " <>
      "a Booster Bundle, az Elite Trainer Box és a Booster Box."
  end

  def description(%{cheapest: %{set: set, price: price, shop: shop, basis: basis}}) do
    clip(
      "#{price_lead(basis)}: #{set}, angol kiadás, #{Format.price(price)} " <>
        "(#{basis_words(basis)}), #{Hungarian.with_article(Shops.name(shop))} kínálatában. Boosterek ára " <>
        "szettenként, Bundle-, ETB- és Booster Box-árak.",
      "#{price_lead(basis)}: #{set}, angol kiadás, #{Format.price(price)} " <>
        "(#{basis_words(basis)})."
    )
  end

  def description(_no_offers) do
    "A mai magyar bolti árak: mennyibe kerül egy booster szettenként, és mennyi " <>
      "a Booster Bundle, az Elite Trainer Box és a Booster Box."
  end

  defp price_lead(:domestic), do: "A legolcsóbb booster a legújabb szettek közül"
  defp price_lead(_abroad), do: "A legolcsóbb külföldi booster a legújabb szettek közül"

  # The set and the price stay; a longer answer drops the general clause.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  defp basis_words(:domestic), do: "szállítás nélkül"
  defp basis_words(_abroad), do: "Magyarországra szállítással együtt"

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page reads today's prices, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes, or no price when the market has none. The guide prices English
  # editions only, so the leaflet names the edition beside the price: the
  # Japanese booster the language page compares it with is another product.
  @impl true
  def cover(%{cheapest: nil}), do: %{cheapest: nil}

  def cover(data) do
    %{cheapest: Map.get(data, :cheapest), edition: :en}
  end

  @impl true
  def data(region, _now) do
    rows = Rows.booster_prices(region)

    %{today: rows.today, rows: rows, cheapest: rows.cheapest}
  end

  @impl true
  def blocks(%{rows: rows}), do: Layouts.booster_prices(rows, text(rows))

  # The page's words: the layout writes the numbers and set names into them; a
  # shop's name stands behind its article, so it is written here.
  defp cheapest_label(%{basis: :abroad}),
    do: "Legolcsóbb külföldről a legújabb szettekben"

  defp cheapest_label(_offer), do: "Legolcsóbb a legújabb szettekben"

  defp the_shop(nil), do: ""
  defp the_shop(%{shop: shop}), do: Hungarian.with_article(Shops.name(shop))

  defp text(rows) do
    %{
      lead:
        "A legolcsóbb booster az általunk követett legújabb szettekben ma a %{set} " <>
          "szettből angol kiadásban: %{price} szállítási díj nélkül, magyar boltban, " <>
          "#{the_shop(rows.cheapest)} kínálatában.",
      lead_abroad:
        "A legolcsóbb booster a legújabb szettekben ma a %{set} szettből angol " <>
          "kiadásban: magyar boltban nincs raktáron, külföldről %{price} " <>
          "Magyarországra szállítással együtt, #{the_shop(rows.cheapest)} kínálatában.",
      lead_both:
        "A legolcsóbb booster az általunk követett legújabb szettekben ma a %{set} " <>
          "szettből angol kiadásban: %{price} szállítási díj nélkül, magyar boltban, " <>
          "#{the_shop(rows.cheapest)} kínálatában. Külföldről a legolcsóbb: %{abroad_set} booster, " <>
          "%{abroad_price} Magyarországra szállítással együtt, #{the_shop(rows[:abroad])} kínálatában.",
      lead_none: "Ma egyik figyelt boltban sincs raktáron angol booster.",
      cheapest_label: cheapest_label(rows.cheapest),
      sets_heading: "A legújabb szettek boosterárai",
      sets_basis:
        "Raktáron lévő ajánlatok: magyar boltban szállítási díj nélkül, külföldön " <>
          "Magyarországra szállítással együtt. Az előrendelés nem raktárkészlet, ezért nem " <>
          "szerepel a táblázatokban.",
      sets_abroad: "Csak külföldről, Magyarországra szállítással",
      kinds_heading: "Mi van a dobozban",
      kind_booster: "Véletlenszerű kártyák egy szettből, általában 10 lap.",
      kind_bundle: "Boosterek kartondobozban, egyéb tartozék nélkül.",
      kind_etb:
        "Boosterek és játékhoz való kellékek; hogy pontosan mi, azt a termék oldala mondja.",
      basis_domestic: "szállítási díj nélkül",
      in_stock: "%{n} magyar boltban raktáron",
      in_stock_abroad: "%{n} boltban raktáron"
    }
  end
end
