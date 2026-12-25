defmodule TcgCheapWeb.Articles.UnitedKingdom.GiftGuide do
  @moduledoc """
  The United Kingdom: "What to buy a child who wants Pokémon cards, for £20,
  £30 or £50" - what each budget buys today, one product per budget as a
  picture tile, and the cheapest Elite Trainer Box when it is just over the
  largest budget.

  Every price and product comes at render time from
  `TcgCheap.Sealed.GiftPicks.for_budgets/2` for the region's market: a UK
  shop's item price plus the delivery it publishes, or the item price alone
  once it reaches the shop's free-delivery threshold; a shop abroad's price
  already includes delivery to the UK. A budget therefore qualifies and sorts
  by what the buyer pays, and a product whose shop publishes no delivery is in
  no budget. The budgets are the module's own constant, and the prose reads
  them back rather than repeating the amounts.

  A product's booster count is the one its recorded contents give
  (`TcgCheap.Sealed.BoosterGuide.pack_count/1`); a box whose contents the
  catalogue does not record is not counted, so the "most boosters" figure
  names the products it covers rather than claiming a maximum over them.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{GiftPicks, Market}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @budgets [20, 30, 50]
  @main_budget 30
  # A read beyond the largest budget: the cheapest Elite Trainer Box is often
  # just over it, and that is the next step a reader asks about.
  @ceiling 1000

  @impl true
  def topic, do: :gift_guide

  @impl true
  def slug, do: "what-to-buy-pokemon-cards-for-30-pounds"

  @impl true
  def title(_data), do: "What to buy a child who wants Pokémon cards, for " <> budget_phrase()

  @impl true
  def description(nil) do
    "What #{budget_list()} buy in Pokémon cards at the UK shops we check today, at " <>
      "the price you pay with delivery, with the shop beside each product."
  end

  def description(%{main: %{picks: picks}}) when picks != [] do
    "What #{budget(@main_budget)} buys in UK shops today: #{Format.number(length(picks))} " <>
      "kinds of sealed product at the delivered price. One product per budget, " <>
      "with its shop."
  end

  def description(_no_picks) do
    "What #{budget_list()} buy in Pokémon cards at the UK shops we check today, at " <>
      "the price you pay with delivery, with the shop beside each product."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  # The home page's picture: the first product of the £30 list that has a photo.
  @impl true
  def cover(%{main: %{picks: picks}}) do
    case Enum.find_value(picks, & &1.image) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_picks), do: nil

  @impl true
  def data(region, _now) do
    gift = GiftPicks.for_budgets(@budgets, region.market)
    etb = etb_pick(region)
    photos = photos(Enum.flat_map(gift.budgets, & &1.picks) ++ List.wrap(etb))
    budgets = gift.budgets |> Enum.map(&budget_row(region, &1, photos)) |> feature_rows()
    main = find_budget(budgets, @main_budget)

    %{
      today: gift.on,
      budgets: budgets,
      main: main,
      cheapest: cheapest_pick(budgets),
      most_packs: most_packs_pick(budgets),
      etb: etb && pick_row(region, etb, photos),
      shops_path: Paths.page_path(region, :shops),
      products_path: Paths.products(sort: :asc)
    }
  end

  defp find_budget(budgets, value) do
    Enum.find(budgets, fn budget -> Decimal.eq?(budget.budget, Decimal.new(value)) end)
  end

  defp budget_row(region, %{budget: budget, picks: picks}, photos) do
    rows = Enum.map(picks, &pick_row(region, &1, photos))

    %{
      budget: budget,
      picks: rows,
      kinds: length(rows),
      cheapest: rows |> Enum.map(& &1.price) |> Enum.min(Decimal, fn -> nil end),
      dearest: rows |> Enum.map(& &1.price) |> Enum.max(Decimal, fn -> nil end)
    }
  end

  # The one product each budget shows: the dearest pick the smaller budgets do
  # not show already, so the tile uses the money the budget names and three
  # nested budgets do not repeat the same product. A budget with nothing in it
  # gets no tile.
  defp feature_rows(budgets) do
    {rows, _shown} =
      Enum.map_reduce(budgets, MapSet.new(), fn row, shown ->
        pick = featured_pick(row.picks, shown)
        shown = if pick, do: MapSet.put(shown, pick.id), else: shown
        {Map.put(row, :featured, pick), shown}
      end)

    rows
  end

  defp featured_pick([], _shown), do: nil

  defp featured_pick(picks, shown) do
    # A tile is a picture first: a pick whose photo the catalogue stores beats
    # a cheaper one the shop never photographed. A pick another product of the
    # same budget beats on both boosters and price is never recommended, and one
    # whose contents nobody recorded only when the budget holds nothing else.
    pool =
      picks
      |> reject_dominated()
      |> prefer(& &1.contents?)
      |> prefer(& &1.image)

    sorted = Enum.sort_by(pool, & &1.price, {:desc, Decimal})

    Enum.find(sorted, &(not MapSet.member?(shown, &1.id))) || List.first(sorted)
  end

  defp prefer(picks, fun) do
    case Enum.filter(picks, fun) do
      [] -> picks
      preferred -> preferred
    end
  end

  # At least as many boosters for at most the same money: recommending the
  # other product would ask more for fewer boosters. A pick whose recorded
  # contents name no count cannot be compared and is kept.
  defp reject_dominated(picks) do
    Enum.reject(picks, fn pick ->
      is_integer(pick.packs) and
        Enum.any?(picks, fn other ->
          other.id != pick.id and is_integer(other.packs) and other.packs >= pick.packs and
            Decimal.lte?(other.price, pick.price) and
            (other.packs > pick.packs or Decimal.lt?(other.price, pick.price))
        end)
    end)
  end

  defp pick_row(region, pick, photos) do
    photo = Map.get(photos, pick.product.id, %{})

    %{
      id: pick.product.id,
      name: pick.product.name,
      path: Paths.page_path(region, {:product, pick.product.slug}),
      type: pick.type,
      packs: pick.packs,
      contents?: match?(%{items: [_ | _]}, pick.product.contents),
      price: pick.delivered,
      item_price: pick.price,
      shop: pick.shop_name,
      shipping_from: pick.shipping_from,
      free_shipping_from: pick.free_shipping_from,
      basis: if(Market.domestic?(pick.shop, region.market), do: :domestic, else: :abroad),
      image: Map.get(photo, :stored_photo_small_url),
      placeholder: Map.get(photo, :photo_placeholder),
      kind: pick.product.kind
    }
  end

  # The cheapest pick across the three budgets, and the one the catalogue
  # records the most boosters for: the two figures a buyer compares.
  defp cheapest_pick(budgets) do
    budgets
    |> Enum.flat_map(& &1.picks)
    |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
  end

  defp most_packs_pick(budgets) do
    budgets
    |> Enum.flat_map(& &1.picks)
    |> Enum.filter(& &1.packs)
    |> Enum.max_by(& &1.packs, fn -> nil end)
  end

  # The cheapest Elite Trainer Box the guide prices, read past the largest
  # budget: it is the usual next step when a budget stops just short.
  defp etb_pick(region) do
    case GiftPicks.for_budgets([@ceiling], region.market).budgets do
      [%{picks: picks}] ->
        picks
        |> Enum.filter(&(&1.type in [:elite_trainer_box, :pokemon_center_etb]))
        |> Enum.min_by(& &1.delivered, Decimal, fn -> nil end)

      _none ->
        nil
    end
  end

  # The gift picks are not loaded with the photo fields, so one read brings the
  # stored picture of every product the page's tiles draw.
  defp photos([]), do: %{}

  defp photos(picks) do
    ids = picks |> Enum.map(& &1.product.id) |> Enum.uniq()

    [
      query: [filter: [id: [in: ids]]],
      load: [:stored_photo_small_url, :photo_placeholder]
    ]
    |> Sealed.list_products!()
    |> Map.new(&{&1.id, &1})
  end

  # The kinds GiftPicks returns, named as the product pages name them. An
  # unmapped kind still reads as words, never as an atom.
  defp kind_label(:booster, _packs), do: "Single booster"
  defp kind_label(:sleeved_booster, _packs), do: "Sleeved Booster"
  defp kind_label(:blister, 1), do: "1-booster blister"
  defp kind_label(:blister, 3), do: "3-booster blister"
  defp kind_label(:blister, packs) when is_integer(packs), do: "#{packs}-booster blister"
  defp kind_label(:blister, _packs), do: "Blister"
  defp kind_label(:three_pack, _packs), do: "3-booster blister"
  defp kind_label(:premium_checklane, _packs), do: "Premium Checklane blister"
  defp kind_label(:other_blister, packs) when is_integer(packs), do: "#{packs}-booster blister"
  defp kind_label(:other_blister, _packs), do: "Blister"
  defp kind_label(:booster_bundle, _packs), do: "Booster Bundle"
  defp kind_label(:elite_trainer_box, _packs), do: "Elite Trainer Box"
  defp kind_label(:pokemon_center_etb, _packs), do: "Pokémon Center Elite Trainer Box"
  defp kind_label(:tin, _packs), do: "Tin"
  defp kind_label(:mini_tin, _packs), do: "Mini Tin"
  defp kind_label(:collection, _packs), do: "Collection box"
  defp kind_label(:booster_box, _packs), do: "Booster Box"
  defp kind_label(:build_and_battle, _packs), do: "Build & Battle Box"
  defp kind_label(kind, _packs), do: kind |> Atom.to_string() |> String.replace("_", " ")

  @impl true
  def blocks(%{main: %{picks: []}} = data) do
    [
      {:lead,
       "Today no shop we check has a sealed product in stock for " <>
         budget(@main_budget) <> " or less. The list returns with the next read."},
      {:p, where_text(data)}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      budget_list(data.budgets),
      {:note, basis_sentence()},
      {:chips, chips(data)},
      tiles_section(data.budgets),
      {:h2, "Budgets compared"},
      {:table, ["Budget", "Kinds", "Cheapest", "Dearest"], budget_cells(data.budgets)},
      {:p, where_text(data)}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer the title asks for: one pick for every budget, so the first
  # screen - 390 wide - answers all three amounts before it scrolls to the
  # tiles. The lead is one short line at that width, and it names the basis the
  # three prices share, so every line of the list stays to product, price and
  # shop; a longer line pushed the third pick under the fold.
  defp lead(_data) do
    "Delivered prices, one pick per budget:"
  end

  # One line a budget: its pick, the price the lead calls delivered, and the
  # shop. A budget with nothing in it says so instead of a blank line. The
  # delivery breakdown stays in the tiles and in the note below.
  defp budget_list(budgets) do
    items =
      Enum.map(budgets, fn %{budget: amount, featured: pick} ->
        case pick do
          nil ->
            budget(amount) <> ": nothing we check fits today."

          pick ->
            budget(amount) <>
              ": " <>
              ArticleText.link(pick.name, pick.path) <>
              " — " <> Format.price(pick.price) <> " · " <> pick.shop
        end
      end)

    {:list, items}
  end

  # Every figure in a budget is the delivered one, so the lead can promise the
  # total it compares; a product whose delivery the shops do not publish is in
  # no budget.
  defp basis_sentence do
    "Each price is what you pay: a UK shop's item price plus the delivery it " <>
      "publishes, a shop abroad's with delivery to the UK. A product whose shop " <>
      "publishes no delivery is in no budget."
  end

  defp chips(data) do
    [
      cheapest_chip(data.cheapest),
      packs_chip(data.most_packs),
      etb_chip(data.etb)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp cheapest_chip(nil), do: nil

  defp cheapest_chip(pick) do
    %{
      label: "Cheapest product",
      value: Format.price(pick.price),
      caption: kind_label(pick.type, pick.packs),
      detail: shop_note(pick)
    }
  end

  defp packs_chip(nil), do: nil

  # The count is the one the product's recorded contents give, so the label
  # says so: a box whose contents the catalogue does not record could hold
  # more, and is left out of the figure rather than guessed at.
  defp packs_chip(pick) do
    %{
      label: "Most boosters recorded",
      value: Format.boosters(pick.packs),
      caption: kind_label(pick.type, pick.packs) <> " at " <> Format.price(pick.price),
      detail: shop_note(pick)
    }
  end

  defp etb_chip(nil), do: nil

  defp etb_chip(pick) do
    largest = @budgets |> Enum.max() |> Decimal.new()

    %{
      label: "Elite Trainer Box",
      value: Format.price(pick.price),
      caption:
        if(Decimal.gt?(pick.price, largest),
          do: "above the " <> budget(@budgets |> Enum.max()) <> " budget",
          else: "within the " <> budget(@budgets |> Enum.max()) <> " budget"
        ),
      detail: shop_note(pick)
    }
  end

  # One product per budget, so the title's three amounts each show what they
  # buy; a budget that nothing fits is named in a sentence instead of a tile.
  defp tiles_section(budgets) do
    tiles = budgets |> Enum.map(&tile/1) |> Enum.reject(&is_nil/1)

    case tiles do
      [] ->
        []

      tiles ->
        [{:h2, "What each budget buys"}, {:products, tiles}, missing_note(budgets)]
    end
  end

  defp tile(%{featured: nil}), do: nil

  defp tile(%{budget: amount, featured: pick}) do
    %{
      name: pick.name,
      price: Format.price(pick.price),
      note: budget(amount) <> " · " <> pick.shop <> "\u00A0· " <> basis_phrase(pick),
      path: pick.path,
      image: pick.image,
      placeholder: pick.placeholder,
      kind: pick.kind
    }
  end

  # Every budget nothing fits is named, so the reader is not left wondering
  # about the missing tile.
  defp missing_note(budgets) do
    missing =
      budgets
      |> Enum.filter(&(&1.featured == nil))
      |> Enum.map(&budget(&1.budget))

    case missing do
      [] -> nil
      amounts -> {:p, "Nothing we check fits " <> join_last(amounts) <> " today."}
    end
  end

  # A tile's price is the delivered total, so its note gives the two parts:
  # the item price and the delivery added to it, or the free delivery that
  # keeps them equal. A shop abroad's price already carries delivery to the UK.
  defp basis_phrase(%{basis: :abroad}), do: "with delivery to the UK"

  defp basis_phrase(pick) do
    cond do
      Decimal.eq?(pick.item_price, pick.price) ->
        "delivery free"

      match?(%Decimal{}, pick.shipping_from) ->
        "item " <>
          Format.price(pick.item_price) <>
          " + " <> Format.price(pick.shipping_from) <> " delivery"

      true ->
        "with delivery"
    end
  end

  defp shop_note(%{basis: :abroad} = pick), do: pick.shop <> " · with delivery to the UK"
  defp shop_note(pick), do: pick.shop <> " · " <> basis_phrase(pick)

  defp budget_cells(budgets) do
    Enum.map(budgets, fn budget ->
      [
        Format.shop_price(budget.budget),
        Format.number(budget.kinds),
        (budget.cheapest && Format.price(budget.cheapest)) || "–",
        (budget.dearest && Format.price(budget.dearest)) || "–"
      ]
    end)
  end

  defp where_text(data) do
    "Prices are for the English edition. A box's booster count is the one its " <>
      "recorded contents give; a product whose contents the catalogue does not " <>
      "record is not counted in the figure above. Each shop's delivery terms are on the " <>
      link(data.shops_path, "shops page") <>
      "; every in-stock product, cheapest first, is in the " <>
      link(data.products_path, "products list") <>
      "."
  end

  defp budget_phrase do
    @budgets
    |> Enum.map(&budget/1)
    |> then(fn
      [one] -> one
      [a, b] -> a <> " or " <> b
      many -> (Enum.drop(many, -1) |> Enum.join(", ")) <> " or " <> List.last(many)
    end)
  end

  defp budget_list do
    case Enum.map(@budgets, &budget/1) do
      [one] -> one
      many -> join_last(many)
    end
  end

  defp budget(value), do: Format.shop_price(Decimal.new(value))

  defp join_last([one]), do: one
  defp join_last([a, b]), do: a <> " and " <> b

  defp join_last(items),
    do: (Enum.drop(items, -1) |> Enum.join(", ")) <> " and " <> List.last(items)

  defp link(nil, text), do: text
  defp link(path, text), do: ArticleText.link(text, path)
end
