defmodule TcgCheapWeb.Articles.Slovenia.BoosterPrices do
  @moduledoc """
  Slovenia's "Koliko stane Pokémon booster?": today's cheapest booster packs
  for Slovenia, what delivery adds to a single pack, and the current set's
  bundle, Elite Trainer Box and Booster Box.

  Every figure is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for the
  region's market: the same cached read the guide's booster price page uses.
  A domestic shop's price is its item price, without delivery; a shop abroad's
  price includes delivery to Slovenia. The two bases never share a column or
  a sentence, and each price names its basis and its shop (and, abroad, its
  country) in the same cell.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, Kinds, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The larger packages a buyer compares with single packs, in the order the
  # table shows them.
  @box_order %{booster_bundle: 0, elite_trainer_box: 1, booster_box: 2}

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "koliko-stane-pokemon-booster"

  @impl true
  def title(_data), do: "Koliko stane Pokémon booster?"

  @impl true
  def description(nil) do
    "Koliko stane Pokémon booster v Sloveniji: današnje cene po setih, cena z " <>
      "dostavo in brez nje ter cene boxov."
  end

  def description(%{domestic: domestic, abroad: abroad}) do
    case domestic || abroad do
      %{name: name, domestic: %{cheapest: offer, count: count}} ->
        "Booster #{name} stane danes v slovenski trgovini #{starting(offer, count)} " <>
          "brez dostave. Cene boosterjev po setih."

      %{name: name, abroad: %{cheapest: offer, count: count}} ->
        "Booster #{name} stane danes z dostavo v Slovenijo #{starting(offer, count)}. " <>
          "Cene boosterjev po setih in cene boxov."

      _none ->
        "V naših podatkih danes nobena trgovina, ki jo primerjamo, nima boosterja " <>
          "v ponudbi. Kje ga iskati in kaj preveriti pred nakupom."
    end
  end

  def description(_no_offers) do
    "Koliko stane Pokémon booster v Sloveniji: današnje cene po setih, cena z " <>
      "dostavo in brez nje ter cene boxov."
  end

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same read, or none.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :cheapest_summary)}

  @impl true
  def data(region, _now) do
    market = region.market
    page = BoosterGuide.guide(market)
    rows = Enum.map(page.boosters, &booster_row(region, &1, market))

    %{
      today: page.today,
      cheapest_summary: page.cheapest,
      rows: rows,
      cheapest: Enum.min_by(rows, &row_price/1, Decimal, fn -> nil end),
      domestic:
        rows
        |> Enum.filter(& &1.domestic)
        |> Enum.min_by(& &1.domestic.cheapest.price, Decimal, fn -> nil end),
      abroad:
        rows
        |> Enum.filter(& &1.abroad)
        |> Enum.min_by(& &1.abroad.cheapest.price, Decimal, fn -> nil end),
      current: page.latest && page.latest.set,
      packs: pack_block(page.latest, market),
      boxes: boxes(region, page),
      products_path: Paths.page_path(region, :products),
      shops_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  # The cheapest booster of the table: the domestic item price over a delivered
  # one when both exist, so the answer names the price a buyer pays at home.
  defp row_price(%{domestic: %{cheapest: %{price: price}}}), do: price
  defp row_price(%{abroad: %{cheapest: %{price: price}}}), do: price

  defp booster_row(region, summary, market) do
    prices = summary.verdict.shop_prices
    {home, away} = Enum.split_with(prices, &Shops.domestic?(&1.shop, market))

    %{
      name: summary.product.set_name,
      product: summary.product.name,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      domestic: range(home, market),
      abroad: range(away, market, summary.verdict.cheapest),
      shops: length(prices)
    }
  end

  # The cheapest and dearest offer of one basis, each with its shop.
  defp range(prices, market, cheapest_offer \\ nil)

  defp range([], _market, _cheapest_offer), do: nil

  defp range(prices, market, cheapest_offer) do
    cheapest = Enum.min_by(prices, & &1.price, Decimal, fn -> nil end)
    dearest = Enum.max_by(prices, & &1.price, Decimal, fn -> nil end)

    %{
      cheapest: offer(cheapest, market, cheapest_offer),
      dearest: offer(dearest, market, nil),
      count: length(prices)
    }
  end

  defp offer(nil, _market, _cheapest_offer), do: nil

  defp offer(%{shop: key, price: price}, market, cheapest_offer) do
    domestic? = Shops.domestic?(key, market)

    %{
      price: price,
      shop: Shops.name(key),
      country: if(domestic?, do: nil, else: country(key)),
      domestic?: domestic?,
      item_price: item_price(cheapest_offer, key)
    }
  end

  defp country(key), do: Format.ships_from(key)

  # The item price of the same offer, when that offer is the row's overall
  # cheapest (only then does the read carry it).
  defp item_price(%{shop: key, item_price: %Decimal{} = item}, key), do: item
  defp item_price(_offer, _key), do: nil

  # The current set's single pack and its 3-pack blister: the two rows that
  # show what one delivery spread over three packs changes.
  defp pack_block(%{products: products}, market) do
    single = Enum.find(products, &(&1.type == :booster))
    blister = Enum.find(products, &(&1.type == :three_pack))

    case {single, blister} do
      {nil, nil} -> nil
      {single, blister} -> %{single: pack_row(single, market), blister: pack_row(blister, market)}
    end
  end

  defp pack_block(_no_latest_set, _market), do: nil

  defp pack_row(nil, _market), do: nil

  defp pack_row(row, market) do
    offer = row.verdict.cheapest
    key = offer.shop

    %{
      name: row.product.name,
      price: offer.price,
      shop: Shops.name(key),
      country: if(Shops.domestic?(key, market), do: nil, else: country(key)),
      domestic?: Shops.domestic?(key, market),
      item_price: Map.get(offer, :item_price),
      per_pack: row.cheapest_per_pack
    }
  end

  # The newest set's bundle, Elite Trainer Box and Booster Box in stock: the
  # guide's own rows, so the article and the product pages price the same.
  # Each basis keeps its own cheapest offer, so no row sets a domestic item
  # price against a delivered one.
  defp boxes(region, %{latest: %{products: products}}) do
    products
    |> box_rows()
    |> Enum.sort_by(&Map.fetch!(@box_order, &1.product.kind))
    |> Enum.map(fn row ->
      %{
        name: Kinds.label(row.product.kind),
        path: Paths.page_path(region, {:product, row.product.slug}),
        domestic: box_offer(row.domestic),
        abroad: box_offer(row.abroad)
      }
    end)
  end

  defp boxes(_region, _no_latest_set), do: []

  defp box_offer(nil), do: nil

  defp box_offer(%{shop: key, price: price}) do
    %{price: price, shop: Shops.name(key), country: country(key)}
  end

  # The bundle and the Elite Trainer Box, plus one Booster Box: the whole box
  # when its contents say so, otherwise the box the most shops carry, so a
  # single-shop half box does not stand beside the box as a second price.
  defp box_rows(products) do
    bundle_and_etb =
      Enum.filter(products, &(&1.product.kind in [:booster_bundle, :elite_trainer_box]))

    whole_box =
      BoosterGuide.booster_box(products) ||
        products
        |> Enum.filter(&(&1.product.kind == :booster_box))
        |> Enum.max_by(&length(&1.verdict.shop_prices), fn -> nil end)

    bundle_and_etb ++ List.wrap(whole_box)
  end

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead,
       "V naših podatkih danes nobena trgovina, ki jo primerjamo, nima booster " <>
         "paketka v ponudbi. Ko se pojavi, bo cena objavljena tukaj."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data.domestic, data.abroad)},
      {:h2, "Cene boosterjev po setih"},
      {:p,
       "Tabela kaže za vsak set najnižjo ceno booster paketka doma brez dostave " <>
         "in v tujini z dostavo, vsako s trgovino, v kateri je."},
      {:table, ["Cena in trgovina", "Set"], booster_rows(data)},
      spread_block(data),
      delivery_section(data),
      {:h2, "Box, bundle in Elite Trainer Box"},
      boxes_section(data),
      {:p,
       "Vse izdelke in ponudbe posameznih trgovin najdeš na " <>
         ArticleText.link("seznamu izdelkov", data.products_path) <> "."},
      links(data),
      {:h2, "Kaj preveri pred nakupom"},
      {:list,
       [
         "Cene so današnje; pred nakupom preveri zalogo na strani izdelka.",
         "Vse cene v tabelah so za angleške boosterje.",
         data.shops_path &&
           "Carina ni v ceni z dostavo; kdaj se plača pri nakupu zunaj EU, " <>
             "piše v " <> ArticleText.link("pregledu trgovin", data.shops_path) <> "."
       ]}
    ]
    |> Enum.flat_map(&List.wrap/1)
  end

  # The answer first: whose price it is, and whether delivery is in it.
  defp lead(%{name: name, domestic: %{cheapest: offer, count: count}}, abroad) do
    "V slovenski trgovini je danes najcenejši booster paketek #{name} " <>
      "#{starting(offer, count)} v trgovini #{offer.shop}. Cena je brez dostave." <>
      if(abroad, do: " Cene iz tujine z dostavo so v tabeli.", else: "")
  end

  defp lead(_no_domestic, %{name: name, abroad: %{cheapest: offer, count: count}}) do
    "V naših podatkih danes nobena od slovenskih trgovin, ki jih primerjamo, nima " <>
      "booster paketka v ponudbi. Najceneje ga dobiš v tujini: #{name} " <>
      "#{starting(offer, count)} z dostavo v Slovenijo, v trgovini #{offer.shop} " <>
      "(#{offer.country})." <> freight(offer)
  end

  # "od" only when the reader is choosing among several offers of that basis.
  defp starting(offer, count) when count > 1, do: "od #{Format.price(offer.price)}"
  defp starting(offer, _one), do: "za #{Format.price(offer.price)}"

  defp freight(%{item_price: %Decimal{} = item, price: price}) do
    if Decimal.gt?(price, item),
      do: " Sam paketek stane #{Format.price(item)}; v ceni je tudi dostava.",
      else: ""
  end

  defp freight(_offer), do: ""

  # One set, two bases: show each basis' own span and name its shops.
  defp spread_block(%{rows: []}), do: nil

  defp spread_block(%{rows: [row | _]}) do
    if row.shops < 2 do
      {:p,
       "Pri setu #{row.name} je danes samo ena ponudba, zato primerjave med " <>
         "trgovinami ni."}
    else
      {:p,
       [domestic_spread(row), abroad_spread(row)]
       |> Enum.reject(&(&1 == ""))
       |> Enum.join(" ")}
    end
  end

  defp domestic_spread(%{name: name, domestic: %{count: _, cheapest: _, dearest: _} = range}) do
    cond do
      range.count == 1 ->
        "V slovenski trgovini stane #{name} brez dostave " <>
          "#{Format.price(range.cheapest.price)} (#{range.cheapest.shop})."

      Decimal.eq?(range.cheapest.price, range.dearest.price) ->
        "V slovenskih trgovinah stane #{name} brez dostave " <>
          "#{Format.price(range.cheapest.price)} (#{range.cheapest.shop} in " <>
          "#{range.dearest.shop})."

      true ->
        "V slovenskih trgovinah stane #{name} brez dostave od " <>
          "#{Format.price(range.cheapest.price)} (#{range.cheapest.shop}) do " <>
          "#{Format.price(range.dearest.price)} (#{range.dearest.shop})."
    end
  end

  defp domestic_spread(_no_domestic), do: ""

  defp abroad_spread(%{name: name, abroad: %{count: _, cheapest: _, dearest: _} = range}) do
    cond do
      range.count == 1 ->
        "V tujini stane #{name} z dostavo #{Format.price(range.cheapest.price)} " <>
          "(#{range.cheapest.shop}, #{range.cheapest.country})."

      Decimal.eq?(range.cheapest.price, range.dearest.price) ->
        "V tujini stane #{name} z dostavo #{Format.price(range.cheapest.price)} " <>
          "(#{range.cheapest.shop}, #{range.cheapest.country} in " <>
          "#{range.dearest.shop}, #{range.dearest.country})."

      true ->
        "V tujini stane #{name} z dostavo od #{Format.price(range.cheapest.price)} " <>
          "(#{range.cheapest.shop}, #{range.cheapest.country}) do " <>
          "#{Format.price(range.dearest.price)} (#{range.dearest.shop}, " <>
          "#{range.dearest.country}); del razlike je dostava."
    end
  end

  defp abroad_spread(_abroad_only), do: ""

  defp booster_rows(data) do
    Enum.map(data.rows, fn row ->
      [offer_cell(row.domestic, row.abroad), ArticleText.link(row.name, row.path)]
    end)
  end

  # One cell per row: each price with its basis and shop, so no row sets a
  # domestic item price against a delivered one without saying which is which.
  defp offer_cell(domestic, abroad) do
    [domestic_part(domestic), abroad_part(abroad)] |> Enum.join("; ")
  end

  defp domestic_part(nil), do: "doma: ni v ponudbi"
  defp domestic_part(%{cheapest: offer}), do: domestic_part(offer)
  defp domestic_part(offer), do: "doma: #{Format.price(offer.price)} brez dostave · #{offer.shop}"

  defp abroad_part(nil), do: "v tujini: ni v ponudbi"
  defp abroad_part(%{cheapest: offer}), do: abroad_part(offer)

  defp abroad_part(offer),
    do: "v tujini: #{Format.price(offer.price)} z dostavo · #{offer.shop}, #{offer.country}"

  # What one delivery does to the price of one pack, then of three. Only a
  # pack from abroad pays the freight, so a domestic pack stays out of it.
  defp delivery_section(%{packs: nil}), do: []

  defp delivery_section(%{packs: packs}) do
    case delivery_blocks(packs) do
      [] -> []
      blocks -> [{:h2, "Dostava podraži posamezen paketek"} | blocks]
    end
  end

  defp delivery_blocks(packs) do
    [
      pack_sentence(packs[:single], &single_sentence/1),
      pack_sentence(packs[:blister], &blister_sentence/1)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp pack_sentence(nil, _sentence), do: nil
  defp pack_sentence(%{domestic?: true}, _sentence), do: nil
  defp pack_sentence(pack, sentence), do: sentence.(pack)

  defp single_sentence(single) do
    {:p,
     "Dostava se pri enem paketku plača v celoti: #{single.name} stane z dostavo " <>
       "#{Format.price(single.price)} v trgovini #{single.shop} (#{single.country})." <>
       item_part(single)}
  end

  defp item_part(%{item_price: %Decimal{} = item, price: price}) do
    if Decimal.gt?(price, item),
      do: " Sam paketek stane #{Format.price(item)}; v ceni je tudi dostava.",
      else: ""
  end

  defp item_part(_pack), do: ""

  defp blister_sentence(blister) do
    {:p,
     "Več paketkov v enem izdelku razdeli dostavo med več kosov: #{blister.name} " <>
       "stane z dostavo #{Format.price(blister.price)} v trgovini #{blister.shop} " <>
       "(#{blister.country})" <> per_pack(blister) <> "."}
  end

  defp per_pack(%{per_pack: %Decimal{} = per_pack}),
    do: ", to je #{Format.price(per_pack)} na paketek"

  defp per_pack(_pack), do: ""

  defp boxes_section(%{boxes: []}) do
    {:p,
     "Za ta set danes nobena trgovina nima v ponudbi booster bundla, Elite Trainer " <>
       "Boxa ali booster boxa."}
  end

  defp boxes_section(%{boxes: boxes, current: current}) do
    [
      {:p,
       "Pri aktualnem setu #{current} so v ponudbi tudi večji izdelki. V tabeli je " <>
         "za vsakega najnižja cena doma brez dostave in v tujini z dostavo, vsaka " <>
         "s trgovino."},
      {:table, ["Cena in ponudba", "Izdelek"],
       Enum.map(boxes, fn row ->
         [offer_cell(row.domestic, row.abroad), ArticleText.link(row.name, row.path)]
       end)}
    ]
  end

  defp links(data) do
    parts =
      [
        data.shops_path &&
          "Kje kupovati in kateri pogoji dostave veljajo, piše v " <>
            ArticleText.link("pregledu trgovin", data.shops_path) <> "."
      ]
      |> Enum.reject(&is_nil/1)

    case parts do
      [] -> nil
      parts -> {:p, Enum.join(parts, " ")}
    end
  end
end
