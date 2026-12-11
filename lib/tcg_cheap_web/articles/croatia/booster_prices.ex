defmodule TcgCheapWeb.Articles.Croatia.BoosterPrices do
  @moduledoc """
  Croatia's "Koliko košta Pokémon booster?": today's cheapest booster in every
  set the market's shops have in stock, the newest set's bundle, Elite Trainer
  Box and whole Booster Box, and what a pack costs inside a multi-pack
  product.

  Every number is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market: the same cached read the guide's booster page uses, so the
  article and the product page print one price. The two sides are never mixed:
  a domestic shop's price is its item price, "bez dostave", and a shop abroad's
  is its price with delivery to Croatia, "s dostavom iz <country>", worded as
  the Croatian product page words it (`TcgCheap.Countries`). The article leads
  with the domestic price when there is one, gives the cheapest abroad as a
  separate labelled figure, and prints no range across the two.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The three product forms in the order a buyer reads them.
  @form_order [:elite_trainer_box, :booster_bundle, :booster_box]
  @form_names %{
    elite_trainer_box: "Elite Trainer Box",
    booster_bundle: "bundle",
    booster_box: "kutija"
  }
  @box_order @form_order |> Enum.with_index() |> Map.new()

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "koliko-kosta-pokemon-booster"

  @impl true
  def title(_data), do: "Koliko košta Pokémon booster u Hrvatskoj?"

  @impl true
  def description(nil) do
    "Cijene Pokémon boostera u trgovinama koje dostavljaju u Hrvatsku: paketić po setu, " <>
      "Elite Trainer Box, bundle i kutija, i što cijena uključuje."
  end

  def description(%{cheapest_domestic: %{set: set, price: price}}) do
    "Booster iz seta #{set} stoji danas u hrvatskoj trgovini od #{Format.price(price)}, " <>
      "bez dostave. Cijene boostera, ETB-ova i kutija."
  end

  def description(%{cheapest_abroad: %{set: set, price: price}}) do
    "Najniža cijena boostera iz inozemstva je #{Format.price(price)} s dostavom u " <>
      "Hrvatsku, za set #{set}. Cijene boostera, ETB-ova i kutija."
  end

  def description(_no_offers), do: description(nil)

  # The page prints today's prices; the day they were read is the page's date.
  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's stock, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: a domestic shop's price, which needs no delivery
  # label. A price from abroad would read as a shelf price there, so the
  # leaflet is left plain instead.
  @impl true
  def cover(data), do: Map.get(data, :cover)

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    newest = page.latest && page.latest.set
    boosters = booster_rows(region, page.boosters)

    %{
      today: page.today,
      cheapest: page.cheapest,
      newest: newest,
      boosters: boosters,
      cheapest_domestic: cheapest_side(boosters, :domestic),
      cheapest_abroad: cheapest_side(boosters, :abroad),
      products: product_rows(region, page),
      per_pack: per_pack(region, page),
      english?: english_only?(page.boosters),
      products_path: Paths.page_path(region, :products),
      cover: cover_leaflet(region, page.cheapest)
    }
  end

  # The cheapest offer of a set on one side of the market, with the shop, how
  # many shops on that side have it, and, abroad, the country wording the
  # product page prints beside the price.
  defp best(region, %{verdict: verdict}) do
    %{
      domestic: side(verdict.shop_prices, region, :domestic),
      abroad: side(verdict.shop_prices, region, :abroad)
    }
  end

  defp side(prices, region, side) do
    offers =
      Enum.filter(prices, fn %{shop: shop} ->
        domestic?(shop, region) == (side == :domestic)
      end)

    case Enum.min_by(offers, & &1.price, Decimal, fn -> nil end) do
      nil ->
        nil

      %{shop: shop, price: price} ->
        %{
          shop: Shops.name(shop),
          price: price,
          country: if(side == :abroad, do: delivered_from(shop)),
          count: length(offers)
        }
    end
  end

  defp domestic?(shop, region), do: Shops.domestic?(shop, region.market)

  # The Croatian product page's own wording for a delivery from that country.
  defp delivered_from(shop) do
    with {:ok, %{country: code}} <- Shops.fetch(shop),
         {:ok, country} <- Countries.fetch(code) do
      country.delivered_from()
    else
      _unknown_shop -> "s dostavom u Hrvatsku"
    end
  end

  defp cheapest_side(rows, side) do
    rows
    |> Enum.flat_map(fn row ->
      case row[side] do
        nil -> []
        offer -> [Map.put(offer, :set, row.set)]
      end
    end)
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  defp booster_rows(region, summaries) do
    for summary <- summaries, summary.verdict.cheapest do
      row(
        summary,
        region,
        summary.product.name,
        summary.product.set_name,
        Paths.page_path(region, {:product, summary.product.slug})
      )
    end
  end

  defp row(summary, region, name, set, path) do
    best = best(region, summary)
    chosen = cheapest(best)

    Map.merge(best, %{
      name: name,
      set: set,
      path: path,
      price: chosen.price,
      shop: chosen.shop,
      note: price_note(chosen)
    })
  end

  # The row prints the cheapest offer on stock, whichever side of the market
  # it is, and says which side that is. The same rule ranks the product page.
  defp cheapest(%{domestic: nil, abroad: abroad}), do: abroad
  defp cheapest(%{domestic: domestic, abroad: nil}), do: domestic

  defp cheapest(%{domestic: domestic, abroad: abroad}) do
    if Decimal.compare(domestic.price, abroad.price) == :gt, do: abroad, else: domestic
  end

  defp price_note(%{country: nil}), do: "bez dostave"
  defp price_note(%{country: delivered}), do: delivered

  # The newest set's bundle, its own Elite Trainer Box and its whole Booster
  # Box: one row per product form, at the price of the side that has it. A
  # half box or a case is never a "kutija" here (`BoosterGuide.booster_box/1`).
  defp product_rows(region, %{latest: %{products: products}}) do
    box = BoosterGuide.booster_box(products)

    products
    |> Enum.filter(&(&1.type in [:booster_bundle, :elite_trainer_box]))
    |> Enum.concat(if(box && box.cheapest, do: [box], else: []))
    |> Enum.uniq_by(& &1.product.id)
    |> Enum.sort_by(&Map.fetch!(@box_order, &1.type))
    |> Enum.map(fn product ->
      product
      |> row(
        region,
        product_name(product),
        product.product.set_name,
        Paths.page_path(region, {:product, product.product.slug})
      )
      |> Map.put(:form, product.type)
    end)
  end

  defp product_rows(_region, _no_latest_set), do: []

  # A whole box says how many packs it holds; the name alone does not always.
  defp product_name(%{type: :booster_box, boosters: packs} = product) when is_integer(packs),
    do: "#{product.product.name} (#{packs(packs)})"

  defp product_name(product), do: product.product.name

  # The table's heading names the forms it holds, so it never promises a whole
  # box the newest set has none of on stock.
  defp products_heading([]), do: "Elite Trainer Box, bundle i kutija"

  defp products_heading(products) do
    types = MapSet.new(products, & &1.form)

    @form_order
    |> Enum.filter(&MapSet.member?(types, &1))
    |> Enum.map(&Map.fetch!(@form_names, &1))
    |> join_and()
    |> upcase_first()
  end

  defp join_and([]), do: ""
  defp join_and([one]), do: one
  defp join_and([first, second]), do: first <> " i " <> second

  defp join_and([first, second | rest]),
    do: first <> ", " <> join_and([second | rest])

  defp upcase_first(<<first::utf8, rest::binary>>), do: String.upcase(<<first::utf8>>) <> rest

  # A pack inside a multi-pack product against a loose pack of the same set.
  # Only two offers of the same side are compared: a domestic item price
  # against an abroad delivered one would read as a price difference that is
  # really delivery.
  defp per_pack(region, %{latest: %{set: set, products: products}}) when is_binary(set) do
    loose = loose_pack(products)
    multi = multi_pack(products)

    if loose && multi && same_side?(loose.shop, multi.verdict.cheapest.shop, region) do
      per_pack_row(region, set, loose, multi)
    end
  end

  defp per_pack(_region, _no_latest_set), do: nil

  # The loose pack of the newest set: its cheapest offer and the shop it is in.
  defp loose_pack(products) do
    Enum.find_value(products, fn product ->
      (product.type == :booster and product.cheapest) &&
        %{price: product.cheapest, shop: product.verdict.cheapest.shop}
    end)
  end

  # The multi-pack whose pack works out cheapest, among those whose pack count
  # the catalogue knows.
  defp multi_pack(products) do
    products
    |> Enum.filter(
      &(&1.type != :booster and not is_nil(&1.cheapest) and
          not is_nil(&1.cheapest_per_pack))
    )
    |> Enum.min_by(& &1.cheapest_per_pack, Decimal, fn -> nil end)
  end

  defp same_side?(loose_shop, multi_shop, region),
    do: domestic?(loose_shop, region) == domestic?(multi_shop, region)

  defp per_pack_row(region, set, loose, multi) do
    %{
      set: set,
      loose_price: loose.price,
      loose_shop: Shops.name(loose.shop),
      name: multi.product.name,
      path: Paths.page_path(region, {:product, multi.product.slug}),
      shop: Shops.name(multi.verdict.cheapest.shop),
      price: multi.cheapest,
      per_pack: multi.cheapest_per_pack,
      packs: multi.boosters,
      domestic?: domestic?(loose.shop, region)
    }
  end

  # The catalogue records the English edition only; say so rather than let a
  # buyer guess whether a row is the German print of the same set.
  defp english_only?(summaries) when summaries != [],
    do: Enum.all?(summaries, &(&1.product.edition == :en))

  defp english_only?(_no_boosters), do: false

  defp cover_leaflet(region, %{verdict: %{cheapest: %{shop: shop}}} = summary) do
    if domestic?(shop, region), do: %{cheapest: summary}
  end

  defp cover_leaflet(_region, _no_cheapest), do: nil

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead, "Danas nijedna trgovina koja dostavlja u Hrvatsku nema booster na stanju."},
      {:h2, "Što cijena uključuje"},
      {:p, method_sentence()}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Cijene boostera po setu"},
      {:p,
       "Tablica pokazuje najnižu cijenu jednog paketića na stanju. Uz cijenu piše " <>
         "trgovina i je li dostava uračunata. Prednarudžbe ne ulaze."},
      {:table, ["Set", "Cijena i dostava", "Trgovina"], booster_table(data)},
      (data.english? && {:note, "Svi boosteri u tablici su engleskog izdanja."}) || false,
      {:h2, products_heading(data.products)},
      newest_block(data),
      product_block(data),
      {:h2, "Cijena po paketiću"},
      per_pack_block(data),
      {:h2, "Što cijena uključuje"},
      {:p, method_sentence()},
      {:p,
       "Sve proizvode koje trgovine danas imaju na stanju vidiš na " <>
         ArticleText.link("popisu proizvoda", data.products_path) <> "."}
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{cheapest_domestic: domestic, cheapest_abroad: abroad}) do
    domestic_sentence(domestic) <> abroad_sentence(domestic, abroad)
  end

  defp domestic_sentence(%{set: set, price: price, shop: shop, count: count}) do
    "Najjeftiniji Pokémon booster u hrvatskoj trgovini danas je #{set}: " <>
      "#{Format.price(price)} u trgovini #{shop}, bez dostave#{count_note(count)}."
  end

  defp domestic_sentence(nil), do: ""

  defp count_note(count) when count > 1,
    do:
      " (najniža od #{count} " <>
        ArticleText.plural(count, ["trgovine", "trgovine", "trgovina"]) <> ")"

  defp count_note(_one_or_none), do: ""

  defp abroad_sentence(_domestic, nil) do
    " Nijedna trgovina iz inozemstva koju pratimo danas nema booster na stanju."
  end

  defp abroad_sentence(nil, abroad) do
    "Nijedna hrvatska trgovina danas nema booster na stanju." <>
      abroad_sentence(:domestic, abroad)
  end

  defp abroad_sentence(_domestic, %{set: set, price: price, shop: shop, country: country}) do
    " Iz inozemstva je najjeftiniji #{set}: #{Format.price(price)} u trgovini #{shop}, " <>
      "#{country}."
  end

  defp booster_table(data) do
    Enum.map(data.boosters, fn row ->
      [ArticleText.link(row.name, row.path), price_cell(row), row.shop]
    end)
  end

  # The basis sits in the price cell, so a phone shows it without scrolling the
  # table sideways; the shop stays in the last cell.
  defp price_cell(row), do: "#{Format.price(row.price)}, #{row.note}"

  defp newest_block(%{newest: newest, products: products})
       when is_binary(newest) and products != [] do
    {:p,
     "Za najnoviji set, #{newest}, tablica ispod pokazuje cijenu cijelog proizvoda, ne paketića."}
  end

  defp newest_block(_no_products), do: false

  defp product_block(%{products: products}) when products != [] do
    {:table, ["Proizvod", "Cijena i dostava", "Trgovina"], product_table(products)}
  end

  defp product_block(_no_products) do
    {:p, "Za najnoviji set danas nema Elite Trainer Boxa, bundlea ni cijele kutije na stanju."}
  end

  defp product_table(products) do
    Enum.map(products, fn row ->
      [ArticleText.link(row.name, row.path), price_cell(row), row.shop]
    end)
  end

  defp per_pack_block(%{per_pack: nil}) do
    {:p,
     "Cijenu po paketiću ispisujemo samo za proizvode s poznatim brojem paketića, poput " <>
       "Blistera, i to kad su proizvod i pojedinačni paketić iz iste vrste trgovine: oba " <>
       "u hrvatskoj trgovini bez dostave ili oba u inozemstvu s dostavom u Hrvatsku."}
  end

  defp per_pack_block(%{per_pack: per}) do
    {:p,
     "U trgovini #{per.shop} proizvod " <>
       ArticleText.link(per.name, per.path) <>
       " stoji #{Format.price(per.price)} za #{packs(per.packs)}, pa paketić ispada " <>
       "#{Format.price(per.per_pack)}. Pojedinačni paketić istog seta stoji " <>
       "#{Format.price(per.loose_price)} u trgovini #{per.loose_shop}. " <>
       per_pack_basis(per.domestic?)}
  end

  defp per_pack_basis(true), do: "Oboje su cijene bez dostave."
  defp per_pack_basis(false), do: "Oboje su cijene s dostavom u Hrvatsku."

  defp packs(count),
    do: "#{count} #{ArticleText.plural(count, ["paketić", "paketića", "paketića"])}"

  defp method_sentence do
    "U tablicama je najniža ponuda na stanju, s naznakom je li dostava uračunata: cijene " <>
      "hrvatskih trgovina su bez dostave, cijene trgovina iz inozemstva s dostavom u " <>
      "Hrvatsku. Prednarudžbe ne ulaze."
  end
end
