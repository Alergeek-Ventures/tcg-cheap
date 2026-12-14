defmodule TcgCheapWeb.Articles.Poland.WhereToBuy do
  @moduledoc """
  Poland's "Gdzie kupić karty Pokémon w Polsce?": the shops the guide reads for
  the Polish market, which of them have Pokémon products in stock today, what
  they charge for delivery, where single cards come from, and which shops abroad
  deliver to Poland.

  Every row is today's, from the guide's own reads for the region's market, in
  `TcgCheapWeb.Article.Rows.where_to_buy/2`:
  `TcgCheap.Sealed.BoosterGuide.guide/1` (the cheapest booster and the boxes)
  and `TcgCheap.Sealed.ShopDirectory.directory/1` (the shops at home and
  abroad, their delivery and their in-stock offers). Nothing comes from a shop's
  marketing page or a price list.

  The page is built on `TcgCheapWeb.Article.Layouts.where_to_buy/2`, so every
  figure carries its own unit and basis. Polish articles are not listed in the
  region's menus (`TcgCheap.Countries.Poland.region/0`): this one is reachable
  at its slug, in the language notice and in the sitemap, while the home page
  keeps the three guides it always had.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  @description "Gdzie kupić karty Pokémon w Polsce: polskie i zagraniczne sklepy, ceny boosterów, " <>
                 "dostawa i pojedyncze karty."

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "gdzie-kupic-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie kupić karty Pokémon w Polsce?"

  @impl true
  def description(nil), do: @description

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      }) do
    clip(
      "Najniższa cena#{price_place(basis)} to #{product} za #{Format.price(price)} " <>
        "w sklepie #{Shops.name(shop)}. Sklepy, dostawa i pojedyncze karty.",
      "Najniższa cena#{price_place(basis)} to #{Format.price(price)}. " <>
        "Sklepy, dostawa i pojedyncze karty."
    )
  end

  def description(_no_offers), do: @description

  # The product and the shop are details: a long pair gives way to the price,
  # and a price too long for the rule gives way to the page's answer.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> @description
    end
  end

  # A domestic price excludes delivery and a shop abroad's price includes its
  # delivery to Poland, so the answer names the shops it compares.
  defp price_place(:abroad), do: " z dostawą do Polski"
  defp price_place(_domestic_or_none), do: " w polskich sklepach"

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{today: rows.today, rows: rows}
  end

  @impl true
  def blocks(data), do: Layouts.where_to_buy(data.rows, text(data.rows))

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them. The counted nouns and verbs take the form their
  # number governs, so one shop abroad is "1 zagraniczny sklep", two are
  # "2 zagraniczne sklepy", and five are "5 zagranicznych sklepów".
  defp text(rows) do
    %{
      lead: lead(rows),
      lead_none: lead_none(rows.domestic),
      stocked: "Sklepy z produktami",
      stocked_value: stocked_value(rows),
      stocked_caption: stocked_caption(rows),
      largest: "najwięcej produktów: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Dostawa od",
      delivery_caption: "u polskich sklepów z produktami",
      free_label: "Darmowa dostawa od",
      free_caption: "najniższy próg sklepów z produktami",
      shops_heading: "Polskie sklepy z produktami",
      shops_empty_heading: "Polskie sklepy",
      shops_empty: "Dziś w naszych danych żaden polski sklep nie ma produktów na stanie.",
      shops_basis:
        "Sklepy w kolejności liczby produktów na stanie; ta kwota to najniższa cena " <>
          "dostawy, jaką podaje sklep.",
      singles_heading: "Pojedyncze karty",
      singles_none:
        "Pojedynczych kart nie ma na stanie żaden polski sklep; jeśli kartę sprzedaje " <>
          "sklep z zagranicy, strona karty pokaże jego cenę i dostawę.",
      singles_one:
        "Pojedyncze karty ma na stanie tylko jeden polski sklep, %{name}; cenę " <>
          "zobaczysz na stronie karty.",
      singles_many:
        "Pojedyncze karty mają na stanie %{names}; cenę zobaczysz na stronie " <>
          "karty.",
      abroad_heading: "Sklepy z zagranicy",
      abroad_none: abroad_none(rows.abroad),
      abroad_basis: abroad_basis(rows),
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      abroad_note: "wysyła do Polski",
      basis_domestic: "bez dostawy",
      basis_abroad: "z dostawą do Polski",
      in_stock: "%{count} na stanie",
      free_from: " · darmowa dostawa od %{price}",
      delivery_from: "od %{price}",
      delivery_unknown: "ceny dostawy nie znamy",
      shops_more: "Pokaż pozostałe sklepy (%{count})"
    }
  end

  # The counted lead, with the verb agreeing with the subject: "1 z 7 polskich
  # sklepów ma", "2 z 7 polskich sklepów mają", "5 z 7 ... ma". The market can
  # have no stocked shop at all, and "0 z 131 sklepów ma dziś produkty" never
  # reads like a sentence a buyer needs: then the lead says plainly that none
  # of the shops has anything and gives the offer it prints. "z 0 sklepów" and
  # "1 z 1 sklepów" read wrong too, so neither count appears.
  defp lead(%{cheapest: nil}), do: nil

  defp lead(%{stocked: 0, domestic: 0} = rows),
    do:
      "Żaden polski sklep nie ma dziś produktów na stanie; " <>
        offer_sentence(rows.cheapest)

  defp lead(%{stocked: 1, domestic: 1} = rows),
    do:
      "Jedyny polski sklep w naszej liście ma dziś produkty na stanie; " <>
        offer_sentence(rows.cheapest)

  defp lead(%{stocked: 0, domestic: 1} = rows),
    do:
      "Jedyny polski sklep w naszej liście nie ma dziś produktów na stanie; " <>
        offer_sentence(rows.cheapest)

  defp lead(%{stocked: 0} = rows),
    do:
      "Żaden z %{domestic} polskich sklepów nie ma dziś produktów na stanie; " <>
        offer_sentence(rows.cheapest)

  defp lead(rows),
    do:
      "%{stocked} z %{domestic} polskich sklepów " <>
        stock_verb(rows.stocked) <>
        " dziś produkty na stanie; " <> offer_sentence(rows.cheapest)

  # The page prints the lowest domestic offer whenever one exists, so its price
  # is named as that; an offer abroad is the lowest with delivery to Poland.
  defp offer_sentence(%{basis: :abroad}),
    do: "najniższa cena z dostawą do Polski to %{product} za %{price} (%{basis})."

  defp offer_sentence(_domestic),
    do: "najniższa cena w polskich sklepach to %{product} za %{price} (%{basis})."

  defp stock_verb(stocked), do: ArticleText.plural(stocked, ["ma", "mają", "ma"])

  # One domestic shop has no "1 z 1" to count: the figure is the shop, and its
  # caption names it in the singular.
  defp stocked_value(%{domestic: 1}), do: "1"
  defp stocked_value(_rows), do: "%{stocked} z %{domestic}"

  defp stocked_caption(%{domestic: 1}), do: "jedyny polski sklep"
  defp stocked_caption(_rows), do: "polskich sklepów"

  # The offer the page prints is the lowest domestic one whenever a Polish shop
  # has it, so the label names that comparison; an offer abroad is compared on
  # its own basis, with its delivery.
  defp cheapest_label(%{basis: :abroad}), do: "Najniższa cena z dostawą do Polski"
  defp cheapest_label(_offer), do: "Najniższa cena w polskich sklepach"

  # "żaden z 0 sklepów" and "z 1 polskich sklepów" both read wrong, so the
  # sentence names no count while the market has fewer than two shops.
  defp lead_none(domestic) when domestic < 2,
    do:
      "Dziś w naszych danych żaden polski sklep nie ma angielskiego boostera " <>
        "na stanie. Ceny odświeżamy codziennie."

  defp lead_none(_domestic),
    do:
      "Dziś w naszych danych żaden z %{shops} polskich sklepów nie ma angielskiego " <>
        "boostera na stanie. Ceny odświeżamy codziennie."

  # A shop abroad, in the form the count governs: after "też" the noun is in the
  # same case the numeral gives it.
  defp abroad_shops(count),
    do:
      ArticleText.plural(count, [
        "zagraniczny sklep",
        "zagraniczne sklepy",
        "zagranicznych sklepów"
      ])

  defp abroad_verb(count), do: ArticleText.plural(count, ["wysyła", "wysyłają", "wysyła"])

  defp abroad_possessive(count), do: ArticleText.plural(count, ["jego", "ich", "ich"])

  defp abroad_none(count) do
    "Do Polski " <>
      abroad_verb(count) <>
      " też %{count} " <>
      abroad_shops(count) <>
      "; nie znamy cen dostawy albo nie umiemy ich przeliczyć na złote, dlatego nie " <>
      "porównujemy " <> abroad_possessive(count) <> " cen."
  end

  # The country sentence names how many shops deliver and the rows below list
  # every one whose delivery it publishes, cheapest first.
  defp abroad_basis(rows) do
    "Do Polski " <>
      abroad_verb(rows.abroad) <>
      " też %{count} " <>
      abroad_shops(rows.abroad) <> "; niżej wszystkie z ceną dostawy do Polski."
  end

  defp abroad_unpriced(1),
    do: "U jednego z nich nie znamy ceny dostawy albo nie umiemy jej przeliczyć na złote."

  defp abroad_unpriced(_count),
    do: "U %{count} z nich nie znamy cen dostawy albo nie umiemy ich przeliczyć na złote."
end
