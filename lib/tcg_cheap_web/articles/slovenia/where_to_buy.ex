defmodule TcgCheapWeb.Articles.Slovenia.WhereToBuy do
  @moduledoc """
  Slovenia's "Kje kupiti Pokémon karte v Sloveniji?": the domestic shops the
  guide compares, the sealed stock each reports today and the delivery terms it
  publishes, where single cards come from, then the shops abroad that deliver
  to Slovenia.

  Every count, stock figure and delivery price is today's, from
  TcgCheap.Sealed.ShopDirectory.directory/1 for the region's market, in the rows
  TcgCheapWeb.Article.Rows.where_to_buy/2 builds; the layout writes them. A
  shop with no matched offers has no stock data, which is not the same as no
  stock. The stock count covers every sealed kind the guide matches, not only
  boosters. Delivery terms are recorded by hand, so the page links them to the
  shop rather than dating them.

  The one hand-checked fact outside the data is the EU right of withdrawal, in
  the section on returning a distant purchase; it is dated and sourced. The
  customs rule for parcels from outside the EU belongs to the booster price
  page, which prices such a parcel, and this page no longer repeats it.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.Format

  @facts_checked_on ~D[2026-12-11]

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "kje-kupiti-pokemon-karte"

  @impl true
  def title(_data), do: "Kje kupiti Pokémon karte v Sloveniji?"

  @impl true
  def description(nil) do
    "Kje kupiti Pokémon karte v Sloveniji: trgovine z zalogo, cene boosterjev, " <>
      "dostava in posamezne karte."
  end

  def description(%{
        rows: %{cheapest: %{product: product, price: price, shop: shop, basis: basis}} = rows
      }) do
    clip(
      "Zaloga danes: #{rows.stocked} od #{rows.domestic} " <>
        domestic_shops(rows.domestic) <>
        ". Najcenejši booster najnovejših setov#{price_place(basis)}: " <>
        "#{product} za #{Format.price(price)} " <>
        "(#{Shops.name(shop)}).",
      "Najcenejši booster najnovejših setov#{price_place(basis)}: #{product} za " <>
        "#{Format.price(price)}."
    )
  end

  def description(_no_offers) do
    "Kje kupiti Pokémon karte v Sloveniji: trgovine z zalogo, cene boosterjev, " <>
      "dostava in posamezne karte."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{
      today: rows.today,
      rows: rows,
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    Layouts.where_to_buy(data.rows, text(data.rows)) ++
      return_section(data) ++ sources_section()
  end

  # The page's words: the layout writes the counts, the prices, the shop names
  # and the links into them; the counted nouns follow their numbers, so one
  # shop reads "1 od 1 slovenske trgovine".
  defp text(rows) do
    %{
      lead:
        "Zaloga: %{stocked} od %{domestic} " <>
          domestic_shops(rows.domestic) <>
          ". Najcenejši booster najnovejših setov" <>
          price_place(rows.cheapest && rows.cheapest.basis) <>
          ": " <>
          "%{product} za %{price} (%{basis}).",
      lead_none: lead_none(rows.domestic),
      stocked: "Trgovine z zalogo",
      stocked_value: "%{stocked} od %{domestic}",
      stocked_caption: domestic_shops(rows.domestic),
      largest: "največ izdelkov na zalogi: %{names}",
      names_separator: ", ",
      cheapest_label: cheapest_label(rows.cheapest),
      delivery_label: "Dostava od",
      delivery_caption: "pri slovenskih trgovinah z zalogo",
      free_label: "Brezplačno od",
      free_caption: "najnižji prag trgovin z zalogo",
      shops_heading: "Slovenske trgovine z zalogo",
      shops_empty_heading: "Slovenske trgovine",
      shops_empty: "V naših podatkih danes nobena slovenska trgovina nima izdelka na zalogi.",
      shops_basis:
        "%{shops} po številu izdelkov na zalogi; znesek je najnižja dostava, ki jo " <>
          "trgovina navede.",
      singles_heading: "Posamezne karte",
      singles_none:
        "V naših podatkih nima posameznih kart na zalogi nobena slovenska trgovina; pri " <>
          "karti, ki jo prodaja trgovina v tujini, stran karte pokaže njeno ceno in dostavo.",
      singles_one:
        "Posamezne karte ima na zalogi ena slovenska trgovina, %{name}; ceno in " <>
          "oceno vidiš na strani karte.",
      singles_many:
        "Posamezne karte imajo na zalogi: %{names}. Ceno in oceno vidiš na " <>
          "strani karte.",
      abroad_heading: "Trgovine v tujini",
      abroad_none: abroad_none(rows.abroad_total),
      abroad_basis: abroad_basis(rows.abroad),
      abroad_unpriced: abroad_unpriced(rows.unpriced_abroad),
      # https://unicorncards.co.uk/international_shipping (2026-12-26): VAT and
      # import duties are prepaid on orders to the EU (IOSS, so up to 150 EUR).
      shop_notes: %{"unicorncards" => "DDV in carina vključena do 150 €"},
      basis_domestic: "brez dostave",
      basis_abroad: "z dostavo v Slovenijo",
      in_stock: "izdelkov na zalogi: %{count}",
      free_from: " · brezplačno od %{price}",
      delivery_from: "od %{price}",
      shops_more: "Prikaži druge trgovine (%{count})",
      delivery_unknown: "cene dostave ne poznamo"
    }
  end

  # The page prints the lowest Slovenian offer whenever a Slovenian shop has
  # one; an offer abroad is the lowest with delivery to Slovenia.
  defp price_place(:abroad), do: " z dostavo v Slovenijo"
  defp price_place(_domestic), do: " v slovenskih trgovinah"

  defp cheapest_label(%{basis: :abroad}), do: "Najcenejši booster najnovejših setov z dostavo"
  defp cheapest_label(_offer), do: "Najcenejši booster najnovejših setov"

  # The shop is a detail: the answer keeps the product and its price.
  defp clip(full, shorter) do
    cond do
      String.length(full) <= @description_limit -> full
      String.length(shorter) <= @description_limit -> shorter
      true -> description(nil)
    end
  end

  # A counted noun takes the form its number governs: one shop is the genitive
  # singular, two and more the genitive plural after the numeral.
  defp domestic_shops(1), do: "slovenske trgovine"
  defp domestic_shops(_count), do: "slovenskih trgovin"

  # "nobena od 1 slovenskih trgovin" reads wrong, so with fewer than two shops
  # the sentence names no count.
  defp lead_none(domestic) when domestic < 2,
    do: "V naših podatkih danes nobena slovenska trgovina nima angleškega boosterja na zalogi."

  defp lead_none(_domestic),
    do:
      "V naših podatkih danes nobena od %{shops} slovenskih trgovin nima " <>
        "angleškega boosterja na zalogi."

  # A shop abroad whose delivery price is unknown or has no exchange rate to
  # the euro is counted, never priced.
  defp abroad_none(1) do
    "Ena trgovina v tujini pošilja v Slovenijo, a svoje dostave ne objavi ali " <>
      "je ne znamo preračunati v evre, zato njene cene ne štejemo."
  end

  defp abroad_none(2) do
    "Dve trgovini v tujini pošiljata v Slovenijo, a svoje dostave ne objavita " <>
      "ali je ne znamo preračunati v evre, zato njunih cen ne štejemo."
  end

  defp abroad_none(count) when count in 3..4 do
    "#{word(count)} trgovine v tujini pošiljajo v Slovenijo, a svoje dostave ne " <>
      "objavijo ali je ne znamo preračunati v evre, zato njihovih cen ne štejemo."
  end

  defp abroad_none(_count) do
    "Tujih trgovin, ki pošiljajo v Slovenijo: %{count}. Nobena od njih ne objavi " <>
      "dostave, ki bi jo znali preračunati v evre, zato njihovih cen ne štejemo."
  end

  # The basis counts the shops whose delivery price is known, the same count
  # the buying-abroad page prints, so the sentence says so rather than leaving
  # a reader to compare it with the number of shops that ship here.
  defp abroad_basis(1) do
    "Ena trgovina v tujini pošilja v Slovenijo in objavi ceno dostave."
  end

  defp abroad_basis(2) do
    "Dve trgovini v tujini pošiljata v Slovenijo in objavita ceno dostave."
  end

  defp abroad_basis(count) when count in 3..4 do
    "#{word(count)} trgovine v tujini pošiljajo v Slovenijo in objavijo ceno dostave."
  end

  defp abroad_basis(_count) do
    "Tujih trgovin, ki pošiljajo v Slovenijo in objavijo ceno dostave: %{count}."
  end

  defp word(3), do: "Tri"
  defp word(4), do: "Štiri"

  defp abroad_unpriced(1),
    do: "Pri eni drugi trgovini dostave ne poznamo ali je ne znamo preračunati v evre."

  defp abroad_unpriced(2),
    do: "Pri dveh drugih trgovinah dostave ne poznamo ali ju ne znamo preračunati v evre."

  defp abroad_unpriced(_count),
    do: "Pri %{count} od njih dostave ne poznamo ali je ne znamo preračunati v evre."

  # The one legal sentence of the region, quoted from the Commission's page.
  defp return_section(_data) do
    [
      {:h2, "Vračilo pri nakupu na daljavo"},
      {:p,
       "Pri trgovcih v EU lahko od nakupa na daljavo odstopiš v 14 dneh od " <>
         "dostave, brez navedbe razloga. Stroške pošiljanja nazaj praviloma plačaš " <>
         "sam, razen če jih prodajalec ponudi plačati ali te pred nakupom o njih ne " <>
         "obvesti; pravica ne velja za blago, ki ga kupiš od fizične osebe."}
    ]
  end

  defp sources_section do
    [
      {:note, "Podatek o vračilu je preverjen " <> Format.date(@facts_checked_on) <> "."},
      {:h2, "Viri"},
      {:sources,
       [
         {"Evropska unija: vračilo blaga v 14 dneh",
          "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_sl.htm"}
       ]}
    ]
  end
end
