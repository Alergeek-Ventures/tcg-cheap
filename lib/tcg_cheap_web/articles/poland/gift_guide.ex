defmodule TcgCheapWeb.Articles.Poland.GiftGuide do
  @moduledoc """
  Poland's "Co kupić dziecku, które zbiera karty Pokémon, za 50, 100 albo
  200 zł": one safe gift for each budget — something a child opens, with a
  card that is certain inside, and the money left spent on the newest set's
  boosters at the same shop.

  Every price and product comes at render time from
  `TcgCheap.Sealed.BoosterGuide.guide/1` for Poland's market, at the item
  price a Polish shop prints, delivery not counted. A safe gift is a blister,
  a tin, a collection or an Elite Trainer Box of a recent set, in stock at a
  Polish shop, within the budget, carrying a card as well as boosters, and one
  the guide does not call expensive today. Of those the closest to the budget
  from below wins, never a gift a smaller budget already shows. Money left
  over buys at most two loose boosters of the newest regular set at the same
  shop, so one gift never means two parcels. A budget no box fits (the 50 zł
  one) is those boosters instead, at most three. Each budget is a tile: the
  photos of what it buys, the contents in a child's words, one sentence about
  what makes it safe, and the total with its shop. The budgets are this
  article's own constant and the prose reads them back rather than repeating
  the amounts.

  The shops' delivery stands once, under the budgets, and is never added to a
  price; the surcharge a box carries over its boosters is a link to the
  booster price page rather than a figure here. Below the section the page
  explains each kind with one concrete product a Polish shop has in stock,
  whose contents the catalogue records: its photo, what the box holds and what
  a child does with it. The fun, the evening together and the three things not
  to buy first are the guide's own advice; every "not first" links the article
  that explains it.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{BoosterGuide, Market, Shops, Summary}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @budgets [50, 100, 200]

  # The kinds the page explains beside the budgets: what a first gift usually
  # is.
  @explained_kinds [:booster, :blister, :tin, :collection, :elite_trainer_box, :deck]

  # The gifts a budget can show: a product a child opens, with a card that is
  # certain inside, ordered by what a parent reaches for first on one price.
  @blister_types [:three_pack, :blister, :other_blister, :premium_checklane]
  @tin_types [:tin, :mini_tin]
  @safe_types @blister_types ++
                @tin_types ++ [:collection, :elite_trainer_box, :pokemon_center_etb]

  @impl true
  def topic, do: :gift_guide

  @impl true
  def slug, do: "prezent-karty-pokemon"

  @impl true
  def title(_data), do: "Co kupić dziecku, które zbiera karty Pokémon, za " <> budgets_phrase()

  @impl true
  def description(nil) do
    "Co kupić dziecku, które zbiera karty Pokémon, za " <>
      budgets_list() <> ": boostery i pudełka z polskich sklepów, ceny bez dostawy."
  end

  def description(%{budgets: budgets}) do
    case budgets_line(budgets) do
      nil ->
        description(nil)

      line ->
        line = line <> " Ceny bez dostawy."
        if String.length(line) <= 160, do: line, else: description(nil)
    end
  end

  def description(_no_budgets), do: description(nil)

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    guide = BoosterGuide.guide(region.market)
    booster = loose_booster(guide, region)
    budgets = gift_rows(guide, region)
    {kinds, etb_sleeves} = kind_rows(region)

    %{
      today: guide.today,
      budgets: budgets,
      booster: booster,
      abroad: cheapest_abroad(guide),
      kinds: kinds,
      etb_sleeves: etb_sleeves,
      surcharge_path: Paths.page_path(region, :booster_prices) <> "#doplata-title",
      shops_path: Paths.page_path(region, :shops),
      products_path: Paths.products(sort: :asc),
      boosters_path: Paths.products(rodzaj: "boosters"),
      cards_path: Paths.page_path(region, :cards),
      scanner_path: Paths.scanner(),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      languages_path: Paths.page_path(region, {:article, :card_languages}),
      grading_path: Paths.page_path(region, {:article, :grading})
    }
  end

  # The single booster the booster price page calls "booster from": the
  # cheapest one of a regular set, a set with a Booster Box, the newer set on a
  # tie (the guide lists sets newest first). Nil when no Polish shop has one.
  defp loose_booster(guide, region) do
    case regular_set(guide) do
      nil -> nil
      set -> booster_row(set.booster, set.name, region)
    end
  end

  defp booster_row(booster, set, region) do
    %{
      name: booster.product.name,
      product_id: booster.product.id,
      product_kind: booster.product.kind,
      set: set,
      price: booster.domestic.price,
      shop_key: booster.domestic.shop,
      shop: Shops.name(booster.domestic.shop),
      path: Paths.page_path(region, {:product, booster.product.slug}),
      cards: pack_cards(booster.product)
    }
  end

  # The cards the recorded contents say one booster holds: the pack's random
  # cards, not its energy or code card. Nil when the catalogue does not say.
  defp pack_cards(%{id: id}) do
    case Sealed.get_product!(id, load: [:contents]) do
      %{contents: %{items: [_ | _] = items}} ->
        count =
          items
          |> Enum.filter(&(&1.type == :other and is_binary(Map.get(&1, :name))))
          |> Enum.map(& &1.quantity)
          |> Enum.sum()

        if count > 0, do: count, else: nil

      _no_contents ->
        nil
    end
  end

  # The cheapest booster of a regular set with delivery to Poland, for the day
  # no Polish shop has one in stock.
  defp cheapest_abroad(guide) do
    guide.sets
    |> Enum.filter(&(&1.booster_box? and &1.booster.abroad))
    |> Enum.map(& &1.booster)
    |> Enum.reduce(nil, fn booster, best ->
      if best == nil or Decimal.lt?(booster.abroad.price, best.abroad.price),
        do: booster,
        else: best
    end)
    |> case do
      nil ->
        nil

      booster ->
        %{
          set: booster.product.set_name,
          price: booster.abroad.price,
          shop: Shops.name(booster.abroad.shop)
        }
    end
  end

  # The three budgets, one safe gift each: a box of a recent set with a card
  # that is certain inside, the money left spent on the newest set's loose
  # boosters at the same shop, or those boosters alone when no box fits.
  defp gift_rows(guide, region) do
    set = regular_set(guide)
    gifts = build_gifts(guide, set, region, @budgets, nil)

    photos = gift_photos(gifts)
    Enum.map(gifts, &put_photos(&1, photos))
  end

  # The newest regular set with a Polish booster in stock: the "booster from"
  # the booster price page names, the newer set when two cost the same.
  defp regular_set(guide) do
    guide.sets
    |> Enum.filter(&(&1.booster_box? and &1.booster.domestic))
    |> Enum.reduce(nil, fn set, best ->
      if best == nil or
           Decimal.lt?(set.booster.domestic.price, best.booster.domestic.price),
         do: set,
         else: best
    end)
  end

  # A budget's gift, then the next budget above it: the larger one never shows
  # a product the smaller one already covers, so each budget buys more.
  defp build_gifts(_guide, _set, _region, [], _floor), do: []

  defp build_gifts(guide, set, region, [value | rest], floor) do
    budget = Decimal.new(value)

    gift =
      case best_gift(guide, budget, floor) do
        nil -> booster_gift(set, budget, region)
        row -> product_gift(set, row, budget, region)
      end

    [gift | build_gifts(guide, set, region, rest, next_floor(gift, floor))]
  end

  # The next budget's floor is this gift's total; a budget with nothing in
  # stock leaves the floor where it was.
  defp next_floor(%{items: items}, _floor), do: amount(items)
  defp next_floor(_empty, floor), do: floor

  # The safe gift closest to the budget from below: a blister, a tin, a
  # collection or an Elite Trainer Box of a recent set, in stock at a Polish
  # shop, with a card as well as boosters, at a price the guide does not call
  # expensive. A price the guide has no verdict for is allowed.
  defp best_gift(guide, budget, floor) do
    names = MapSet.new(guide.sets, & &1.name)

    guide.by_type
    |> Map.values()
    |> List.flatten()
    |> Enum.uniq_by(& &1.product.id)
    |> Enum.filter(&safe_gift?(&1, names, budget, floor))
    |> Enum.reduce(nil, &closer(&1, &2, guide))
  end

  defp safe_gift?(row, names, budget, floor) do
    safe_kind?(row) and cheap_enough?(row.domestic && row.domestic.price, budget, floor) and
      recent_set?(row, names)
  end

  # Something a child opens and a card that is certain inside.
  defp safe_kind?(row) do
    row.type in @safe_types and is_integer(row.boosters) and row.boosters > 0 and
      Enum.any?(List.wrap(row.items), &card?/1)
  end

  defp cheap_enough?(nil, _budget, _floor), do: false

  defp cheap_enough?(price, budget, floor) do
    Decimal.lte?(price, budget) and (floor == nil or Decimal.gt?(price, floor))
  end

  # A set the guide knows, at a price it does not call expensive today.
  defp recent_set?(row, names) do
    row.verdict.status != :expensive and MapSet.member?(names, row.product.set_name)
  end

  # The dearest price wins; on one price the kind a parent reaches for first,
  # then the newer set.
  defp closer(row, nil, _guide), do: row

  defp closer(row, best, guide) do
    cond do
      Decimal.gt?(row.domestic.price, best.domestic.price) -> row
      Decimal.lt?(row.domestic.price, best.domestic.price) -> best
      type_rank(row.type) < type_rank(best.type) -> row
      type_rank(row.type) > type_rank(best.type) -> best
      newer?(guide, row, best) -> row
      true -> best
    end
  end

  defp type_rank(type) when type in @blister_types, do: 0
  defp type_rank(type) when type in @tin_types, do: 1
  defp type_rank(:collection), do: 2
  defp type_rank(type) when type in [:elite_trainer_box, :pokemon_center_etb], do: 3
  defp type_rank(_type), do: 4

  defp newer?(guide, row, best) do
    position = fn name -> Enum.find_index(guide.sets, &(&1.name == name)) || 99 end
    position.(row.product.set_name) < position.(best.product.set_name)
  end

  # A box and, when the money still buys them at that shop, at most two of the
  # newest regular set's loose boosters: one gift, one parcel.
  defp product_gift(set, row, budget, region) do
    item = product_item(row, region)
    left = Decimal.sub(budget, item.price)
    extra = booster_item(set, row.domestic.shop, left, 2, region)

    gift(budget, row.domestic.shop, [item | List.wrap(extra)], row.type)
  end

  # No box fits: the newest regular set's loose boosters, at most three, from
  # the cheapest Polish shop that has them.
  defp booster_gift(nil, budget, _region), do: empty_gift(budget, nil)

  defp booster_gift(set, budget, region) do
    case booster_item(set, set.booster.domestic.shop, budget, 3, region) do
      nil -> empty_gift(budget, set)
      item -> gift(budget, item.shop_key, [item], :boosters)
    end
  end

  defp booster_item(nil, _shop_key, _budget, _cap, _region), do: nil

  defp booster_item(set, shop_key, budget, cap, region) do
    case Enum.find(set.booster.verdict.shop_prices, &(&1.shop == shop_key)) do
      nil ->
        nil

      %{price: %Decimal{} = price} ->
        case fitting(budget, price, cap) do
          0 ->
            nil

          count ->
            %{
              type: :booster,
              count: count,
              set: set.name,
              name: set.booster.product.name,
              product_id: set.booster.product.id,
              kind: set.booster.product.kind,
              path: Paths.page_path(region, {:product, set.booster.product.slug}),
              price: price,
              shop_key: shop_key,
              shop: Shops.name(shop_key)
            }
        end
    end
  end

  # How many fit, never more than the cap and never fewer than none.
  defp fitting(%Decimal{} = budget, %Decimal{} = price, cap) do
    budget
    |> Decimal.div(price)
    |> Decimal.round(0, :floor)
    |> Decimal.to_integer()
    |> max(0)
    |> min(cap)
  end

  defp product_item(row, region) do
    items = List.wrap(row.items)

    card_groups =
      items
      |> Enum.filter(&card?/1)
      |> Enum.group_by(& &1.type)
      |> Enum.sort_by(fn {type, _group} -> card_rank(type) end)
      |> Enum.map(fn {type, group} -> {type, group |> Enum.map(&quantity/1) |> Enum.sum()} end)

    %{
      type: row.type,
      count: 1,
      set: row.product.set_name,
      name: row.product.name,
      product_id: row.product.id,
      kind: row.product.kind,
      path: Paths.page_path(region, {:product, row.product.slug}),
      price: row.domestic.price,
      shop_key: row.domestic.shop,
      shop: Shops.name(row.domestic.shop),
      boosters: row.boosters,
      cards: card_groups |> Enum.map(&elem(&1, 1)) |> Enum.sum(),
      card_texts: Enum.map(card_groups, fn {type, count} -> card_text(type, count) end),
      card_words: Enum.map(card_groups, fn {type, count} -> card_lead_word(type, count) end),
      others:
        items
        |> Enum.reject(&(&1.type == :booster or card?(&1)))
        |> Enum.map(&short_other/1)
        |> Enum.reject(&is_nil/1)
    }
  end

  defp quantity(item), do: Map.get(item, :quantity, 1)

  defp card?(%{type: type}), do: type in [:promo_card, :oversize_card, :card]
  defp card?(_item), do: false

  defp card_rank(:promo_card), do: 0
  defp card_rank(:oversize_card), do: 1
  defp card_rank(:card), do: 2
  defp card_rank(_type), do: 3

  # A recorded extra in the words a child cares about: its name up to the
  # measurements the shop adds, and its count when there is more than one.
  defp short_other(%{name: name} = item) when is_binary(name) do
    name = name |> String.split(",") |> hd() |> String.trim() |> Format.recorded()

    case quantity(item) do
      1 -> name
      count -> Format.number(count) <> " × " <> name
    end
  end

  defp short_other(_item), do: nil

  defp gift(budget, shop_key, items, shape) do
    %{
      budget: budget,
      label: "Do " <> Format.shop_price(budget),
      items: items,
      lead: lead_phrase(items),
      what: what(items),
      safety: safety(shape, items),
      total: Format.price(amount(items)) <> " w " <> where(shop_key)
    }
  end

  defp amount(items) when is_list(items),
    do:
      Enum.reduce(items, Decimal.new(0), fn item, sum ->
        Decimal.add(sum, Decimal.mult(item.price, item.count))
      end)

  defp amount(_empty), do: Decimal.new(0)

  defp where(shop_key), do: locative(%{key: shop_key, name: Shops.name(shop_key)})

  # What the gift is, in a child's words, its product and its boosters linked
  # to their pages.
  defp what([%{type: :booster} = item]) do
    link(item.path, sentence_start(booster_words(item.count) <> " " <> item.set))
  end

  defp what([product | extras]) do
    sentence_start(link(product.path, noun(product.type))) <>
      ": " <> contents(product) <> extras_text(extras)
  end

  defp extras_text([]), do: ""

  defp extras_text(extras),
    do: ", a do tego " <> Enum.map_join(extras, " i ", &link(&1.path, booster_words(&1.count)))

  defp contents(item) do
    ([Format.boosters(item.boosters) | item.card_texts] ++
       item.others ++ [container_text(item.type)])
    |> Enum.reject(&(&1 in [nil, ""]))
    |> join_last()
  end

  defp container_text(type) when type in @tin_types, do: "metalowe pudełko na karty"
  defp container_text(_type), do: nil

  defp noun(type) when type in @blister_types, do: "Blister"
  defp noun(type) when type in @tin_types, do: "Puszka"

  defp noun(type) when type in [:collection, :elite_trainer_box, :pokemon_center_etb],
    do: "Pudełko"

  defp noun(_type), do: "Zestaw"

  defp booster_words(1), do: "booster"
  defp booster_words(2), do: "dwa boostery"
  defp booster_words(3), do: "trzy boostery"
  defp booster_words(count), do: Format.boosters(count)

  defp sentence_start(text) do
    case String.next_grapheme(text) do
      {first, rest} -> String.upcase(first) <> rest
      nil -> text
    end
  end

  # The lead's clause: what it buys, and the boosters added to a box, without
  # the links the tile carries.
  defp lead_phrase([%{type: :booster} = item]),
    do: booster_words(item.count) <> " " <> item.set

  defp lead_phrase([product | extras]) do
    String.downcase(noun(product.type)) <>
      " z " <> boosters_with(product.boosters) <> cards_with(product) <> extras_lead(extras)
  end

  defp boosters_with(1), do: "boosterem"
  defp boosters_with(count), do: Format.number(count) <> " boosterami"

  defp cards_with(%{card_words: []}), do: ""
  defp cards_with(%{card_words: words}), do: " i " <> Enum.join(words, " i ")

  defp extras_lead([]), do: ""

  defp extras_lead(extras),
    do: ", a do tego " <> Enum.map_join(extras, " i ", &booster_words(&1.count))

  defp card_text(type, 1), do: plural(1, contents_forms(type))

  defp card_text(type, count),
    do: Format.number(count) <> " " <> plural(count, contents_forms(type))

  defp card_lead_word(type, 1), do: plural(1, card_forms(type))

  defp card_lead_word(type, count),
    do: Format.number(count) <> " " <> plural(count, card_forms(type))

  defp card_forms(:promo_card), do: ["kartą promo", "kartami promo", "kartami promo"]

  defp card_forms(:oversize_card),
    do: ["dużą kartą", "dużymi kartami", "dużymi kartami"]

  defp card_forms(_type), do: ["kartą", "kartami", "kartami"]

  defp safety(:boosters, _items), do: "Jest co otwierać, a karty są z najnowszego zestawu."

  defp safety(type, [product | _items]) when type in @blister_types do
    if product.cards > 1 do
      "Karty promo są pewne, więc nawet pechowe boostery nie zepsują prezentu."
    else
      "Jedna karta jest pewna, więc nawet pechowe boostery nie zepsują prezentu."
    end
  end

  defp safety(_type, _items),
    do: "Po otwarciu zostaje pudełko, w którym dziecko trzyma karty."

  defp empty_gift(budget, set) do
    %{
      budget: budget,
      label: "Do " <> Format.shop_price(budget),
      empty: nearest_sentence(set)
    }
  end

  defp nearest_sentence(nil) do
    "Dziś żaden polski sklep nie ma w magazynie zestawu z kartą i boosterami."
  end

  defp nearest_sentence(set) do
    "Dziś żaden zestaw z kartą i boosterami nie mieści się w tej cenie; " <>
      "najbliżej jest booster " <>
      set.name <>
      " za " <>
      Format.price(set.booster.domestic.price) <>
      " (" <>
      Shops.name(set.booster.domestic.shop) <> ")."
  end

  # The pictures the tiles show, by product id: the stored photos and the
  # placeholder's flag. A shop's own image is on a host the page's CSP does not
  # load, so a product without a stored photo gets the placeholder.
  defp gift_photos(gifts) do
    ids =
      gifts
      |> Enum.flat_map(&Map.get(&1, :items, []))
      |> Enum.map(& &1.product_id)
      |> Enum.uniq()

    case ids do
      [] ->
        %{}

      ids ->
        Sealed.list_products!(
          query: [filter: [id: [in: ids]]],
          load: [
            :stored_photo_small_url,
            :stored_photo_card_url,
            :stored_photo_page_url,
            :photo_placeholder
          ]
        )
        |> Map.new(&{&1.id, &1})
    end
  end

  defp put_photos(gift, photos) do
    case Map.get(gift, :items) do
      nil ->
        gift

      items ->
        items =
          Enum.map(items, &Map.merge(&1, photo_fields(Map.get(photos, &1.product_id))))

        %{gift | items: items}
    end
  end

  # The photo URLs one tile needs: the 192 px thumbnail it falls back to, the
  # wider variants the tile asks for by width, and the blur preview.
  defp photo_fields(nil),
    do: %{image: nil, photo: nil, page_photo: nil, placeholder: nil}

  defp photo_fields(product) do
    small = product.stored_photo_small_url

    %{
      image: small,
      photo: product.stored_photo_card_url || small,
      page_photo: product.stored_photo_page_url || product.stored_photo_card_url,
      placeholder: product.photo_placeholder
    }
  end

  # One concrete product of each kind: in stock at a Polish shop, with the
  # contents the catalogue records, and with a picture. The newest sets the
  # guide prices supply the boxes; a ready deck is a kind of its own. Returns
  # the rows and the number of sleeves the box it shows records.
  defp kind_rows(region) do
    guide = BoosterGuide.guide(region.market)
    current = MapSet.new(guide.boosters, & &1.product.set_name)

    products =
      Sealed.list_products!(
        query: [filter: [edition: :en, kind: [in: @explained_kinds]]],
        load: [
          :stored_photo_small_url,
          :stored_photo_card_url,
          :stored_photo_page_url,
          :photo_placeholder
        ]
      )
      |> Enum.filter(fn product ->
        (MapSet.member?(current, product.set_name) or product.kind == :deck) and
          contents?(product) and photo?(product)
      end)

    summaries =
      products
      |> Summary.list(DateTime.utc_now(), region.market)
      |> Enum.filter(fn %{verdict: verdict} ->
        Enum.any?(verdict.shop_prices, &Market.domestic?(&1.shop, region.market))
      end)

    rows =
      for kind <- @explained_kinds, row = pick_kind(summaries, kind) do
        path = Paths.page_path(region, {:product, row.product.slug})

        %{
          kind: kind,
          name: kind_title(kind),
          text: [
            kind_text(kind, row.product),
            contents_sentence(kind, row.product.contents, path)
          ],
          image: row.product.stored_photo_small_url,
          photo: row.product.stored_photo_card_url || row.product.stored_photo_small_url,
          page_photo: row.product.stored_photo_page_url || row.product.stored_photo_card_url,
          placeholder: row.product.photo_placeholder,
          product: row.product.name,
          path: path,
          contents: row.product.contents
        }
      end

    {rows, sleeves_in_etb(rows)}
  end

  # The step that tells a parent to buy sleeves names the box's own when the
  # box on this page records them, and the number of sleeves it records.
  defp sleeves_in_etb(rows) do
    with %{contents: %{items: items}} <- Enum.find(rows, &(&1.kind == :elite_trainer_box)),
         %{quantity: quantity} when is_integer(quantity) <-
           Enum.find(items, &(&1.type == :sleeves)) do
      quantity
    else
      _none -> nil
    end
  end

  # The cheapest product of the kind that a Polish shop has in stock, whose
  # contents the catalogue records and whose picture exists. A deck that is
  # not a League deck comes before one that is.
  defp pick_kind(summaries, kind) do
    summaries
    |> Enum.filter(&(&1.product.kind == kind))
    |> Enum.sort_by(fn row -> {league_deck?(row.product), price(row)} end)
    |> List.first()
  end

  defp contents?(%{contents: %{items: [_ | _]}}), do: true
  defp contents?(_product), do: false

  defp photo?(product), do: is_binary(product.stored_photo_small_url)

  defp league_deck?(%{kind: :deck, name: name}) when is_binary(name),
    do: name =~ "League"

  defp league_deck?(_product), do: false

  defp price(%{verdict: %{cheapest: %{price: %Decimal{} = price}}}), do: price

  defp price(%{verdict: %{shop_prices: [_ | _] = shops}}),
    do: shops |> Enum.map(& &1.price) |> Enum.min(Decimal)

  defp kind_title(:booster), do: "Booster"
  defp kind_title(:blister), do: "Blister"
  defp kind_title(:elite_trainer_box), do: "Elite Trainer Box (ETB)"
  defp kind_title(:tin), do: "Puszka (tin)"
  defp kind_title(:collection), do: "Pudełko kolekcjonerskie"
  defp kind_title(:deck), do: "Gotowa talia"

  # One sentence on what a child does with that kind of product. The deck's
  # sentence says whether the example is a tournament deck for an older child.
  defp kind_text(:booster, _product),
    do: "Dziecko otwiera opakowanie samo, a karty od razu trafiają do kolekcji."

  defp kind_text(:blister, _product),
    do: "Dziecko otwiera boostery, a kartę promo odkłada od razu do kolekcji."

  defp kind_text(:elite_trainer_box, _product),
    do: "Po otwarciu dziecko ma gdzie trzymać karty i czym je zabezpieczyć."

  defp kind_text(:tin, _product),
    do: "Po otwarciu puszka zostaje dziecku na karty, a karta promo jest pewna."

  defp kind_text(:collection, _product),
    do: "Karty i dodatki z pudełka trafiają do kolekcji dziecka."

  defp kind_text(:deck, product) do
    if league_deck?(product) do
      "To talia turniejowa dla starszego dziecka, które już gra; na pierwszy " <>
        "zestaw lepsze będą dwie podstawowe talie."
    else
      "Dwie takie talie wystarczą, żeby zagrać i nauczyć się zasad."
    end
  end

  # What a child uses to keep the cards or to play: the sleeves, a box, dice or
  # a deck, the first of these the contents record.
  @gear_types [:sleeves, :deck, :deck_box, :storage_box, :dice]

  # "W tym pudełku:" and the few contents a child cares about: the boosters, the
  # promo cards by name, then the sleeves or a box or a deck, and "i drobne
  # dodatki" when the recorded list holds more. The product page carries the
  # full list.
  defp contents_sentence(:booster, %{items: items}, path) do
    "W tym opakowaniu: " <> pack_cards_text(items) <> "." <> full_contents(path)
  end

  defp contents_sentence(kind, %{items: items}, path) do
    kind_label =
      case kind do
        :blister -> "W tym blistrze: "
        :tin -> "W tej puszce: "
        _box -> "W tym pudełku: "
      end

    kind_label <> short_contents(items) <> "." <> full_contents(path)
  end

  # The random cards one booster holds, as its recorded contents count them.
  defp pack_cards_text(items) do
    case Enum.find(items, &(&1.type == :other and is_binary(Map.get(&1, :name)))) do
      %{quantity: count} when is_integer(count) ->
        Format.number(count) <>
          " " <> plural(count, ["losowa karta", "losowe karty", "losowych kart"])

      _none ->
        short_contents(items)
    end
  end

  defp full_contents(nil), do: ""

  defp full_contents(path) do
    " " <> link(path, "Pełna zawartość") <> " jest na stronie produktu."
  end

  defp short_contents(items) do
    boosters = Enum.filter(items, &(&1.type == :booster))
    cards = Enum.filter(items, &(&1.type in [:promo_card, :oversize_card, :card]))

    gear =
      Enum.find_value(@gear_types, fn type -> Enum.find(items, &(&1.type == type)) end)

    shown =
      [booster_phrase(boosters), cards_phrase(cards), gear && contents_item(gear)]
      |> Enum.reject(&is_nil/1)

    cond do
      shown == [] ->
        "drobne dodatki"

      Enum.any?(items, &left_out?(&1, cards, gear)) ->
        Enum.join(shown, ", ") <> " oraz drobne dodatki"

      true ->
        join_last(shown)
    end
  end

  defp left_out?(item, cards, gear) do
    item.type not in [:booster, :code_card] and item not in cards and item != gear
  end

  defp booster_phrase([]), do: nil

  defp booster_phrase([one]), do: contents_item(one)

  defp booster_phrase(boosters) do
    contents_item(%{
      type: :booster,
      quantity: boosters |> Enum.map(& &1.quantity) |> Enum.sum(),
      name: hd(boosters).name
    })
  end

  defp cards_phrase([]), do: nil

  defp cards_phrase(cards) do
    names = Enum.map(cards, &named_single/1)
    total = cards |> Enum.map(& &1.quantity) |> Enum.sum()

    cond do
      total == 1 ->
        contents_item(hd(cards))

      Enum.all?(names) ->
        Format.number(total) <>
          " " <>
          plural(total, contents_forms(hd(cards).type)) <> ": " <> join_last(names)

      true ->
        cards
        |> Enum.group_by(& &1.type)
        |> Enum.map(fn {type, group} ->
          contents_item(%{
            type: type,
            quantity: group |> Enum.map(& &1.quantity) |> Enum.sum(),
            name: nil
          })
        end)
        |> join_last()
    end
  end

  defp named_single(%{quantity: 1, name: name}) when is_binary(name), do: Format.recorded(name)
  defp named_single(_item), do: nil

  defp contents_item(%{type: :other, quantity: 1, name: name}) when is_binary(name),
    do: Format.recorded(name)

  defp contents_item(%{type: :other, quantity: quantity, name: name})
       when is_binary(name),
       do: Format.number(quantity) <> " × " <> Format.recorded(name)

  defp contents_item(%{type: :other} = item),
    do: plural(item.quantity, ["element", "elementy", "elementów"])

  defp contents_item(item) do
    name = if item.name, do: " " <> Format.recorded(item.name), else: ""
    count = if item.quantity == 1, do: "", else: Format.number(item.quantity) <> " "

    count <> plural(item.quantity, contents_forms(item.type)) <> name
  end

  defp contents_forms(:booster), do: ["booster", "boostery", "boosterów"]
  defp contents_forms(:promo_card), do: ["karta promo", "karty promo", "kart promo"]
  defp contents_forms(:oversize_card), do: ["duża karta", "duże karty", "dużych kart"]
  defp contents_forms(:card), do: ["karta", "karty", "kart"]
  defp contents_forms(:deck), do: ["talia", "talie", "talii"]
  defp contents_forms(:sleeves), do: ["koszulka", "koszulki", "koszulek"]
  defp contents_forms(:energy_cards), do: ["karta energii", "karty energii", "kart energii"]
  defp contents_forms(:dice), do: ["kość do gry", "kości do gry", "kości do gry"]

  defp contents_forms(:damage_counters),
    do: ["znacznik obrażeń", "znaczniki obrażeń", "znaczników obrażeń"]

  defp contents_forms(:coin), do: ["moneta", "monety", "monet"]
  defp contents_forms(:deck_box), do: ["pudełko na talię", "pudełka na talię", "pudełek na talię"]

  defp contents_forms(:storage_box),
    do: ["pudełko na karty", "pudełka na karty", "pudełek na karty"]

  defp contents_forms(:card_dividers), do: ["przekładka", "przekładki", "przekładek"]

  defp contents_forms(:player_guide),
    do: ["przewodnik gracza", "przewodniki gracza", "przewodników gracza"]

  defp contents_forms(:rule_sheet), do: ["zestaw zasad", "zestawy zasad", "zestawów zasad"]

  defp contents_forms(:code_card),
    do: [
      "karta z kodem do Pokémon TCG Live",
      "karty z kodem do Pokémon TCG Live",
      "kart z kodem do Pokémon TCG Live"
    ]

  defp contents_forms(:binder), do: ["album", "albumy", "albumów"]
  defp contents_forms(:playmat), do: ["mata do gry", "maty do gry", "mat do gry"]
  defp contents_forms(:figure), do: ["figurka", "figurki", "figurek"]
  defp contents_forms(:pin), do: ["przypinka", "przypinki", "przypinek"]
  defp contents_forms(:sticker), do: ["arkusz naklejek", "arkusze naklejek", "arkuszy naklejek"]
  defp contents_forms(_type), do: ["element", "elementy", "elementów"]

  defp plural(count, forms), do: ArticleText.plural(count, forms)

  @impl true
  def blocks(%{booster: nil} = data) do
    [{:lead, no_booster_lead(data)}, {:p, where_text(data)}]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      budget_section(data),
      kinds_section(data),
      fun_section(data),
      together_section(data),
      avoid_section(data),
      {:p, where_text(data)}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{budgets: budgets} = data) do
    case budgets_line(budgets) do
      nil -> no_price_lead(data)
      line -> line
    end
  end

  # The day a budget holds no booster and no gift box: the page still names
  # what the shops' prices are, never a bare "nothing".
  defp no_price_lead(_data) do
    "Dziś żaden polski sklep nie ma w magazynie boostera z bieżącego zestawu " <>
      "w cenie do " <> budget(@budgets |> Enum.max()) <> "."
  end

  # The day no Polish shop has a booster of a recent regular set: say so, and
  # name the cheapest one delivered to Poland.
  defp no_booster_lead(%{abroad: nil}) do
    "Dziś żaden polski sklep nie ma w magazynie boostera z bieżącego zestawu, " <>
      "a żaden sklep zagraniczny nie podaje ceny z dostawą do Polski."
  end

  defp no_booster_lead(%{abroad: abroad}) do
    "Dziś żaden polski sklep nie ma w magazynie boostera z bieżącego zestawu. " <>
      "Najtańszy z zagranicy to " <>
      abroad.set <> " za " <> Format.price(abroad.price) <> " z dostawą (" <> abroad.shop <> ")."
  end

  # What each budget buys: the two words the tiles use explained first, three
  # safe gifts, the two lines they share — the cards' language and condition
  # with where the prices come from, and the shops' delivery, said once — and
  # what to do when the child already collects one set. The surcharge a box
  # carries over its boosters is a link to the booster price page, not a figure
  # here.
  defp budget_section(%{budgets: budgets} = data) do
    [
      {:h2, "Z tym się nie pomylisz"},
      {:p, booster_explainer(data)},
      {:gifts, budgets},
      {:note, freshness_note(data)},
      {:note, delivery_note(data)},
      {:p, set_sentence(data)}
    ]
    |> Enum.reject(fn
      {:note, ""} -> true
      _block -> false
    end)
  end

  # What a booster and a promo card are, before the tiles use the words: the
  # pack's card count comes from the booster's recorded contents.
  defp booster_explainer(%{booster: %{cards: cards}}) when is_integer(cards) do
    "Booster to zafoliowana paczka " <>
      Format.number(cards) <>
      " losowych kart. Karta promo to jedna konkretna karta, która zawsze jest " <>
      "w opakowaniu."
  end

  defp booster_explainer(_data) do
    "Booster to zafoliowana paczka losowych kart. " <>
      "Karta promo to jedna konkretna karta, która zawsze jest w opakowaniu."
  end

  # The child already collects one set: buy that set's boosters, which the shops
  # list by set name.
  defp set_sentence(data) do
    "Jeśli dziecko zbiera już konkretny zestaw, " <>
      link(data.boosters_path, "kup boostery z niego") <>
      ": nazwa zestawu jest na opakowaniach, które ma w domu."
  end

  defp freshness_note(data) do
    "Wszystko jest po angielsku, zafoliowane i pochodzi z bieżących zestawów. " <>
      "Ceny z polskich sklepów, bez dostawy. " <>
      link(data.surcharge_path, "Ile dopłacasz za dodatki w pudełkach")
  end

  # The shops' delivery, said once for the whole section, the pickup that
  # lets a buyer skip it, and that one shop means paying it once.
  defp delivery_note(%{budgets: budgets}) do
    shops =
      budgets
      |> Enum.flat_map(&Map.get(&1, :items, []))
      |> Enum.map(& &1.shop_key)
      |> Enum.uniq()
      |> Enum.map(&Shops.fetch/1)
      |> Enum.flat_map(fn
        {:ok, shop} -> [shop]
        :error -> []
      end)

    known = for shop <- shops, shop.shipping_from, do: shop
    unknown = for shop <- shops, is_nil(shop.shipping_from), do: shop

    [
      delivery_sentence(known, unknown),
      pickup_sentence(shops),
      known != [] && "Kupując wszystko w jednym sklepie, płacisz ją raz."
    ]
    |> Enum.reject(&(&1 in [nil, false]))
    |> Enum.join(" ")
  end

  defp delivery_sentence([], []), do: nil
  defp delivery_sentence([], unknown), do: unknown_note(unknown)

  defp delivery_sentence(known, []),
    do: "Dostawa: " <> delivery_list(known) <> "."

  defp delivery_sentence(known, unknown),
    do: "Dostawa: " <> delivery_list(known) <> ". " <> unknown_note(unknown)

  defp delivery_list(shops) do
    Enum.map_join(shops, ", ", fn shop ->
      shop.name <> " od " <> Format.price(shop.shipping_from)
    end)
  end

  defp unknown_note([shop]), do: shop.name <> " nie podaje dziś ceny dostawy."

  defp unknown_note(shops),
    do: join_last(Enum.map(shops, & &1.name)) <> " nie podają dziś ceny dostawy."

  defp pickup_sentence(shops) do
    case for shop <- shops, shop.pickup_city, do: locative(shop) do
      [] -> nil
      names -> "Odbiór osobisty w " <> join_last(names) <> "."
    end
  end

  # The shop names that take a Polish locative after "w"; a brand keeps its
  # written form.
  @shop_locatives %{"kartonada" => "Kartonadzie"}

  defp locative(%{key: key, name: name}), do: Map.get(@shop_locatives, key, name)

  # What each kind of product holds and what a child does with it, one block
  # per kind with a stored photo of that kind.
  defp kinds_section(%{kinds: []}), do: []

  defp kinds_section(data) do
    [{:h2, "Co jest w środku i co z tym zrobić"} | Enum.map(data.kinds, &{:kind, &1})]
  end

  # The lead and the meta description read the three gifts back: one clause a
  # budget, the same words the tiles use and no arithmetic.
  defp budgets_line(budgets) do
    clauses =
      for %{budget: budget, lead: lead} <- budgets, is_binary(lead) do
        "Do " <> Format.shop_price(budget) <> ": " <> lead
      end

    case clauses do
      [] -> nil
      clauses -> Enum.join(clauses, ". ") <> "."
    end
  end

  # The three sources of fun, a short paragraph each: the surprise, the
  # collection and the game.
  defp fun_section(_data) do
    [
      {:h2, "Z czego jest frajda"},
      {:p,
       "Najpierw jest niespodzianka: dziecko otwiera opakowanie i nie wie, co " <>
         "wypadnie. Nawet jedno pudełko daje kilka takich momentów, a każda karta " <>
         "jest dla dziecka nowa."},
      {:p,
       "Potem zbieranie: karty w koszulkach trafiają do segregatora, a dziecko " <>
         "układa je zestawami i powoli domyka cały zestaw. Dubletami dziecko " <>
         "wymienia się z kolegami i tak zdobywa karty, których mu brakuje."},
      {:p,
       "Na końcu granie: dwie gotowe talie wystarczą, żeby zagrać przy stole, " <>
         "a zasady są prostsze niż wyglądają. Dziecko uczy się ich w praktyce, " <>
         "razem z tobą."}
    ]
  end

  # The same evening, in order: open, protect, check what it is worth, play.
  defp together_section(data) do
    [
      {:h2, "Jak to zrobić razem"},
      {:steps,
       [
         %{
           title: "Otwórz razem",
           text:
             "Dziecko otwiera opakowanie, a ty rozkładasz karty i szukasz " <>
               "najrzadszej: spójrz na symbol przy numerze karty – kółko to karta " <>
               "zwykła, romb niezwykła, gwiazda rzadka. Osobno odłóż błyszczące " <>
               "karty i te z obrazkiem na całą powierzchnię."
         },
         %{
           title: "Zabezpiecz karty",
           text: protect_text(data.etb_sleeves)
         },
         %{
           title: "Sprawdź, ile są warte",
           text:
             "Wpisz nazwę albo numer najlepszej karty w naszej wyszukiwarce " <>
               "lub zeskanuj ją skanerem. " <>
               link(data.cards_path, "Karty") <>
               " i " <> link(data.scanner_path, "skaner") <> " pokażą jej cenę."
         },
         %{
           title: "Zagraj",
           text:
             "Dwie gotowe talie wystarczą na pierwszą grę. Zasady krok po kroku " <>
               "opisuje " <>
               link(
                 "https://www.pokemon.com/static-assets/content-assets/cms2/pdf/trading-card-game/rulebook/30c_rulebook_en.pdf",
                 "oficjalny podręcznik Pokémon TCG"
               ) <> " (wersja z września 2026, sprawdzony 13 grudnia 2026)."
         }
       ]},
      {:diagram, rarity_diagram()}
    ]
  end

  # The second step's words: the sleeves the box on this page records are
  # named with their number, and a box without them recorded is not mentioned.
  defp protect_text(nil) do
    "Najlepsze karty włóż od razu do koszulek, resztę do segregatora albo " <>
      "pudełka. Kup koszulki i segregator."
  end

  defp protect_text(sleeves) do
    "Najlepsze karty włóż od razu do koszulek, resztę do segregatora albo pudełka. " <>
      "W Elite Trainer Box koszulki są już w zestawie (" <>
      Format.number(sleeves) <>
      " " <> plural(sleeves, ["sztuka", "sztuki", "sztuk"]) <> ")."
  end

  # The rarity symbols the card number stands beside: circle common, diamond
  # uncommon, star rare. A schematic, not a real card's mark.
  defp rarity_diagram do
    %{
      kind: :rarity_symbols,
      title: "Symbole rzadkości",
      description: "Trzy symbole obok numeru karty: kółko, romb i gwiazda.",
      callouts: [
        "Kółko: karta zwykła (common).",
        "Romb: karta niezwykła (uncommon).",
        "Gwiazda: karta rzadka (rare)."
      ]
    }
  end

  # The three gifts that look right and are not: each links the article that
  # explains why.
  defp avoid_section(data) do
    [
      {:h2, "Czego nie kupować na pierwszy prezent"},
      {:list,
       [
         "Nie kupuj pojedynczego boostera od nieznanego sprzedawcy: nie wiesz, " <>
           "czy opakowanie nie było otwarte. " <>
           link(data.fakes_path, "Jak rozpoznać podróbkę") <> ".",
         "Nie kupuj na pierwszy prezent boosterów japońskich, koreańskich ani " <>
           "chińskich: w Polsce zbiera się i gra kartami angielskimi. " <>
           link(data.languages_path, "Języki kart") <> ".",
         "Nie kupuj karty w plastikowej kasetce z oceną stanu: płacisz za stan " <>
           "i opakowanie, a dziecko i tak będzie chciało ją dotykać. " <>
           link(data.grading_path, "Grading kart") <> "."
       ]}
    ]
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
