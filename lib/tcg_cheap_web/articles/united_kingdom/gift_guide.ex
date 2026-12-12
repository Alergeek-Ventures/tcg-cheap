defmodule TcgCheapWeb.Articles.UnitedKingdom.GiftGuide do
  @moduledoc """
  The United Kingdom: "What to buy a child who wants Pokémon cards, for £20,
  £30 or £50" - one table of what the largest budget buys, each row naming the
  smallest budget that fits it, and what each product holds.

  Every price and product comes at render time from
  `TcgCheap.Sealed.GiftPicks.for_budgets/2` for the region's market: a UK
  shop's item price, without delivery, with the shop's published delivery and
  free-delivery threshold beside it. The budgets are the module's own
  constant, and the prose reads it rather than repeating the amounts. A
  product the guide cannot price is not promised to any budget.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.GiftPicks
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
  def description(%{main: %{picks: picks}}) when picks != [] do
    "What #{budget(@main_budget)} buys in the shops we read today: " <>
      "#{Format.number(length(picks))} kinds of sealed product, with delivery beside " <>
      "each. Also " <> other_budgets() <> "."
  end

  def description(_no_picks) do
    "What #{budget_list()} buy in Pokémon cards at the shops we read today, with the " <>
      "shop, the delivery and the boosters inside each product."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    gift = GiftPicks.for_budgets(@budgets, region.market)
    budgets = Enum.map(gift.budgets, &budget_row(region, &1))
    {ceiling, rows} = table_rows(budgets)

    %{
      today: gift.on,
      budgets: budgets,
      main: find_budget(budgets, @main_budget),
      ceiling: ceiling,
      rows: rows,
      etb: etb_beyond(region),
      shops_path: Paths.page_path(region, :shops),
      products_path: Paths.products(sort: :asc),
      cards_path: Paths.cards_sorted(:desc),
      expensive_path: Paths.page_path(region, {:article, :expensive_cards}),
      booster_path: Paths.page_path(region, {:article, :booster_prices})
    }
  end

  defp find_budget(budgets, value) do
    Enum.find(budgets, fn budget -> Decimal.eq?(budget.budget, Decimal.new(value)) end)
  end

  defp budget_row(region, %{budget: budget, picks: picks}) do
    %{budget: budget, picks: Enum.map(picks, &pick_row(region, &1))}
  end

  defp pick_row(region, pick) do
    %{
      id: pick.product.id,
      name: pick.product.name,
      path: Paths.page_path(region, {:product, pick.product.slug}),
      type: pick.type,
      kind: kind_label(pick.type, pick.packs),
      packs: pick.packs,
      price: pick.price,
      shop: pick.shop_name,
      shipping_from: pick.shipping_from,
      free_shipping_from: pick.free_shipping_from
    }
  end

  # One row per product of the largest budget, at the smallest budget that
  # buys it: the lists are nested, so a product's first appearance is its
  # smallest budget.
  defp table_rows(budgets) do
    case budgets |> Enum.filter(&(&1.picks != [])) |> List.last() do
      nil -> {nil, []}
      largest -> {largest.budget, sorted_rows(largest, budgets)}
    end
  end

  # The largest budget's products, smallest budget first, then the most
  # boosters, then the dearest.
  defp sorted_rows(largest, budgets) do
    largest.picks
    |> Enum.map(fn pick -> Map.put(pick, :fits, smallest_budget(pick.id, budgets)) end)
    |> Enum.sort_by(& &1.price, {:desc, Decimal})
    |> Enum.sort_by(&packs_sort_key/1)
    |> Enum.sort_by(& &1.fits, Decimal)
  end

  defp packs_sort_key(%{packs: nil}), do: 0
  defp packs_sort_key(%{packs: packs}), do: -packs

  defp smallest_budget(id, budgets) do
    Enum.find_value(budgets, fn budget ->
      if Enum.any?(budget.picks, &(&1.id == id)), do: budget.budget
    end)
  end

  # The cheapest Elite Trainer Box the guide prices, read past the largest
  # budget: it is the usual next step when a budget stops just short.
  defp etb_beyond(region) do
    case GiftPicks.for_budgets([@ceiling], region.market).budgets do
      [%{picks: picks}] ->
        picks
        |> Enum.filter(&(&1.type in [:elite_trainer_box, :pokemon_center_etb]))
        |> Enum.min_by(& &1.price, Decimal, fn -> nil end)
        |> case do
          nil -> nil
          pick -> pick_row(region, pick)
        end

      _none ->
        nil
    end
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

  # The same names inside a sentence: only the generic nouns take a lower-case
  # first letter; a product's published name keeps its capitals.
  defp kind_in_sentence(:booster), do: "single booster"
  defp kind_in_sentence(:blister), do: "blister"
  defp kind_in_sentence(:other_blister), do: "blister"
  defp kind_in_sentence(:tin), do: "tin"
  defp kind_in_sentence(:collection), do: "collection box"
  defp kind_in_sentence(kind), do: kind_label(kind, nil)

  @impl true
  def blocks(%{rows: []} = data) do
    [
      {:lead,
       "Today no shop we check has a product in stock under " <>
         budget_list() <>
         ". " <>
         "The list returns with the next read."},
      {:p, where_text(data)},
      {:p, collector_text(data)}
    ]
    |> List.flatten()
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p,
       "A UK price is the shop's item price, so the budget is before delivery; a " <>
         "price from a shop abroad includes delivery to the UK. The table names each " <>
         "product's shop with its delivery charge and the threshold above which " <>
         "delivery is free. Every product is the English edition."},
      {:h2, "What each budget buys"},
      {:table, table_header(), Enum.map(data.rows, &table_cells(&1))},
      {:note,
       "One row per product, at the smallest budget that buys it. Rows are the " <>
         "smallest budget first, then the most boosters, then the most expensive. A " <>
         "product the catalogue cannot price is not in any list."},
      etb_block(data),
      {:h2, "What the products hold"},
      {:p, contents_text()},
      {:h2, "Where to look next"},
      {:p, where_text(data)},
      {:h2, "If they already collect"},
      {:p, collector_text(data)},
      {:note,
       "Prices are item prices, without delivery. The guide prices what the shops " <>
         "show; it does not track gift wrap or a next-day cut-off."}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{main: %{picks: []}}) do
    "No pick was read for #{budget(@main_budget)} today; the table below says what " <>
      "the other budgets found."
  end

  defp lead(%{main: %{picks: [one], budget: budget}}) do
    "For #{Format.shop_price(budget)}, UK shops sell one kind of sealed product: the " <>
      "#{kind_in_sentence(one.type)} at #{Format.price(one.price)}" <>
      if(one.packs, do: ", with #{Format.boosters(one.packs)} inside", else: "") <>
      ". The budget is before delivery."
  end

  defp lead(%{main: %{picks: picks, budget: budget}}) do
    cheapest = Enum.min_by(picks, & &1.price, Decimal)
    dearest = Enum.max_by(picks, & &1.price, Decimal)
    most_packs = picks |> Enum.filter(& &1.packs) |> Enum.max_by(& &1.packs, fn -> nil end)

    "For #{Format.shop_price(budget)}, the shops we read sell #{kind_count(length(picks))}, from " <>
      "the #{kind_in_sentence(cheapest.type)} at #{Format.price(cheapest.price)} to " <>
      "the #{kind_in_sentence(dearest.type)} at #{Format.price(dearest.price)}." <>
      packs_lead(most_packs) <> bundle_lead(picks) <> " The budget is before delivery."
  end

  defp kind_count(1), do: "one kind of sealed product"
  defp kind_count(count), do: "#{Format.number(count)} kinds of sealed product"

  defp packs_lead(nil), do: ""

  defp packs_lead(pick) do
    " The #{kind_in_sentence(pick.type)} at #{Format.price(pick.price)} holds " <>
      "#{Format.boosters(pick.packs)}, the most boosters the catalogue records " <>
      "for a product on this list."
  end

  defp bundle_lead(picks) do
    case picks
         |> Enum.filter(&(&1.type == :booster_bundle))
         |> Enum.min_by(& &1.price, Decimal, fn -> nil end) do
      nil -> ""
      pick -> " A Booster Bundle is #{Format.price(pick.price)}."
    end
  end

  defp table_header, do: ["Fits in", "What, shop and delivery", "Price"]

  defp table_cells(row) do
    [Format.shop_price(row.fits), what_and_shop(row), Format.price(row.price)]
  end

  # The shop and its delivery stand in the product's cell: a phone cannot hold
  # a column for each and still show the price.
  defp what_and_shop(row) do
    label(row.kind, row.path) <> ", " <> row.shop <> ", " <> delivery_phrase(row)
  end

  defp delivery_phrase(%{shipping_from: %Decimal{} = shipping, free_shipping_from: free}) do
    "delivery from " <> Format.shop_price(shipping) <> free_part(free)
  end

  defp delivery_phrase(%{shipping_from: nil, free_shipping_from: %Decimal{} = free}) do
    "delivery free from " <> Format.shop_price(free)
  end

  defp delivery_phrase(_unknown), do: "delivery not published"

  defp free_part(%Decimal{} = free), do: ", free from " <> Format.shop_price(free)
  defp free_part(_no_threshold), do: ""

  defp etb_block(%{etb: nil}), do: nil

  defp etb_block(%{etb: etb, ceiling: ceiling}) do
    if Decimal.gt?(etb.price, ceiling) do
      over = Decimal.sub(etb.price, ceiling)

      {:p,
       "The cheapest Elite Trainer Box the guide prices is #{Format.price(etb.price)} " <>
         "at #{etb.shop}, #{Format.shop_price(over)} over the largest budget here, " <>
         "which is why it is not in the table."}
    end
  end

  defp contents_text do
    "The product page names the kind. A single booster is one pack. A Sleeved " <>
      "Booster is the same booster in a cardboard sleeve, and a blister's product " <>
      "name gives the boosters it holds. The site describes an Elite Trainer " <>
      "Box as **A box for a gift or a start: usually nine boosters, a promo card, " <>
      "playing accessories (sleeves, Energy cards, dice, a coin) and a box with " <>
      "dividers to keep your cards in afterwards.** A tin is described as **A metal " <>
      "tin with a few boosters and a promo card, usually of the Pokémon on its " <>
      "lid.** A collection box as **A box with a few boosters and a promo card, " <>
      "often with a jumbo version of it too.**"
  end

  defp where_text(data) do
    "The delivery each shop charges, the threshold above which it is free and its " <>
      "own set table are on the " <>
      link_or_text("shops page", data.shops_path) <>
      ". Every in-stock product is in the " <>
      link_or_text("products list", data.products_path) <>
      ", cheapest first; each product's page lists every shop's offer. The cheapest " <>
      "loose booster per set is in " <>
      link_or_text("how much a Pokémon booster costs", data.booster_path) <> "."
  end

  defp collector_text(data) do
    "A gift does not have to be sealed. The " <>
      link_or_text("card list", data.cards_path) <>
      " orders every card in stock by the Cardmarket trend, most expensive first, " <>
      "and each card's page lists the shop offers with the delivery beside them. The " <>
      "most expensive cards and boxes in stock are in " <>
      link_or_text("the most expensive list", data.expensive_path) <> "."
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

  defp other_budgets do
    @budgets
    |> Enum.reject(&(&1 == @main_budget))
    |> Enum.map(&budget/1)
    |> join_last()
  end

  defp budget(value), do: Format.shop_price(Decimal.new(value))

  defp join_last([one]), do: one
  defp join_last([a, b]), do: a <> " and " <> b

  defp join_last(items),
    do: (Enum.drop(items, -1) |> Enum.join(", ")) <> " and " <> List.last(items)

  defp label(text, path) when is_binary(path), do: ArticleText.link(text, path)
  defp label(text, _no_path), do: text

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
