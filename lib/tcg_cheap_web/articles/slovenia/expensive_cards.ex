defmodule TcgCheapWeb.Articles.Slovenia.ExpensiveCards do
  @moduledoc """
  Slovenia's "Najdražje Pokémon karte": the dearest single cards a buyer in
  Slovenia can order today, what their prices say about supply, and the gap
  between a shop's asking price and the trend on Cardmarket.

  Every figure is today's, from `TcgCheap.Cards.Priciest.market/2` for the
  region's market. That read ranks shops at home and, where the market has no
  singles shop, the shops abroad that deliver there; its `basis` says whose
  prices the rows are, and the article words each basis separately. A card
  links to its page only when the page's own resolver finds it.

  The description carries the top card only when it fits in 160 characters;
  a longer name drops it rather than the rule.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Guide, Priciest}
  alias TcgCheap.Sealed.{Catalogue, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # How many cards the list ranks, and how many of them the table shows.
  @list 100
  @table 10

  # The rule every description must keep.
  @description_limit 160

  @impl true
  def topic, do: :expensive_cards

  @impl true
  def slug, do: "najdrazje-pokemon-karte"

  @impl true
  def title(%{basis: :cardmarket}), do: "Najdražje Pokémon karte: trend na Cardmarketu"
  def title(_data), do: "Najdražje Pokémon karte, ki jih danes lahko kupiš"

  @impl true
  def description(nil) do
    "Najdražje Pokémon karte: cene, trgovine in primerjava s trendom na Cardmarketu."
  end

  def description(%{rows: []}) do
    "Danes nobena od trgovin, ki jih beremo, nima posamezne karte v ponudbi; seznam " <>
      "najdražjih se vrne z zalogo."
  end

  def description(%{basis: :cardmarket, top: top}) do
    clip(
      "Najvišji trend na Cardmarketu ima #{top.name} iz seta #{top.set_name}: " <>
        "#{Format.price(top.price)}.",
      "Najvišji trend na Cardmarketu je #{Format.price(top.price)}."
    )
  end

  def description(%{top: top}) do
    clip(
      "Najdražja karta danes: #{top.name} iz seta #{top.set_name} za " <>
        "#{Format.price(top.price)}#{shop_part(top)}.",
      "Najdražja karta danes stane #{Format.price(top.price)}."
    )
  end

  def description(_no_cards) do
    "Najdražje Pokémon karte: cene, trgovine in primerjava s trendom na Cardmarketu."
  end

  # The top card is a detail: a long name gives way to the price, never to the
  # 160-character rule.
  defp clip(sentence, fallback) do
    full = sentence <> " Seznam najdražjih kart."

    if String.length(full) <= @description_limit,
      do: full,
      else: fallback <> " Seznam najdražjih kart."
  end

  @impl true
  def updated_on(%{on: on}), do: on
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    result = Priciest.market(region.market, limit: @list)
    rows = Enum.map(result.cards, &row(region, &1, result.basis))

    %{
      region: region,
      on: result.on,
      basis: result.basis,
      rows: rows,
      top: List.first(rows),
      last: List.last(rows),
      many_shops: Enum.count(rows, &(&1.shops > 1)),
      trend: %{count: Enum.count(rows, & &1.cardmarket), total: length(rows)},
      shops: rows |> Enum.map(&shop_label/1) |> Enum.reject(&is_nil/1) |> Enum.uniq(),
      graded: graded(region),
      value_path: Paths.page_path(region, {:article, :card_value}),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  defp row(region, card, basis) do
    %{
      card: card.card,
      set: card.set,
      name: card.card.name,
      number: card.card.number,
      set_name: card.set.name,
      set_path: set_path(region, card.set),
      price: card.price,
      cardmarket: card.cardmarket,
      shop_name: card.shop_name,
      shop_country: shop_country(card.shop, basis, region.market),
      shops: card.shops,
      condition: card.condition
    }
  end

  # The country of a shop abroad, in the page's language; nil for a domestic
  # shop or a card without one (Cardmarket's trend).
  defp shop_country(nil, _basis, _market), do: nil

  defp shop_country(key, basis, market) do
    if basis == :shops and Shops.domestic?(key, market),
      do: nil,
      else: Format.ships_from(key)
  end

  # A shop with its country, so the shop sentence never names a bare name.
  defp shop_label(%{shop_name: nil}), do: nil
  defp shop_label(%{shop_name: shop, shop_country: nil}), do: shop
  defp shop_label(%{shop_name: shop, shop_country: country}), do: "#{shop} (#{country})"

  defp set_path(region, set) do
    Paths.page_path(region, {:expansion, Catalogue.slug(set.name, set.cardmarket_expansion_id)})
  end

  # A card links to the page its own resolver returns: the collision-aware
  # builder can spend more time than this list may, so a slug it cannot
  # resolve stays plain text instead of a dead link.
  defp card_cell(region, row) do
    slug = set_slug(row.set)

    case Guide.find(slug, Guide.slug(row.card)) do
      {:ok, _card, _name, path} ->
        ArticleText.link(row.name, Paths.localize(region, path))

      :error ->
        row.name
    end
  end

  defp set_slug(set), do: Catalogue.slug(set.name, set.cardmarket_expansion_id)

  defp graded(region) do
    result = Graded.graded(region.market, limit: 50)
    %{count: result.graded, shops: result.shop_count}
  end

  @impl true
  def blocks(%{rows: []}) do
    [
      {:lead,
       "Danes nobena od trgovin, ki jih beremo, nima posamezne karte v ponudbi. Ko se " <>
         "ponudba vrne, bo seznam spet objavljen tukaj."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, table_heading(data)},
      {:p, table_intro(data)},
      {:table, ["Cena in trgovina", "Karta", "Št."], table_rows(data)},
      {:note, price_note(data.basis)},
      {:h2, "Kaj pove seznam"},
      {:p, spread_sentence(data)},
      {:p, supply_sentence(data)},
      {:p, trend_sentence(data.trend)},
      {:h2, "Ocenjene karte"},
      {:p, graded_sentence(data.graded)},
      {:h2, "Kaj preveri pred nakupom"},
      {:list, checks(data)}
    ]
    |> Enum.flat_map(&List.wrap/1)
  end

  # The answer first: the dearest card of today's list, whose price it is, and
  # whose shops these are.
  defp lead(%{top: top, basis: basis}) do
    kind =
      case basis do
        :cardmarket -> "Najvišji trend na Cardmarketu ima"
        _shops -> "Najdražja posamezna karta na seznamu je"
      end

    "#{kind} #{top.name} iz seta #{top.set_name}: #{Format.price(top.price)}" <>
      shop_part(top) <> "." <> first_sentence(basis)
  end

  defp first_sentence(:cardmarket) do
    " Cene s seznama so trend na Cardmarketu: v naših podatkih danes ni " <>
      "posameznih kart, ki bi jih prodajala katera od trgovin, ki jih beremo."
  end

  defp first_sentence(:abroad) do
    " V naših podatkih danes ni posameznih kart slovenskih trgovin, zato so to " <>
      "cene trgovin v tujini, ki pošiljajo v Slovenijo; dostava ni všteta."
  end

  defp first_sentence(:shops) do
    " Cene so iz ponudb slovenskih trgovin."
  end

  defp table_heading(%{rows: rows}) when length(rows) >= @table, do: "Deset najdražjih kart"
  defp table_heading(_fewer), do: "Najdražje karte"

  defp table_intro(%{basis: :cardmarket, rows: rows}) do
    "Tabela kaže " <>
      card_count(length(rows)) <>
      " seznama po trendu na Cardmarketu. To je ocena vrednosti karte, ne cena, " <>
      "ki jo kdo zahteva."
  end

  defp table_intro(%{rows: rows}) do
    "Tabela kaže " <>
      card_count(length(rows)) <>
      " seznama. Cena velja v trgovini, navedeni ob njej; druge trgovine lahko " <>
      "zahtevajo drugo ceno."
  end

  defp card_count(1), do: "edino karto"
  defp card_count(2), do: "obe karti"

  defp card_count(count) when count < @table,
    do: "vse #{count} #{ArticleText.plural(count, ["kart", "karta", "karti", "karte"])}"

  defp card_count(_count), do: "prvih #{@table} kart"

  defp table_rows(data) do
    data.rows
    |> Enum.take(@table)
    |> Enum.map(fn row ->
      [
        offer_cell(row),
        card_cell(data.region, row) <> " · " <> ArticleText.link(row.set_name, row.set_path),
        number_cell(row)
      ]
    end)
  end

  # One cell per price: what the figure is and whose shop it is.
  defp offer_cell(%{shop_name: nil, price: price}) do
    "#{price_or_missing(price)} trend na Cardmarketu, brez dostave"
  end

  defp offer_cell(%{shop_name: shop, shop_country: nil, price: price}) do
    "#{price_or_missing(price)} brez dostave · #{shop}"
  end

  defp offer_cell(%{shop_name: shop, shop_country: country, price: price}) do
    "#{price_or_missing(price)} brez dostave · #{shop}, #{country}"
  end

  defp number_cell(%{number: number}) when is_binary(number) and number != "", do: number
  defp number_cell(_no_number), do: "—"

  defp price_note(:cardmarket) do
    "Cene so trend na Cardmarketu v evrih; niso cena v trgovini."
  end

  defp price_note(:abroad) do
    "V tabeli so cene trgovin v tujini brez dostave. Koliko stane dostava, piše pri " <>
      "vsaki ponudbi na strani karte."
  end

  defp price_note(:shops) do
    "Cena je cena posamezne ponudbe; dostava je navedena ob ponudbi na strani karte."
  end

  defp spread_sentence(%{basis: :cardmarket, rows: [only]}) do
    "Na seznamu je danes ena karta, #{only.name} iz seta #{only.set_name}, s " <>
      "trendom na Cardmarketu #{price_or_missing(only.price)}; razpona cen zato ni."
  end

  defp spread_sentence(%{rows: [only]}) do
    "Na seznamu je danes ena karta, #{only.name} iz seta #{only.set_name}, za " <>
      "#{price_or_missing(only.price)}; razpona cen zato ni."
  end

  defp spread_sentence(%{basis: :cardmarket, top: top, last: last}) do
    "Trendi na Cardmarketu na seznamu se gibljejo od #{Format.price(last.price)} " <>
      "(#{last.name}) do #{Format.price(top.price)} (#{top.name})."
  end

  defp spread_sentence(%{top: top, last: last}) do
    "Cene na seznamu se gibljejo od #{Format.price(last.price)} " <>
      "(#{last.name}) do #{Format.price(top.price)} (#{top.name})."
  end

  defp supply_sentence(%{basis: :cardmarket}) do
    "Na seznamu ni ponudbe nobene trgovine: vse cene so trend na Cardmarketu."
  end

  defp supply_sentence(%{shops: []}) do
    "Danes nobena trgovina, ki jo beremo, nima teh kart na zalogi, zato na seznamu " <>
      "ni ponudbe nobene trgovine."
  end

  defp supply_sentence(%{many_shops: many, rows: rows, shops: shops}) do
    [
      "Vse ponudbe so " <>
        shop_source(shops) <> ": " <> names(shops) <> "." <> more_shops(many, length(rows))
    ]
    |> then(&[list_sentence(length(rows)) | &1])
    |> Enum.reject(&(&1 == ""))
    |> Enum.join(" ")
  end

  defp shop_source([_one]), do: "iz te trgovine"
  defp shop_source(_shops), do: "iz teh trgovin"

  defp list_sentence(1), do: ""

  defp list_sentence(count) do
    "Na seznamu " <>
      ArticleText.plural(count, ["je", "je", "sta", "so"]) <>
      " #{Format.number(count)} " <>
      ArticleText.plural(count, ["kart", "karta", "karti", "karte"]) <> "."
  end

  defp names([one]), do: one

  defp names(shops) do
    {first, [last]} = Enum.split(shops, -1)
    Enum.join(first, ", ") <> " in " <> last
  end

  defp more_shops(0, 1), do: " Karte danes ne prodaja več kot ena trgovina."
  defp more_shops(0, 2), do: " Nobene od obeh kart danes ne prodaja več kot ena trgovina."
  defp more_shops(0, _total), do: " Nobene od teh kart danes ne prodaja več kot ena trgovina."
  defp more_shops(1, 1), do: ""
  defp more_shops(1, _total), do: " Ponudbo v več kot eni trgovini ima le ena karta."

  defp more_shops(count, total),
    do: " Ponudbo v več kot eni trgovini ima le #{count} od #{total} kart."

  defp trend_sentence(%{count: 0}) do
    "Za nobeno od kart na seznamu ni trenda na Cardmarketu, zato jih s tržno ceno " <>
      "ne moremo primerjati."
  end

  defp trend_sentence(%{count: 1, total: 1}) do
    "Trend na Cardmarketu ima edina karta na seznamu. Velja za vse jezike in " <>
      "stanja kart, zato se lahko razlikuje od cene v trgovini."
  end

  defp trend_sentence(%{count: total, total: total}) do
    "Trend na Cardmarketu imajo vse karte na seznamu. Velja za vse jezike in " <>
      "stanja kart, zato se lahko razlikuje od cene v trgovini."
  end

  defp trend_sentence(%{count: count, total: total}) do
    "Trend na Cardmarketu ima #{count} od #{total} kart. Velja za vse " <>
      "jezike in stanja kart, zato se lahko razlikuje od cene v trgovini."
  end

  defp graded_sentence(%{count: 0}) do
    "Med ponudbami, ki jih beremo, ni ocenjenih kart."
  end

  defp graded_sentence(%{count: count}) do
    "Med ponudbami, ki jih beremo, " <>
      ArticleText.plural(count, ["je", "je", "sta", "so"]) <>
      " #{count} " <>
      ArticleText.plural(count, [
        "ocenjenih ponudb",
        "ocenjena ponudba",
        "ocenjeni ponudbi",
        "ocenjene ponudbe"
      ]) <> "."
  end

  defp checks(data) do
    [
      price_check(data.basis),
      "Stanje karte (npr. Near Mint) je pri ponudbi na strani karte, kadar ga " <>
        "trgovina navaja.",
      customs_bullet(data),
      data.value_path &&
        "Koliko so vredne posamezne karte in kako preveriš svojo, piše v " <>
          ArticleText.link("članku o vrednosti kart", data.value_path) <> "."
    ]
    |> Enum.reject(&is_nil/1)
  end

  # Customs only matters for a price from a shop abroad.
  defp customs_bullet(%{basis: :abroad, shops_path: path}) when is_binary(path) do
    "Carina ni v ceni; kdaj se plača pri nakupu zunaj EU, piše v " <>
      ArticleText.link("pregledu trgovin", path) <> "."
  end

  defp customs_bullet(_data), do: nil

  defp price_check(:cardmarket) do
    "Cena v tabeli je trend na Cardmarketu, ne cena, ki jo za karto zahteva trgovina."
  end

  defp price_check(:abroad) do
    "Cena v tabeli je brez dostave: dostava iz tujine se plača posebej in je navedena " <>
      "na strani karte."
  end

  defp price_check(:shops) do
    "Cena v tabeli je cena posamezne ponudbe; dostava je navedena ob ponudbi na " <>
      "strani karte."
  end

  defp shop_part(%{shop_name: nil}), do: ""
  defp shop_part(%{shop_name: shop, shop_country: nil}), do: " v trgovini #{shop}"

  defp shop_part(%{shop_name: shop, shop_country: country}),
    do: " v trgovini #{shop} (#{country})"

  defp price_or_missing(%Decimal{} = price), do: Format.price(price)
  defp price_or_missing(_missing), do: "ni podatka"
end
