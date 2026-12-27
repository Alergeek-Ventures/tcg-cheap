defmodule TcgCheapWeb.Articles.Hungary.WhereToBuy do
  @moduledoc """
  Hungary's "Hol vegyél Pokémon kártyát?": the shops the guide reads for the
  Hungarian market, which of them have Pokémon products in stock today, what
  they charge for delivery, and where single cards come from.

  Every row is today's, from the guide's own reads for the region's market, in
  `TcgCheapWeb.Article.Rows.where_to_buy/2`: `TcgCheap.Sealed.BoosterGuide`
  and `TcgCheap.Sealed.ShopDirectory`; nothing from a marketing page or price
  list. The customs rules and the counterfeit checks have pages of their own
  (the buying-abroad and fakes articles), so this page keeps to the shops.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Hungarian, Layouts, Rows}
  alias TcgCheapWeb.Format

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "hol-vegyel-pokemon-kartyat"

  @impl true
  def title(_data), do: "Hol vegyél Pokémon kártyát?"

  @description "Mely magyar és külföldi boltokban van ma raktáron Pokémon termék, mennyi " <>
                 "a szállítási díj, és hol kaphatók single kártyák."

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      }) do
    clip(
      "#{price_lead(basis)} ma #{product}: #{Format.price(price)}, " <>
        "#{Hungarian.with_article(Shops.name(shop))} kínálatában. Boltok, árak és szállítási díj.",
      "#{price_lead(basis)} ma #{product}: #{Format.price(price)}."
    )
  end

  def description(_no_offers), do: @description

  # The answer keeps the product and its price; the shop gives way.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end

  # The page prints the lowest Hungarian offer whenever a Hungarian shop has
  # one; an offer abroad is the lowest with delivery to Hungary.
  defp price_lead(:abroad), do: "A legolcsóbb booster a legújabb szettekben külföldről"
  defp price_lead(_domestic), do: "A legolcsóbb booster a legújabb szettekben magyar boltban"

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(data) do
    Layouts.where_to_buy(data.rows, text(data.rows))
  end

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them. Hungarian keeps a counted noun singular for every
  # number, so the lead only needs a sentence of its own for a single shop,
  # where a numeral beside the article reads wrong.
  defp text(rows) do
    %{
      lead: lead(rows),
      lead_none: lead_none(rows.domestic),
      stocked: "Raktáron",
      stocked_value: "%{stocked} / %{domestic}",
      stocked_caption: "magyar bolt, bármilyen Pokémon termékkel",
      largest: "legtöbb termék: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Legolcsóbb szállítás",
      delivery_caption: "azoknál a magyar boltoknál, ahol van raktáron termék",
      free_label: "Ingyenes szállítás",
      free_caption: "a legkisebb összeghatár ezeknél a boltoknál",
      shops_heading: "Magyar boltok, ahol van raktáron",
      shops_empty_heading: "Magyar boltok",
      shops_empty: "Ma egyik figyelt magyar boltban sincs raktáron Pokémon termék.",
      shops_basis:
        "%{shops} a raktáron lévő termékek száma szerint; az összeg a bolt legkisebb " <>
          "szállítási díja.",
      singles_heading: "Single kártyák",
      singles_none:
        "Az adatainkban egyik magyar boltnál sincs raktáron single kártya; ha külföldi bolt " <>
          "árulja a kártyát, az oldalán az ára és a szállítási díja szerepel.",
      singles_one:
        "Single kártyát egyetlen magyar bolt tart raktáron, %{name}; az árat a " <>
          "kártya oldalán látod.",
      singles_many:
        "Single kártyát több magyar bolt is tart raktáron: %{names}; az árat a " <>
          "kártya oldalán látod.",
      abroad_heading: "Külföldi boltok",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis:
        "%{count} külföldi bolt szállítási díját ismerjük; alább a legolcsóbbal kezdve.",
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "áfa és vám az árban 150 euróig"},
      basis_domestic: "szállítási díj nélkül",
      in_stock: "%{count} termék raktáron",
      free_from: " · ingyenes szállítás %{price} felett",
      delivery_from: "%{price}",
      shops_more: "További %{count} bolt megjelenítése",
      delivery_unknown: "a szállítási díjat nem ismerjük"
    }
  end

  # The first sentence always quotes the offer; the second states the home
  # shops' stock from both numbers, so one shop without stock is never said to
  # hold the product, and no shop count is printed when none has stock.
  defp lead(%{domestic: 1, stocked: 0} = rows),
    do:
      offer_sentence(rows.cheapest) <>
        " Az egyetlen figyelt magyar boltban ma nincs raktáron Pokémon termék."

  defp lead(%{stocked: 0} = rows),
    do:
      offer_sentence(rows.cheapest) <>
        " A figyelt magyar boltokban ma nincs raktáron Pokémon termék."

  defp lead(%{domestic: 1} = rows),
    do:
      offer_sentence(rows.cheapest) <>
        " Az egyetlen figyelt magyar boltban van raktáron Pokémon termék."

  defp lead(rows),
    do:
      offer_sentence(rows.cheapest) <>
        " Pokémon termék %{domestic} figyelt magyar bolt közül %{stocked} boltban van raktáron."

  defp offer_sentence(%{basis: :abroad}),
    do:
      "A legolcsóbb booster a legújabb szettekben külföldről ma: %{product} (angol kiadás), " <>
        "%{price} (%{basis})."

  defp offer_sentence(_domestic),
    do:
      "A legolcsóbb booster a legújabb szettekben magyar boltban ma: %{product} (angol " <>
        "kiadás), %{price} (%{basis})."

  defp cheapest_label(%{basis: :abroad}), do: "Legolcsóbb külföldről a legújabb szettekben"
  defp cheapest_label(_offer), do: "Legolcsóbb a legújabb szettekben"

  defp lead_none(0),
    do: "Ma még egyetlen figyelt magyar boltban sincs raktáron angol booster."

  defp lead_none(1),
    do: "Az egyetlen figyelt magyar boltban nincs ma raktáron angol booster."

  defp lead_none(_domestic),
    do: "Ma %{shops} figyelt magyar bolt egyikében sincs raktáron angol booster."

  defp abroad_unpriced(1),
    do:
      "Egy további boltnál a szállítási díjat nem ismerjük, vagy nem tudjuk " <>
        "forintra váltani."

  defp abroad_unpriced(_count),
    do:
      "További %{count} boltnál a szállítási díjat nem ismerjük, vagy nem tudjuk " <>
        "forintra váltani."

  defp abroad_none(1),
    do:
      "%{count} külföldi bolt is szállít Magyarországra; a szállítási díját nem " <>
        "ismerjük, vagy nem tudjuk forintra váltani, ezért az árát nem vesszük " <>
        "figyelembe."

  defp abroad_none(_count),
    do:
      "%{count} külföldi bolt is szállít Magyarországra; a szállítási díjukat nem " <>
        "ismerjük, vagy nem tudjuk forintra váltani, ezért az áraikat nem vesszük " <>
        "figyelembe."
end
