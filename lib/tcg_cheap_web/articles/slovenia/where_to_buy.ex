defmodule TcgCheapWeb.Articles.Slovenia.WhereToBuy do
  @moduledoc """
  Slovenia's "Kje kupiti Pokémon karte v Sloveniji?": the domestic shops the
  guide compares, the sealed stock each reports today and the delivery terms it
  publishes, then the shops abroad that have sealed stock and deliver to
  Slovenia.

  Every count, stock figure and delivery price is today's, from
  TcgCheap.Sealed.ShopDirectory.directory/1 for the region's market. A shop
  with no matched offers has no stock data ("ni podatkov"), which is not the
  same as no stock ("ni na zalogi"). The stock count covers every sealed kind
  the guide matches, not only boosters. Delivery terms are recorded by hand, so
  the page says they may lag the shop's own page rather than dating them. The
  one fact outside the data is the customs rule and the link to the EU return
  rules, both sourced.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  # The EU member states, by the codes the shops' countries use. No country
  # field says this, so the customs block decides from this set whether any
  # listed shop is outside the EU.
  @eu ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE)

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "kje-kupiti-pokemon-karte"

  @impl true
  def title(_data), do: "Kje kupiti Pokémon karte v Sloveniji?"

  @impl true
  def description(nil) do
    "Kje kupiti Pokémon karte v Sloveniji: zaloga in pogoji dostave slovenskih " <>
      "trgovin ter trgovin v tujini, ki pošiljajo v Slovenijo."
  end

  def description(%{domestic_stock: stock, domestic_total: total}) when stock > 0 do
    "Danes " <>
      ArticleText.plural(stock, ["ima", "ima", "imata", "imajo"]) <>
      " zalogo #{Format.number(stock)} od #{Format.number(total)} slovenskih trgovin. " <>
      "Pogoji dostave domačih trgovin in trgovin v tujini."
  end

  def description(%{domestic_known: 0, domestic_total: total}) do
    "Za nobeno od #{Format.number(total)} slovenskih trgovin nimamo podatkov o " <>
      "zalogi. Pogoji dostave domačih trgovin in trgovin v tujini."
  end

  def description(%{domestic_known: known, domestic_total: total}) when known == total do
    "Danes nobena od #{Format.number(total)} slovenskih trgovin nima zapečatenega " <>
      "izdelka na zalogi. Pogoji dostave domačih trgovin in trgovin v tujini."
  end

  def description(%{domestic_known: known, domestic_total: total}) do
    "Danes zaloge ne kaže nobena slovenska trgovina s podatki (#{Format.number(known)} " <>
      "od #{Format.number(total)}). Pogoji dostave domačih trgovin in trgovin v tujini."
  end

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)
    shops = directory.shops
    abroad = directory.abroad
    stock_shops = Enum.filter(shops, &(&1.sealed.in_stock > 0))

    %{
      today: directory.on,
      domestic_total: length(shops),
      domestic_known: Enum.count(shops, &(&1.sealed.offers > 0)),
      domestic_stock: length(stock_shops),
      stock_shops: Enum.map(stock_shops, & &1.name),
      shops: Enum.map(shops, &shop_row/1),
      free_delivery: for(shop <- shops, shop.free_shipping_from, do: free_row(shop)),
      pickups:
        for(shop <- shops, shop.pickup_city, do: shop.name <> " (" <> shop.pickup_city <> ")"),
      abroad_total: length(abroad),
      abroad_stock: Enum.count(abroad, &(&1.sealed.in_stock > 0)),
      abroad_rows:
        abroad
        |> Enum.filter(&(&1.sealed.in_stock > 0))
        |> Enum.sort_by(&{-&1.sealed.in_stock, &1.name})
        |> Enum.map(&abroad_row/1),
      outside_eu: outside_eu(abroad),
      cards_path: Paths.page_path(region, :cards),
      booster_path: Paths.page_path(region, {:article, :booster_prices}),
      value_path: Paths.page_path(region, {:article, :card_value}),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The countries outside the EU that the directory lists, worded as a shop
  # there ships ("iz Velike Britanije"); empty when every listed shop is in
  # the EU, and then the customs block does not print.
  defp outside_eu(abroad) do
    abroad
    |> Enum.reject(&(&1.country in @eu))
    |> Enum.uniq_by(& &1.country)
    |> Enum.map(&Format.ships_from(&1.key))
  end

  defp shop_row(shop) do
    %{
      name: shop.name,
      stock: stock_cell(shop.sealed),
      delivery: shop.shipping_from
    }
  end

  defp stock_cell(%{offers: 0}), do: "ni podatkov"
  defp stock_cell(%{in_stock: 0}), do: "ni na zalogi"
  defp stock_cell(%{in_stock: count}), do: Format.number(count)

  defp free_row(shop), do: {shop.name, shop.free_shipping_from}

  defp abroad_row(shop) do
    %{
      name: shop.name,
      country: Format.ships_from(shop.key),
      delivery: shop.delivery && shop.delivery.shipping_from,
      offers: shop.sealed.in_stock
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Slovenske trgovine"},
      {:p, domestic_intro(data)},
      {:table, ["Trgovina", "Izdelkov na zalogi", "Dostava od"], shop_rows(data.shops)},
      free_block(data),
      {:note,
       "Pogoje dostave trgovine objavljajo same; tu so prepisani ročno in so lahko " <>
         "starejši od strani trgovine."},
      pickup_block(data),
      {:p, coverage(data)},
      {:h2, "Trgovine v tujini"},
      {:p, abroad_intro(data)},
      abroad_block(data),
      {:p,
       "Posamezne karte najdeš na " <> ArticleText.link("seznamu kart", data.cards_path) <> "."},
      links(data),
      customs_section(data),
      {:h2, "Pred nakupom"},
      {:p, withdrawal()},
      {:note, checked_note(data)},
      {:h2, "Viri"},
      sources()
    ]
    |> Enum.flat_map(&List.wrap/1)
  end

  defp lead(%{domestic_stock: stock, domestic_total: total, stock_shops: names} = data)
       when stock > 0 do
    "Zalogo " <>
      ArticleText.plural(stock, ["ima", "ima", "imata", "imajo"]) <>
      " danes #{Format.number(stock)} od #{Format.number(total)} slovenskih trgovin: " <>
      names(names) <> "." <> abroad_lead(data)
  end

  defp lead(%{domestic_known: 0, domestic_total: total} = data) do
    "Danes nimamo podatkov o zalogi nobene od #{Format.number(total)} slovenskih " <>
      "trgovin, ki jih primerjamo." <> abroad_lead(data)
  end

  defp lead(%{domestic_known: known, domestic_total: total} = data) when known == total do
    "Danes nobena od #{Format.number(total)} slovenskih trgovin nima zapečatenega " <>
      "izdelka na zalogi." <> abroad_lead(data)
  end

  defp lead(%{domestic_known: known, domestic_total: total} = data) do
    "Danes zaloge ne kaže nobena slovenska trgovina s podatki (#{Format.number(known)} " <>
      "od #{Format.number(total)}); za #{Format.number(total - known)} od " <>
      "#{Format.number(total)} trgovin podatkov o zalogi nimamo." <> abroad_lead(data)
  end

  defp abroad_lead(%{abroad_total: total, abroad_stock: 0}) when total == 1 do
    " V tujini zaloge nima nobena od #{Format.number(total)} trgovine, ki pošilja v Slovenijo."
  end

  defp abroad_lead(%{abroad_total: total, abroad_stock: 0}) do
    " V tujini nima zaloge nobena od #{Format.number(total)} trgovin, ki pošiljajo v Slovenijo."
  end

  defp abroad_lead(%{abroad_total: total, abroad_stock: stock}) do
    " V tujini " <>
      ArticleText.plural(stock, ["ima", "ima", "imata", "imajo"]) <>
      " zalogo #{Format.number(stock)} od #{Format.number(total)} trgovin, ki " <>
      "pošiljajo v Slovenijo."
  end

  defp domestic_intro(data) do
    "V primerjavo " <>
      ArticleText.plural(data.domestic_total, [
        "je vključenih",
        "je vključena",
        "sta vključeni",
        "so vključene"
      ]) <>
      " #{Format.number(data.domestic_total)} " <>
      ArticleText.plural(data.domestic_total, [
        "slovenskih trgovin",
        "slovenska trgovina",
        "slovenski trgovini",
        "slovenske trgovine"
      ]) <>
      ". " <>
      domestic_sentence(data) <>
      " Števec zajame vse zapečatene izdelke s seznama izdelkov, ne le boosterjev."
  end

  defp domestic_sentence(%{domestic_known: 0}) do
    "Za nobeno od njih nimamo podatkov o zalogi."
  end

  defp domestic_sentence(%{domestic_stock: 0, domestic_known: known, domestic_total: total})
       when known == total do
    "Danes nobena od njih nima zapečatenega izdelka na zalogi."
  end

  defp domestic_sentence(%{domestic_stock: 0}) do
    "Danes zaloge ne kaže nobena od njih."
  end

  defp domestic_sentence(%{domestic_stock: stock}) do
    "Zalogo " <>
      ArticleText.plural(stock, ["ima", "ima", "imata", "imajo"]) <>
      " #{Format.number(stock)} od njih."
  end

  defp free_block(%{free_delivery: []}), do: nil

  defp free_block(%{free_delivery: rows}) do
    {:p,
     "Brezplačna dostava: " <>
       Enum.map_join(rows, ", ", fn {name, from} ->
         name <> " od " <> Format.price(from)
       end) <> "."}
  end

  defp pickup_block(%{pickups: []}), do: nil

  defp pickup_block(%{pickups: pickups}) do
    {:p, "Osebni prevzem: " <> Enum.join(pickups, ", ") <> "."}
  end

  defp coverage(data) do
    "Fizičnih trgovin in splošnih trgovcev ne spremljamo, zato so v tabeli le " <>
      "spletne trgovine s tega seznama (stanje #{Format.date(data.today)})."
  end

  defp shop_rows(shops) do
    Enum.map(shops, fn shop ->
      [shop.name, shop.stock, price_or_missing(shop.delivery)]
    end)
  end

  defp abroad_intro(data) do
    "V primerjavo " <>
      ArticleText.plural(data.abroad_total, [
        "je vključenih",
        "je vključena",
        "sta vključeni",
        "so vključene"
      ]) <>
      " #{Format.number(data.abroad_total)} " <>
      ArticleText.plural(data.abroad_total, [
        "trgovin v tujini",
        "trgovina v tujini",
        "trgovini v tujini",
        "trgovine v tujini"
      ]) <>
      ", ki pošiljajo v Slovenijo. " <>
      abroad_stock_sentence(data)
  end

  defp abroad_stock_sentence(%{abroad_stock: 0, abroad_total: 1}) do
    "Zaloge danes ne kaže nobena."
  end

  defp abroad_stock_sentence(%{abroad_stock: 0, abroad_total: total}) do
    "Nobena od #{Format.number(total)} nima zaloge."
  end

  defp abroad_stock_sentence(%{abroad_stock: stock, abroad_total: total}) do
    "Zalogo " <>
      ArticleText.plural(stock, ["ima", "ima", "imata", "imajo"]) <>
      " danes #{Format.number(stock)} od #{Format.number(total)}."
  end

  defp abroad_block(%{abroad_rows: []}) do
    {:p,
     "Danes nobena trgovina v tujini, ki pošilja v Slovenijo, nima na zalogi " <>
       "zapečatenega izdelka."}
  end

  defp abroad_block(%{abroad_rows: rows}) do
    {:table, ["Trgovina, država", "Dostava od", "Zaloga"], Enum.map(rows, &abroad_cells/1)}
  end

  defp abroad_cells(row) do
    [row.name <> ", " <> row.country, price_or_missing(row.delivery), Format.number(row.offers)]
  end

  # A delivery figure the shop does not publish is missing data, not zero.
  defp price_or_missing(%Decimal{} = price), do: Format.price(price)
  defp price_or_missing(_missing), do: "ni podatka"

  defp withdrawal do
    "Pravila vračila pri nakupu na daljavo pri trgovcih v EU, z izjemami, so na " <>
      ArticleText.link(
        "strani Evropske komisije",
        "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_sl.htm"
      ) <> "."
  end

  defp checked_note(%{outside_eu: []} = data) do
    "Podatek o vračilu je preverjen " <> Format.date(data.facts_checked_on) <> "."
  end

  defp checked_note(data) do
    "Podatka o carini in vračilu sta preverjena " <> Format.date(data.facts_checked_on) <> "."
  end

  # The customs block prints only when a listed shop is outside the EU; the
  # heading then matches the scope instead of suggesting every shop abroad.
  defp customs_section(%{outside_eu: []}), do: nil

  defp customs_section(%{outside_eu: countries}) do
    [
      {:h2, "Carina in DDV pri nakupu zunaj EU"},
      {:p,
       "Med trgovinami v tujini so tudi trgovine " <>
         names(countries) <> ". Za pošiljko iz države zunaj EU velja:"},
      {:list, customs()}
    ]
  end

  defp customs do
    [
      "od 1. julija 2026 do 1. julija 2028 se za pošiljko z vrednostjo do 150 € " <>
        "plača carina 3 € na postavko; postavka so vse enake vrste blaga v pošiljki " <>
        "(pet enakih booster paketkov je ena postavka, paketek in podloga sta dve),",
      "od 1. novembra 2026 se za vsako postavko plača še pristojbina Unije za " <>
        "obdelavo 2 €, ne glede na vrednost pošiljke,",
      "za pošiljko nad 150 € se carina obračuna po običajni stopnji,",
      "če trgovina ob nakupu obračuna DDV, ga ob uvozu ne plačaš ponovno; če ga ne " <>
        "obračuna, se ob uvozu obračuna uvozni DDV po 22 %,",
      "carina in pristojbina se obračunata tudi takrat, ko je DDV plačan ob nakupu,",
      "stroški carinskega zastopanja, ki jih zaračuna pošta ali prevoznik, niso carina."
    ]
  end

  defp links(data) do
    parts =
      [
        data.booster_path &&
          "Cene booster paketkov po setih so v " <>
            ArticleText.link("pregledu cen boosterjev", data.booster_path) <> ".",
        data.value_path &&
          "Koliko je vredna posamezna karta, piše v " <>
            ArticleText.link("vodiču o vrednosti karte", data.value_path) <> ".",
        data.fakes_path &&
          "Kako prepoznaš ponaredek, je v " <>
            ArticleText.link("članku o ponaredkih", data.fakes_path) <> "."
      ]
      |> Enum.reject(&is_nil/1)

    case parts do
      [] -> nil
      parts -> {:p, Enum.join(parts, " ")}
    end
  end

  defp names([one]), do: one

  defp names(names) do
    {first, [last]} = Enum.split(names, -1)
    Enum.join(first, ", ") <> " in " <> last
  end

  defp sources do
    {:sources,
     [
       {"Evropska unija: vračilo blaga v 14 dneh",
        "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_sl.htm"},
       {"Evropska komisija: pavšalna carina za blago nizke vrednosti do 1. julija 2028",
        "https://taxation-customs.ec.europa.eu/news/guidance-and-legal-text-temporary-flat-fee-low-value-imports-which-will-apply-until-1-july-2028-2026-06-08_en"},
       {"Pošta Slovenije: ukinitev oprostitve plačila DDV pri uvozu blaga nizke vrednosti",
        "https://www.posta.si/landing/ukinitev-oprostitve-placila-ddv"},
       {"FURS: nakup prek spleta iz tretjih držav",
        "https://www.fu.gov.si/zivljenjski_dogodki_prebivalci/nakup_prek_spleta_iz_tretjih_drzav"}
     ]}
  end
end
