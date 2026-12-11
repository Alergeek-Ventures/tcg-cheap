defmodule TcgCheapWeb.Articles.Sweden.BoosterPrices do
  @moduledoc """
  Sweden's "Vad kostar en Pokémon-booster?": today's cheapest booster of every
  set the guide prices for the Swedish market, with the shop and the basis of
  each price, and the cheapest 3-Pack Blister.

  Every price, shop and count is today's read of
  `TcgCheap.Sealed.BoosterGuide.guide/1` for the region's market. A shop at
  home's price is its item price without delivery; a shop abroad's includes
  delivery to Sweden, and the page says which of the two each price is
  (`TcgCheap.Sealed.PriceGuide`).

  The number of cards in a pack is not in the data, so the page never divides
  a pack price into a price per card: a typed card count is a fact about the
  product, not something to multiply our prices by.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.{BoosterGuide, ShopDirectory, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :booster_prices

  @impl true
  def slug, do: "vad-kostar-en-pokemon-booster"

  @impl true
  def title(_data), do: "Vad kostar en Pokémon-booster?"

  @impl true
  def description(nil) do
    "Dagens pris på en Pokémon-booster i varje set, hos svenska butiker och hos " <>
      "butiker utomlands som skickar till Sverige."
  end

  def description(%{cheapest: %{} = row}) do
    "Billigast i dag är en booster från #{row.set} för #{Format.price(row.price)} " <>
      "hos #{row.shop}, #{basis(row)}. Hela listan set för set."
  end

  def description(_no_offers) do
    "Dagens pris på en Pokémon-booster, set för set, när butikerna har den i lager."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's leaflet: the cheapest booster of the same cached read the
  # page makes, or no price when the market has none.
  @impl true
  def cover(data), do: %{cheapest: Map.get(data, :home_cover)}

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    rows = Enum.map(page.boosters, &booster_row(region, &1))

    %{
      today: page.today,
      cheapest: Enum.min_by(rows, & &1.price, Decimal, fn -> nil end),
      home_cover: page.cheapest,
      rows: rows,
      range: price_range(rows),
      shipping: shipping(region),
      blister: blister(region, page, rows)
    }
  end

  defp booster_row(region, summary) do
    cheapest = summary.verdict.cheapest

    %{
      set: summary.product.set_name,
      path: Paths.page_path(region, {:product, summary.product.slug}),
      price: cheapest.price,
      shop: Shops.name(cheapest.shop),
      domestic?: Shops.domestic?(cheapest.shop, region.market)
    }
  end

  # The spread of the per-set figures as the table prints them: each set's
  # cheapest offer, whatever its basis, so it is never a range of one basis.
  defp price_range(rows) do
    case Enum.map(rows, & &1.price) do
      [] -> nil
      [one] -> {one, one}
      prices -> {Enum.min(prices, Decimal), Enum.max(prices, Decimal)}
    end
  end

  # What delivery costs at the Swedish shops, so a reader who would rather buy
  # at home knows the rest of the bill; nil where no shop publishes it.
  defp shipping(region) do
    shops =
      region.market
      |> ShopDirectory.directory()
      |> Map.fetch!(:shops)
      |> Enum.filter(&(&1.country == region.market.country and stocked?(&1)))

    from = for %{shipping_from: %Decimal{} = price} <- shops, do: price
    free = for %{free_shipping_from: %Decimal{} = price} <- shops, do: price

    %{
      from: if(from == [], do: nil, else: Enum.min(from, Decimal)),
      free_from: if(free == [], do: nil, else: Enum.min(free, Decimal))
    }
  end

  # Delivery terms belong to shops that have sealed products in stock: the
  # directory also lists shops selling singles only, whose thresholds say
  # nothing about buying a booster.
  defp stocked?(%{sealed: %{in_stock: in_stock}}), do: is_integer(in_stock) and in_stock > 0

  # The cheapest 3-Pack Blister today, one of the few products whose pack
  # count the data records beside its price; nil where the market has none.
  defp blister(region, page, rows) do
    page.by_type
    |> Map.get(:three_pack, [])
    |> Enum.filter(&(is_integer(&1.boosters) and &1.boosters > 0))
    |> Enum.min_by(& &1.cheapest, Decimal, fn -> nil end)
    |> case do
      nil ->
        nil

      row ->
        cheapest = row.verdict.cheapest
        loose = Enum.find(rows, &(&1.set == row.product.set_name))

        %{
          name: row.product.name,
          set: row.product.set_name,
          path: Paths.page_path(region, {:product, row.product.slug}),
          price: row.cheapest,
          packs: row.boosters,
          per_pack: row.cheapest_per_pack,
          shop: Shops.name(cheapest.shop),
          domestic?: Shops.domestic?(cheapest.shop, region.market),
          loose: loose
        }
    end
  end

  @impl true
  def blocks(%{cheapest: nil}) do
    [
      {:lead,
       "I dag har ingen av butikerna i guiden en booster i lager. Priserna läses om varje dag."}
    ]
  end

  def blocks(data) do
    shared = shared_basis(data.rows)

    [
      {:lead, lead(data)},
      {:h2, "Priset per set"},
      {:p, table_note(data.shipping)},
      {:table, ["Set", price_header(shared)], set_rows(data.rows, shared)},
      blister_block(data)
    ]
    |> Enum.reject(&is_nil/1)
  end

  # Every figure is the cheapest offer in stock for the set's booster, and the
  # page says whose price that is: no per-basis minimum, which the read lacks.
  defp lead(%{cheapest: %{} = row} = data) do
    "Billigast i dag är en booster från #{row.set} för #{Format.price(row.price)} hos " <>
      "#{row.shop}, #{origin(row)}, #{basis(row)}." <>
      spread_sentence(data.range) <> freight_sentence(data.rows)
  end

  defp origin(%{domestic?: true}), do: "en svensk butik"
  defp origin(_row), do: "en butik utomlands"

  defp spread_sentence({low, high}) do
    if Decimal.compare(low, high) == :eq do
      ""
    else
      " Boosters från de olika seten kostar mellan #{Format.price(low)} och " <>
        "#{Format.price(high)}."
    end
  end

  defp spread_sentence(_no_range), do: ""

  # The delivery is inside a shop abroad's price, so one pack carries it alone.
  defp freight_sentence(rows) do
    if Enum.any?(rows, &(not &1.domestic?)) do
      " Priset hos en butik utomlands är med frakt till Sverige, så en enstaka booster " <>
        "därifrån bär frakten i sitt pris."
    else
      ""
    end
  end

  defp table_note(shipping) do
    "Tabellen visar det lägsta priset i dag för en booster från varje set: hos en svensk " <>
      "butik utan frakt, hos en butik utomlands med frakt till Sverige. Förbokningar " <>
      "räknas inte." <> swedish_shipping(shipping)
  end

  defp swedish_shipping(%{from: %Decimal{} = from, free_from: %Decimal{} = free}) do
    " Billigaste frakten hos en svensk butik med förseglade produkter i lager är " <>
      "#{Format.price(from)}, och den lägsta gränsen för fri frakt är #{Format.price(free)}."
  end

  defp swedish_shipping(%{from: %Decimal{} = from, free_from: nil}) do
    " Billigaste frakten hos en svensk butik med förseglade produkter i lager är " <>
      "#{Format.price(from)}."
  end

  defp swedish_shipping(_none), do: ""

  # One header for the whole column when every row shares a basis; a mixed
  # table puts the basis in the cell instead.
  defp shared_basis([]), do: nil

  defp shared_basis(rows) do
    cond do
      Enum.all?(rows, & &1.domestic?) -> "utan frakt"
      Enum.all?(rows, &(not &1.domestic?)) -> "med frakt"
      true -> nil
    end
  end

  defp price_header(nil), do: "Pris i dag"
  defp price_header(basis), do: "Pris, " <> basis

  # The shop sits with the set so the price column has room for its basis at
  # 390 px, where a third column wrapped it to three lines.
  defp set_rows(rows, shared) do
    Enum.map(rows, fn row ->
      [ArticleText.link(row.set, row.path) <> " (" <> row.shop <> ")", price_cell(row, shared)]
    end)
  end

  defp price_cell(row, nil), do: "#{Format.price(row.price)} #{basis(row)}"
  defp price_cell(row, _shared), do: Format.price(row.price)

  defp blister_block(%{blister: nil}), do: nil

  defp blister_block(%{blister: blister}) do
    {:p,
     "En " <>
       ArticleText.link(blister.name, blister.path) <>
       " från #{blister.shop} kostar #{Format.price(blister.price)} #{basis(blister)}. " <>
       "Den innehåller #{Format.boosters(blister.packs)}, alltså #{approx(blister.packs)}" <>
       "#{Format.price(blister.per_pack)} per booster." <> loose_sentence(blister)}
  end

  # A comparison only when both prices have the same basis: a domestic item
  # price against a delivered one would read as a cheaper pack.
  defp loose_sentence(%{loose: nil}), do: ""

  defp loose_sentence(%{domestic?: domestic?} = blister) do
    case blister.loose do
      %{domestic?: ^domestic?} = loose ->
        " En lös booster från #{loose.set} kostar #{Format.price(loose.price)} hos " <>
          "#{loose.shop} #{basis(loose)}."

      _other_basis ->
        ""
    end
  end

  defp basis(%{domestic?: true}), do: "utan frakt"
  defp basis(_abroad), do: "med frakt till Sverige"

  # A blister also holds its promo card, so its packs alone do not make the
  # per-booster figure exact.
  defp approx(packs) when is_integer(packs) and packs > 1, do: "ungefär "
  defp approx(_packs), do: ""
end
