defmodule TcgCheapWeb.Articles.Croatia.WhereToBuy do
  @moduledoc """
  Croatia's "Gdje kupiti Pokémon karte u Hrvatskoj?": the shops the guide reads
  for the region, which of them have Pokémon products in stock today, what they
  charge for delivery, where single cards come from, and which shops abroad
  deliver to Croatia.

  Every row is today's, from the guide's own reads for the region's market, in
  `TcgCheapWeb.Article.Rows.where_to_buy/2`: the cheapest booster and the boxes
  of `TcgCheap.Sealed.BoosterGuide.guide/1` and the shops, delivery and stock of
  `TcgCheap.Sealed.ShopDirectory.directory/1`. A delivery minimum is taken only
  over shops that have something in stock. All of it is today's read, so the
  page carries no hand-checked fact and no source list.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "gdje-kupiti-pokemon-karte"

  @impl true
  def title(_data), do: "Gdje kupiti Pokémon karte u Hrvatskoj?"

  @impl true
  def description(nil) do
    "Hrvatske trgovine koje prodaju Pokémon karte: cijene dostave i pragovi besplatne " <>
      "dostave, pojedinačne karte i trgovine iz inozemstva."
  end

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}}
      }) do
    clip(
      "Najjeftiniji booster najnovijih setova#{price_place(basis)}: #{product} za #{Format.price(price)} " <>
        "(#{Shops.name(shop)}). Gdje kupiti karte, dostava i pojedinačne karte.",
      "Najjeftiniji booster najnovijih setova#{price_place(basis)}: #{product} za #{Format.price(price)}."
    )
  end

  def description(_no_offers), do: description(nil)

  # The page prints the lowest Croatian offer whenever a Croatian shop has one;
  # an offer abroad is the lowest with delivery to Croatia.
  defp price_place(:abroad), do: " s dostavom u Hrvatsku"
  defp price_place(_domestic), do: " u hrvatskim trgovinama"

  # The shop is a detail: the answer keeps the product and its price.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page reads the shops today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{
      today: rows.today,
      rows: rows,
      cards_path: Paths.page_path(region, :cards)
    }
  end

  @impl true
  def blocks(data) do
    data.rows
    |> Layouts.where_to_buy(text(data.rows))
    |> Kernel.++(cards_paragraph(data))
  end

  # Single cards are not in the shop rows: the card list is where their offers
  # and the Cardmarket trend are. One sentence, with the layout's own words for
  # the shops that sell them above it.
  defp cards_paragraph(%{cards_path: path}) when is_binary(path) do
    [
      {:p,
       "Pojedinačne karte, s trendom Cardmarketa i ponudama trgovina, vidiš na " <>
         ArticleText.link("popisu karata", path) <> "."}
    ]
  end

  defp cards_paragraph(_no_cards_page), do: []

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them. The lead names the cheapest offer and its basis;
  # the stock count is the chip above the shops, so it is not repeated here.
  defp text(rows) do
    %{
      lead: lead(rows.cheapest),
      lead_none: "Danas nijedna hrvatska trgovina u podacima nema engleski booster na stanju.",
      stocked: "Trgovine s proizvodima na stanju",
      stocked_value: "%{stocked} od %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "najviše proizvoda: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Dostava od",
      delivery_caption: "najniža dostava u hrvatskim trgovinama s proizvodima na stanju",
      free_label: "Besplatno od",
      free_caption: "najniži prag u hrvatskim trgovinama s proizvodima na stanju",
      shops_heading: "Hrvatske trgovine s proizvodima na stanju",
      shops_empty_heading: "Hrvatske trgovine",
      shops_empty: "Danas nijedna hrvatska trgovina u podacima nema proizvoda na stanju.",
      shops_basis:
        "%{shops} po broju proizvoda na stanju; cijena je najniža dostava koju " <>
          "trgovina navodi.",
      singles_heading: "Pojedinačne karte",
      singles_none:
        "U našim podacima nijedna hrvatska trgovina nema pojedinačne karte na stanju, pa na " <>
          "stranici karte gore stoji ponuda inozemne trgovine s ocjenom cijene.",
      singles_one:
        "Pojedinačne karte ima na stanju samo jedna hrvatska trgovina, %{name}; " <>
          "cijenu i ocjenu vidiš na stranici karte.",
      singles_many:
        "Pojedinačne karte imaju na stanju ove hrvatske trgovine: %{names}; " <>
          "cijenu i ocjenu vidiš na stranici karte.",
      abroad_heading: "Trgovine iz inozemstva",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis:
        "U Hrvatsku cijenu dostave " <>
          abroad_send(rows.abroad) <>
          " %{count} " <>
          abroad_shops(rows.abroad) <> "; niže su poredane od najniže cijene dostave.",
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "PDV i carina uključeni do 150 €"},
      basis_domestic: "bez dostave",
      basis_abroad: "s dostavom u Hrvatsku",
      in_stock: "%{count} na stanju",
      free_from: " · besplatno od %{price}",
      delivery_from: "od %{price}",
      shops_more: "Prikaži ostale trgovine (%{count})",
      delivery_unknown: "cijenu dostave ne znamo"
    }
  end

  # The lead names the comparison the page makes: the lowest Croatian offer
  # whenever a Croatian shop has one, else the lowest with delivery to Croatia.
  defp lead(%{basis: :abroad}),
    do:
      "Najjeftiniji booster najnovijih setova s dostavom u Hrvatsku: %{product} za %{price}, %{shop}."

  defp lead(_domestic),
    do:
      "Najjeftiniji booster najnovijih setova u hrvatskim trgovinama: %{product} za %{price}, %{shop}."

  defp cheapest_label(%{basis: :abroad}), do: "Najniža cijena za najnovije setove, s dostavom"
  defp cheapest_label(_offer), do: "Najniža cijena za najnovije setove"

  # A Croatian count's form follows its last two digits: one (and 21, 31) takes
  # the singular, two to four (and 22, 24) the paucal, the rest the genitive
  # plural; 11 to 14 take the genitive plural too.
  defp count_form(count) do
    case rem(count, 100) do
      teen when teen in 11..14 ->
        :many

      rest ->
        case rem(rest, 10) do
          1 -> :one
          digit when digit in 2..4 -> :few
          _many -> :many
        end
    end
  end

  # The counted noun after "od" agrees with the domestic shop total.
  defp domestic_shops(count) do
    case count_form(count) do
      :many -> "hrvatskih trgovina"
      _one_or_few -> "hrvatske trgovine"
    end
  end

  # The unknown-delivery sentence names the shops abroad with the form its
  # number governs, and the verb follows.
  defp abroad_none(count) do
    case count_form(count) do
      :one ->
        "U Hrvatsku šalje i %{count} trgovina iz inozemstva; cijenu njezine dostave " <>
          "ne znamo, pa njezine cijene ne računamo."

      :few ->
        "U Hrvatsku šalju i %{count} trgovine iz inozemstva; cijenu njihove dostave " <>
          "ne znamo, pa njihove cijene ne računamo."

      :many ->
        "U Hrvatsku šalje i %{count} trgovina iz inozemstva; cijenu njihove dostave " <>
          "ne znamo, pa njihove cijene ne računamo."
    end
  end

  # The counted noun and verb agree with the number of shops abroad.
  defp abroad_shops(count) do
    case count_form(count) do
      :few -> "trgovine iz inozemstva"
      _one_or_many -> "trgovina iz inozemstva"
    end
  end

  defp abroad_send(count) do
    case count_form(count) do
      :few -> "objavljuju"
      _one_or_many -> "objavljuje"
    end
  end

  # The shops whose price is unknown are the rest, so the sentence never
  # counts the listed rows a second time.
  defp abroad_unpriced(count) do
    noun =
      case count_form(count) do
        :one -> "%{count} trgovinu"
        :few -> "%{count} trgovine"
        _many -> "%{count} trgovina"
      end

    "Za " <>
      noun <> " cijenu dostave ne znamo ili je ne možemo preračunati u eure."
  end
end
