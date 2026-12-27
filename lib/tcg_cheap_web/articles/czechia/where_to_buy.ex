defmodule TcgCheapWeb.Articles.Czechia.WhereToBuy do
  @moduledoc """
  Czechia's "Kde koupit Pokémon karty?": the shops the guide reads for the
  Czech market, which of them have Pokémon products in stock today, what they
  charge for delivery, and where single cards come from.

  Every row is today's, from the guide's own reads for the region's market, in
  `TcgCheapWeb.Article.Rows.where_to_buy/2`: `TcgCheap.Sealed.BoosterGuide.guide/1`
  (the cheapest booster and the boxes) and
  `TcgCheap.Sealed.ShopDirectory.directory/1` (the shops at home and abroad,
  their delivery and their in-stock offers). Nothing comes from a shop's
  marketing page or a price list.

  The one hand-checked fact, the counterfeit warning, is a shop's own guide; it
  is attributed to the shop and dated.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  # The counterfeit guide was opened and read on this day; the advice in it does
  # not change with today's prices.
  @facts_checked_on ~D[2026-12-11]

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "kde-koupit-pokemon-karty"

  @impl true
  def title(_data), do: "Kde koupit Pokémon karty v Česku?"

  @impl true
  def description(nil) do
    "Kde koupit Pokémon karty v Česku: české a zahraniční obchody, ceny boosterů, " <>
      "doprava, kusové karty a padělky."
  end

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      }) do
    clip(
      "Nejlevnější booster nejnovějších setů#{price_place(basis)}: #{product} za #{Format.price(price)} " <>
        "(#{Shops.name(shop)}). Kde karty koupit, doprava a kusové karty.",
      "Nejlevnější booster nejnovějších setů#{price_place(basis)}: #{product} za #{Format.price(price)}."
    )
  end

  def description(_no_offers) do
    "Kde koupit Pokémon karty v Česku: české a zahraniční obchody, ceny boosterů, " <>
      "doprava, kusové karty a padělky."
  end

  # The answer keeps the product and its price; the shop gives way.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  # The offer the page prints is the lowest Czech one whenever a Czech shop has
  # it; an offer abroad is the lowest with delivery to Czechia.
  defp price_place(:abroad), do: " s dopravou do Česka"
  defp price_place(_domestic), do: " v českých obchodech"

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{today: rows.today, rows: rows, facts_checked_on: @facts_checked_on}
  end

  @impl true
  def blocks(data) do
    Layouts.where_to_buy(data.rows, text(data.rows)) ++ counterfeit_section(data)
  end

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them; the counted nouns are chosen by their number, so
  # one shop reads "1 z 1 českého obchodu" and one shop abroad "posílá i 1
  # zahraniční obchod".
  defp text(rows) do
    %{
      lead:
        "Produkty skladem dnes: %{stocked} z %{domestic} " <>
          domestic_shops(rows.domestic) <> "; " <> offer_sentence(rows.cheapest),
      lead_none: lead_none(rows.domestic),
      stocked: "Obchody skladem",
      stocked_value: "%{stocked} z %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "nejvíc produktů: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Doprava od",
      delivery_caption: "u českých obchodů se zbožím skladem",
      free_label: "Zdarma od",
      free_caption: "nejnižší limit obchodů se zbožím skladem",
      shops_heading: "České obchody se skladem",
      shops_empty_heading: "České obchody",
      shops_empty: "Dnes nemá v našich datech skladem žádný český obchod.",
      shops_basis:
        "%{shops} v pořadí podle produktů skladem; částka je nejnižší cena dopravy, " <>
          "kterou obchod uvádí.",
      singles_heading: "Kusové karty",
      singles_none:
        "V našich datech nemá kusové karty skladem žádný český obchod; u karty, kterou " <>
          "prodává obchod v zahraničí, ukáže její stránka jeho cenu a dopravu.",
      singles_one:
        "Kusové karty má skladem jediný český obchod, %{name}" <>
          singles_abroad(rows.abroad_shops) <> "; cenu a hodnocení vidíš na stránce karty.",
      singles_many:
        "Kusové karty mají skladem %{names}" <>
          singles_abroad(rows.abroad_shops) <> "; cenu a hodnocení vidíš na stránce karty.",
      abroad_heading: "Zahraniční obchody",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis:
        "Do Česka cenu dopravy " <>
          abroad_uvadi(rows.abroad) <>
          " %{count} " <>
          abroad_shops(rows.abroad) <> "; níže jsou seřazené od nejnižší ceny dopravy.",
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "DPH a clo v ceně do 150 eur"},
      basis_domestic: "bez dopravy",
      basis_abroad: "s dopravou do Česka",
      in_stock: "%{count} skladem",
      free_from: " · zdarma od %{price}",
      delivery_from: "od %{price}",
      shops_more: "Zobrazit další obchody (%{count})",
      delivery_unknown: "cenu dopravy neznáme"
    }
  end

  # A counted noun takes the form its number governs: one shop is a genitive
  # singular, two to four the plural, five and more the genitive plural after
  # the numeral, and the verb agrees with the counted subject.
  defp domestic_shops(1), do: "českého obchodu"
  defp domestic_shops(_count), do: "českých obchodů"

  # The page prints the lowest Czech offer whenever a Czech shop has one, so
  # the sentence names that comparison; an offer abroad is the lowest with
  # delivery to Czechia.
  defp offer_sentence(%{basis: :abroad}),
    do:
      "nejlevnější booster nejnovějších setů s dopravou do Česka: %{product} za %{price} (%{basis})."

  defp offer_sentence(_domestic),
    do:
      "nejlevnější booster nejnovějších setů v českých obchodech: %{product} za %{price} (%{basis})."

  defp cheapest_label(%{basis: :abroad}), do: "Nejnižší cena za nejnovější sety s dopravou"
  defp cheapest_label(_offer), do: "Nejnižší cena za nejnovější sety"

  defp abroad_shops(1), do: "zahraniční obchod"
  defp abroad_shops(count) when count in 2..4, do: "zahraniční obchody"
  defp abroad_shops(_count), do: "zahraničních obchodů"

  defp abroad_posila(count) when count in 2..4, do: "posílají"
  defp abroad_posila(_count), do: "posílá"

  # "Uvádí" is the verb for one shop and for five and more; two to four take
  # the plural.
  # The shops abroad read for single cards alone, named beside the Czech ones.
  defp singles_abroad(shops) do
    case for(%{singles_only?: true, name: name} <- shops, do: name) do
      [] -> ""
      [name] -> ", ze zahraničí je prodává " <> name
      names -> ", ze zahraničí je prodávají " <> Enum.join(names, ", ")
    end
  end

  defp abroad_uvadi(count) when count in 2..4, do: "uvádějí"
  defp abroad_uvadi(_count), do: "uvádí"

  defp abroad_possessive(1), do: "jeho"
  defp abroad_possessive(_count), do: "jejich"

  # "žádný z 0 obchodů" and "z 1 obchodů" both read wrong, so the sentence
  # names no count until there are shops to count in the plural.
  defp lead_none(domestic) when domestic < 2,
    do: "V našich datech dnes nemá anglický booster skladem žádný český obchod."

  defp lead_none(_domestic),
    do:
      "V našich datech dnes nemá anglický booster skladem žádný z %{shops} " <>
        "českých obchodů."

  defp abroad_none(count) do
    "Do Česka " <>
      abroad_posila(count) <>
      " i %{count} " <>
      abroad_shops(count) <>
      "; " <>
      abroad_possessive(count) <>
      " dopravu neznáme, nebo ji neumíme přepočítat na koruny, proto " <>
      abroad_possessive(count) <>
      " ceny nepočítáme."
  end

  defp abroad_unpriced(1),
    do: "U dalšího obchodu dopravu neznáme, nebo ji neumíme přepočítat na koruny."

  defp abroad_unpriced(_count),
    do: "U %{count} dalších obchodů dopravu neznáme, nebo ji neumíme přepočítat na koruny."

  defp counterfeit_section(data) do
    [
      {:h2, "Padělky"},
      {:p,
       "Padělek se podle " <>
         ArticleText.link(
           "návodu Bubuobchod",
           "https://www.bubuobchod.cz/jak-poznat-falesne-pokemon-produkty"
         ) <>
         " pozná z obalu a QR kódu: originální booster je naplněný až po okraj, " <>
         "falešný je volný, a po rozbalení má originál nahoře QR kód pro Pokémon " <>
         "TCG Live, u starších boosterů pro Pokémon TCG Online."},
      {:note, "Ověřeno " <> Format.date(data.facts_checked_on) <> "."}
    ]
  end
end
