defmodule TcgCheapWeb.Articles.Poland.GiftGuide do
  @moduledoc """
  Poland's "Co kupić dziecku, które zbiera karty Pokémon, za 50, 100 albo
  200 zł": what each budget buys today, one product per budget as picture
  tiles, and the cheapest Elite Trainer Box when it lands just over the
  largest budget.

  Every price and product comes at render time from
  `TcgCheap.Sealed.GiftPicks.for_budgets/2` for Poland's market: a Polish
  shop's item price plus the delivery it publishes, or the item price alone
  once it reaches the shop's free-delivery threshold; a shop abroad's price
  already includes delivery to Poland. A budget therefore compares what the
  buyer pays. The budgets are this article's own constant and the prose reads
  them back rather than repeating the amounts. A product whose delivery the
  guide cannot know is promised to no budget.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{GiftPicks, Market}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @budgets [50, 100, 200]
  @main_budget 100
  # The cheapest Elite Trainer Box is often just over the largest budget, and
  # that is the next step a parent asks about.
  @ceiling 1_000

  @impl true
  def topic, do: :gift_guide

  @impl true
  def slug, do: "prezent-karty-pokemon"

  @impl true
  def title(_data), do: "Co kupić dziecku, które zbiera karty Pokémon, za " <> budgets_phrase()

  @impl true
  def description(nil) do
    "Co kupić dziecku, które zbiera karty Pokémon, za " <>
      budgets_list() <>
      ": produkty z ceną, sklepem i dostawą."
  end

  def description(%{main: %{picks: [one]}}) do
    "Za " <>
      budget(@main_budget) <>
      " z dostawą kupisz dziś jeden rodzaj produktu: " <>
      kind_label(one.type, one.packs) <>
      " za " <>
      Format.price(one.price) <>
      ". Sklep i dostawa przy produkcie."
  end

  def description(%{main: %{picks: picks}}) when picks != [] do
    "Za " <>
      budget(@main_budget) <>
      " z dostawą kupisz dziś " <>
      kind_count(length(picks)) <>
      " w sklepach, które sprawdzamy, od " <>
      Format.price(cheapest(picks).price) <>
      " do " <>
      Format.price(dearest(picks).price) <>
      ". Przy każdym sklep i dostawa."
  end

  def description(%{main: %{picks: []}, budgets: budgets}) do
    if Enum.any?(budgets, &(&1.picks != [])) do
      "Za " <>
        budget(@main_budget) <>
        " z dostawą nie ma dziś produktu; w innych budżetach są produkty. " <>
        "Sklepy i dostawy przy produktach."
    else
      description(nil)
    end
  end

  def description(_no_picks), do: description(nil)

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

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
    main = Enum.find(budgets, &Decimal.eq?(&1.budget, Decimal.new(@main_budget)))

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
    # a cheaper one the shop never photographed.
    with_photo = Enum.filter(picks, & &1.image)
    pool = if with_photo == [], do: picks, else: with_photo
    sorted = Enum.sort_by(pool, & &1.price, {:desc, Decimal})

    Enum.find(sorted, &(not MapSet.member?(shown, &1.id))) || List.first(sorted)
  end

  defp pick_row(region, pick, photos) do
    photo = Map.get(photos, pick.product.id, %{})

    %{
      id: pick.product.id,
      name: pick.product.name,
      path: Paths.page_path(region, {:product, pick.product.slug}),
      type: pick.type,
      packs: pick.packs,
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

  defp cheapest(picks), do: Enum.min_by(picks, & &1.price, Decimal)
  defp dearest(picks), do: Enum.max_by(picks, & &1.price, Decimal)

  defp etb_pick(region) do
    case GiftPicks.for_budgets([@ceiling], region.market).budgets do
      [%{picks: picks}] ->
        picks
        |> Enum.filter(&(&1.type in [:elite_trainer_box, :pokemon_center_etb]))
        |> Enum.min_by(& &1.price, Decimal, fn -> nil end)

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

  # The kinds GiftPicks returns, named as the product pages name them.
  defp kind_label(:booster, _packs), do: "booster"
  defp kind_label(:sleeved_booster, _packs), do: "Sleeved Booster"
  defp kind_label(:blister, 1), do: "blister z 1 boosterem"
  defp kind_label(:blister, 3), do: "blister z 3 boosterami"

  defp kind_label(:blister, packs) when is_integer(packs),
    do: "blister z " <> Format.number(packs) <> " boosterami"

  defp kind_label(:blister, _packs), do: "blister"
  defp kind_label(:three_pack, _packs), do: "blister z 3 boosterami"
  defp kind_label(:premium_checklane, _packs), do: "Premium Checklane"

  defp kind_label(:other_blister, packs) when is_integer(packs),
    do: "blister z " <> Format.number(packs) <> " boosterami"

  defp kind_label(:other_blister, _packs), do: "blister"
  defp kind_label(:booster_bundle, _packs), do: "Booster Bundle"
  defp kind_label(:elite_trainer_box, _packs), do: "Elite Trainer Box (ETB)"
  defp kind_label(:pokemon_center_etb, _packs), do: "Pokémon Center Elite Trainer Box"
  defp kind_label(:tin, _packs), do: "tin"
  defp kind_label(:mini_tin, _packs), do: "mini tin"
  defp kind_label(:collection, _packs), do: "pudełko kolekcjonerskie"
  defp kind_label(:booster_box, _packs), do: "Booster Box"
  defp kind_label(:build_and_battle, _packs), do: "Build & Battle Box"
  defp kind_label(kind, _packs), do: kind |> Atom.to_string() |> String.replace("_", " ")

  defp kind_count(1), do: "1 rodzaj produktu"
  defp kind_count(2), do: "2 rodzaje produktów"
  defp kind_count(3), do: "3 rodzaje produktów"
  defp kind_count(4), do: "4 rodzaje produktów"
  defp kind_count(count), do: Format.number(count) <> " rodzajów produktów"

  @impl true
  def blocks(%{budgets: budgets} = data) do
    if Enum.all?(budgets, &(&1.picks == [])) do
      [
        {:lead,
         "Dziś żaden sklep, który sprawdzamy, nie ma w magazynie zapieczętowanego " <>
           "produktu w naszych budżetach. Lista wróci przy kolejnym odczycie."},
        {:p, where_text(data)}
      ]
    else
      [
        {:lead, lead(data)},
        {:chips, chips(data)},
        tiles_section(data.budgets),
        {:h2, "Porównanie budżetów"},
        {:table, ["Budżet", "Rodzaje", "Najtańsza propozycja", "Najdroższa propozycja"],
         budget_cells(data.budgets)},
        {:p, where_text(data)}
      ]
      |> List.flatten()
      |> Enum.reject(&(&1 in [nil, false]))
    end
  end

  defp lead(%{main: %{picks: [], budget: budget}}) do
    "Za " <>
      Format.shop_price(budget) <> " z dostawą nie ma dziś produktu. " <> basis_sentence()
  end

  defp lead(%{main: %{picks: [one], budget: budget}}) do
    "Za " <>
      Format.shop_price(budget) <>
      " z dostawą sklepy, które sprawdzamy, sprzedają dziś jeden rodzaj produktu: " <>
      kind_label(one.type, one.packs) <>
      " za " <>
      Format.price(one.price) <>
      ". " <> basis_sentence()
  end

  defp lead(%{main: %{picks: picks, budget: budget}}) do
    cheap = cheapest(picks)
    dear = dearest(picks)

    "Za " <>
      Format.shop_price(budget) <>
      " z dostawą kupisz dziś " <>
      kind_count(length(picks)) <>
      "; najtańszy to " <>
      kind_label(cheap.type, cheap.packs) <>
      " za " <>
      Format.price(cheap.price) <>
      ", najdroższy – " <>
      kind_label(dear.type, dear.packs) <>
      " za " <>
      Format.price(dear.price) <>
      ". " <> basis_sentence()
  end

  # Every figure in a budget is the delivered one, so the lead can promise the
  # total it compares.
  defp basis_sentence do
    "Cena w budżecie zawiera dostawę: u polskiego sklepu doliczamy jego cennik, " <>
      "sklep z zagranicy ma ją w cenie."
  end

  # One product per budget, so the title's three amounts each show what they
  # buy; a budget that nothing fits is named in a sentence instead of a tile.
  defp tiles_section(budgets) do
    tiles = budgets |> Enum.map(&tile/1) |> Enum.reject(&is_nil/1)

    case tiles do
      [] ->
        []

      tiles ->
        [
          {:h2, "Co kupisz w każdym budżecie"},
          {:products, tiles},
          missing_note(budgets)
        ]
    end
  end

  defp tile(%{featured: nil}), do: nil

  defp tile(%{budget: amount, featured: pick}) do
    %{
      name: pick.name,
      price: Format.price(pick.price),
      note: budget(amount) <> " · " <> pick.shop <> " · " <> basis_phrase(pick),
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
      amounts -> {:p, "Za " <> join_last(amounts) <> " nie ma dziś produktu."}
    end
  end

  defp chips(data) do
    [cheapest_chip(data.cheapest), packs_chip(data.most_packs), etb_chip(data.etb)]
    |> Enum.reject(&is_nil/1)
  end

  defp cheapest_chip(nil), do: nil

  defp cheapest_chip(pick) do
    %{
      label: "Najtańszy produkt",
      value: Format.price(pick.price),
      caption: kind_label(pick.type, pick.packs),
      detail: shop_note(pick)
    }
  end

  defp packs_chip(nil), do: nil

  defp packs_chip(pick) do
    %{
      label: "Najwięcej boosterów",
      value: Format.boosters(pick.packs),
      caption: kind_label(pick.type, pick.packs) <> " za " <> Format.price(pick.price),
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
          do: "powyżej budżetu " <> budget(@budgets |> Enum.max()),
          else: "w budżecie " <> budget(@budgets |> Enum.max())
        ),
      detail: shop_note(pick)
    }
  end

  defp basis_phrase(%{basis: :abroad}), do: "z dostawą do Polski"
  defp basis_phrase(_pick), do: "z dostawą"

  defp shop_note(%{basis: :abroad} = pick), do: pick.shop <> " · z dostawą do Polski"
  defp shop_note(pick), do: pick.shop <> " · z dostawą"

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
    "Ceny dotyczą wersji angielskiej. Warunki dostawy każdego sklepu są na " <>
      link(data.shops_path, "stronie sklepów") <>
      ", a wszystkie produkty na stanie, od najtańszego, na " <>
      link(data.products_path, "liście produktów") <> "."
  end

  defp budgets_phrase do
    @budgets
    |> Enum.map(&budget/1)
    |> then(fn
      [one] -> one
      [a, b] -> a <> " albo " <> b
      many -> (Enum.drop(many, -1) |> Enum.join(", ")) <> " albo " <> List.last(many)
    end)
  end

  defp budgets_list do
    @budgets
    |> Enum.map(&budget/1)
    |> join_last()
  end

  defp budget(value), do: Format.shop_price(Decimal.new(value))

  defp join_last([one]), do: one
  defp join_last([a, b]), do: a <> " i " <> b

  defp join_last(items),
    do: (Enum.drop(items, -1) |> Enum.join(", ")) <> " i " <> List.last(items)

  defp link(nil, text), do: text
  defp link(path, text), do: ArticleText.link(text, path)
end
