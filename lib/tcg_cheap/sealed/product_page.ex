defmodule TcgCheap.Sealed.ProductPage do
  @moduledoc """
  What the product page shows, in the market's currency
  (`TcgCheap.Sealed.Market`, Poland by default): its shops' offers at their
  compared prices, the market's own price history and the Cardmarket
  references converted to its currency.
  """

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Set
  alias TcgCheap.Repo
  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{
    Catalogue,
    ComparableDays,
    ExpansionLogo,
    Expansions,
    Market,
    PriceGuide,
    Product,
    Shops,
    Stock,
    Summary
  }

  @history_days 90
  # A Cardmarket id fits PostgreSQL's bigint; a longer one names no product.
  @max_cardmarket_id 9_223_372_036_854_775_807
  # Products an out-of-stock product's page offers instead.
  @in_stock_from_set 4
  # Unrated offers (too few shops, or a Cardmarket comparison) rank between
  # normal and expensive ones.
  @offer_ranks %{good: 0, normal: 1, cardmarket: 2, insufficient_data: 2, expensive: 3}

  @doc "The days of price history the page shows."
  @spec history_days() :: pos_integer()
  def history_days, do: @history_days

  @doc """
  Everything the product page shows: today's verdict, the comparison with
  the days of the product's history that today's price can be compared with
  (`past`, `TcgCheap.Sealed.ComparableDays`), offers, 90 days of history, REBEL's
  suggested retail price when one matches, our single booster of the same
  edition for each set the contents name (`boosters`, by set name), their combined odds
  and cards (`booster_odds`) and, for any English single booster, its set's pull rates
  and cards (`booster_set`, nil for other products).

  In the market's currency: `offers` are its shops' offers, each `price` the
  item price without delivery; `history` is the market's (only Poland's
  carries the Cardmarket trend) and `eur_rate` the euro's rate in its
  currency.
  """
  @spec read(String.t(), DateTime.t(), Market.t()) :: {:ok, map()} | :error
  def read(slug, %DateTime{} = now, %Market{} = market \\ Market.poland()) do
    # The product and its booster products come first: they decide whether the
    # page shows a set's cards, and so whether it needs the shared lists at all.
    case Repo.checkout(fn -> plan_page(slug) end) do
      :error ->
        :error

      {:ok, plan} ->
        shared = shared_lists(plan)

        # One connection for the rest of the page: its reads share it, so the
        # page takes one checkout of the pool instead of one per query.
        Repo.checkout(fn -> read_page(plan, now, market, shared) end)
    end
  end

  # What the page shows, read together: the product itself and the booster
  # products its contents name.
  defp plan_page(slug) do
    case Sealed.get_product_by_slug!(slug, load: [:stored_photo_page_url, :photo_placeholder]) do
      nil ->
        :error

      product ->
        boosters = boosters(product)

        {:ok,
         %{
           product: product,
           boosters: boosters,
           odds_groups: booster_odds_groups(product, boosters)
         }}
    end
  end

  # The page's shared, cache-backed lists, resolved before the lease and only
  # when the page shows a set's cards: their loaders read the database on their
  # own connection, and a page without a set never uses them. A cold or
  # failing read therefore cannot delay a product page that would not show
  # them.
  defp shared_lists(%{product: product, boosters: boosters, odds_groups: groups} = plan) do
    if sets_shown?(plan) do
      %{
        expansion_names: Expansions.names(expansion_ids(product, boosters, groups)),
        expansion_logo_sources: ExpansionLogo.sources()
      }
    else
      %{}
    end
  end

  # The expansion ids the page's set reads will name: its own set's for a
  # single booster, and each booster product's a box's odds cover.
  defp expansion_ids(product, boosters, groups) do
    ids =
      Enum.map(groups, fn {name, _items} ->
        Map.fetch!(boosters, name).cardmarket_expansion_id
      end)

    ids = if set_booster?(product), do: [product.cardmarket_expansion_id | ids], else: ids

    Enum.reject(ids, &is_nil/1)
  end

  defp sets_shown?(%{product: product, odds_groups: groups}),
    do: groups != [] or set_booster?(product)

  defp read_page(
         %{product: product, boosters: boosters, odds_groups: groups} = plan,
         now,
         market,
         shared
       ) do
    today = DateTime.to_date(now)

    # A page that shows a set's cards prices them with the same rates as its
    # verdict: one context serves both. A page without a set needs only the
    # euro's rate.
    context =
      if sets_shown?(plan), do: Map.merge(Cards.Guide.context(market, today), shared)

    rate = if context, do: context.rate, else: Market.cardmarket_rate(market, today)

    priced =
      now
      |> Sealed.current_offers([product.id])
      |> Market.priced(market, today)
      # By the price compared in the verdict: a shop abroad's with delivery.
      |> Enum.sort_by(fn {offer, item, compared} ->
        {not offer.in_stock, Decimal.to_float(compared || item), offer.shop}
      end)

    # Two listings of one shop at one price and in one state read as one row
    # written twice.
    offers =
      priced
      |> Enum.uniq_by(fn {offer, item, _compared} ->
        {offer.shop, offer.in_stock, offer.preorder, Decimal.normalize(item)}
      end)
      |> Enum.map(fn {offer, item, _compared} -> %{offer | price: item} end)

    compared =
      for {offer, item, %Decimal{} = price} <- priced,
          do: Market.compared_offer(offer, item, price)

    since = Date.add(today, -(@history_days - 1))
    history = price_history(product.id, market, since)

    past_offers = Map.get(ComparableDays.offers([product.id], market, today), product.id, [])

    comparable_days =
      history
      |> with_last_stocked_day(product.id, since, market)
      |> ComparableDays.mark(Summary.cheapest(compared, market), past_offers, market)

    summary =
      Summary.of(
        product,
        compared,
        PriceGuide.usual_at_least(comparable_days, today),
        {rate, market},
        now
      )

    {:ok,
     Map.merge(summary, %{
       past: PriceGuide.past(comparable_days, summary.verdict.cheapest, today, market),
       offers: offers,
       compared: Map.new(priced, fn {offer, _item, compared} -> {offer.id, compared} end),
       history: history,
       today: today,
       eur_rate: rate,
       market: market,
       suggested_price:
         polish_only(market, fn -> Sealed.get_suggested_price_for_product!(product.id) end),
       retail_deals:
         polish_only(market, [], fn ->
           Sealed.list_current_retail_deals!(today, query: [filter: [product_id: product.id]])
         end),
       boosters: boosters,
       booster_odds: set_odds(groups, boosters, market, context),
       booster_set: booster_set(product, market, context)
     })}
  end

  @doc """
  The slug `slug` should carry instead, when it was built on an older name of
  its product: every product slug ends in its Cardmarket id
  (`TcgCheap.Sealed.Catalogue.slug/2`), so an old address still finds its
  product. The name part is decoration: any prefix before the id finds the
  product and answers with its current address. Nil when the address is the
  product's own, or no product's at all.
  """
  @spec moved_slug(String.t()) :: String.t() | nil
  def moved_slug(slug) do
    with [_, id] <- Regex.run(~r/-(\d{1,19})\z/, slug),
         id = String.to_integer(id),
         true <- id in 1..@max_cardmarket_id,
         [%Product{slug: current} | _] <- products_with_cardmarket_id(id) do
      if current == slug, do: nil, else: current
    else
      _no_product -> nil
    end
  end

  defp products_with_cardmarket_id(id) do
    Sealed.list_products!(query: [filter: [cardmarket_id: id], select: [:slug]])
  end

  @doc """
  What a product nobody has in stock can be swapped for from its own
  expansion: the other products of its edition in stock now with the best
  offers first (`products`, summaries, at most #{@in_stock_from_set}, see
  `best_offer_first/1`) and how many of the set's English cards are
  (`cards`). Nil for a product without an expansion.
  """
  @spec in_stock_from_set(Product.t(), DateTime.t(), Market.t()) ::
          %{products: [Summary.t()], cards: non_neg_integer()} | nil
  def in_stock_from_set(%Product{cardmarket_expansion_id: nil}, _now, _market), do: nil

  def in_stock_from_set(
        %Product{cardmarket_expansion_id: id} = product,
        %DateTime{} = now,
        %Market{} = market
      ) do
    # The market's in-stock filter can read the shared market stock; it is
    # resolved before the lease so its loader never runs on this connection.
    filter = Stock.in_stock_filter(market, now)

    Repo.checkout(fn -> in_stock_from_set_page(product, id, now, market, filter) end)
  end

  defp in_stock_from_set_page(product, id, now, market, filter) do
    products =
      [
        query: [
          filter:
            filter ++
              [
                cardmarket_expansion_id: id,
                edition: product.edition,
                id: [not_eq: product.id]
              ],
          select: Summary.fields()
        ],
        load: [:stored_photo_small_url, :stored_photo_card_url, :photo_placeholder]
      ]
      |> Sealed.list_products!()
      |> Summary.list(now, market)
      # `available` is as of the last refresh: keep the ones in stock now.
      |> Enum.filter(&(&1.verdict.cheapest && not &1.preorder?))
      |> Enum.sort_by(&best_offer_first/1)
      |> Enum.take(@in_stock_from_set)

    %{products: products, cards: singles_count(id, market)}
  end

  # The best offer first: by verdict, then by how far the cheapest price is
  # under its reference (`typical`). One too far under it is more often a
  # wrong match than a deal (see `PriceGuide.deal_min_ratio/0`), so it ranks
  # after the unrated ones. Without a reference the ratio is nil, which sorts
  # after any number.
  defp best_offer_first(%{verdict: %{status: status, cheapest: cheapest, typical: typical}}) do
    ratio = if typical && Decimal.positive?(typical), do: Decimal.div(cheapest.price, typical)
    suspect? = ratio != nil and Decimal.lt?(ratio, PriceGuide.deal_min_ratio())
    rank = if suspect?, do: @offer_ranks.cardmarket, else: Map.fetch!(@offer_ranks, status)

    {rank, suspect?, ratio && Decimal.to_float(ratio)}
  end

  @doc """
  The stored days of one product in one market since a date: Poland's
  `TcgCheap.Sealed.DailyPrice`, a day's Cardmarket trend only where it is a price
  (`TcgCheap.Sealed.Catalogue.priced_trend/1`), or the market's
  `TcgCheap.Sealed.MarketDailyPrice`.
  """
  @spec price_history(String.t(), Market.t(), Date.t()) :: [struct()]
  def price_history(product_id, market, since) do
    if market == Market.poland(),
      do: product_id |> Sealed.list_price_history!(since) |> Enum.map(&with_priced_trend/1),
      else: Sealed.list_market_price_history!(product_id, market.code, since)
  end

  defp with_priced_trend(day),
    do: %{day | cardmarket_trend: Catalogue.priced_trend(day.cardmarket_trend)}

  # The last known price shown when out of stock may predate the chart.
  defp with_last_stocked_day(history, product_id, since, market) do
    last_stocked =
      if market == Market.poland(),
        do: Sealed.get_last_stocked_day!(product_id),
        else: Sealed.get_market_last_stocked_day!(product_id, market.code)

    case last_stocked do
      %{date: date} = day -> if Date.before?(date, since), do: [day | history], else: history
      nil -> history
    end
  end

  # Cards in stock in the market's shops; none where no shop sells singles.
  defp singles_count(id, market) do
    if Shops.singles?(market), do: Cards.Guide.in_stock_count(id, market), else: 0
  end

  # REBEL's suggested prices and the retail chains' deals are Polish, in PLN.
  defp polish_only(market, none \\ nil, read),
    do: if(market == Market.poland(), do: read.(), else: none)

  defp boosters(%Product{contents: nil}), do: %{}

  defp boosters(%Product{contents: contents, edition: edition}) do
    case for(%{type: :booster, name: set} <- contents.items, set, do: set <> " Booster") do
      [] ->
        %{}

      names ->
        names
        |> Sealed.list_boosters_by_name!(edition,
          load: [:stored_photo_small_url, :stored_photo_card_url]
        )
        |> Map.new(&{String.replace_suffix(&1.name, " Booster", ""), &1})
    end
  end

  # Smaller English packs share the set's card pool, but not its standard-pack odds.
  defp booster_set(product, market, context) do
    if set_booster?(product) do
      set = Cards.SetCards.read(product.cardmarket_expansion_id, market, context)
      Map.put(set, :smaller_pack?, smaller_pack?(product, set.standard_pack_size))
    end
  end

  defp smaller_pack?(product, standard) do
    size = Product.pack_size(product)
    not is_nil(size) and (is_nil(standard) or size < standard)
  end

  # English odds fit English packs only.
  defp booster_odds_groups(%Product{edition: :en, contents: %{items: items}} = product, boosters) do
    # A booster's contents may name its own set's pack, whose cards the page
    # already lists (`booster_set/3`).
    own_set = if set_booster?(product), do: product.cardmarket_expansion_id

    items
    |> Enum.filter(fn item ->
      booster = item.type == :booster && boosters[item.name]

      booster && set_booster?(booster) &&
        (is_nil(own_set) or booster.cardmarket_expansion_id != own_set)
    end)
    |> Enum.group_by(& &1.name)
    |> Enum.sort_by(&elem(&1, 0))
  end

  defp booster_odds_groups(_product, _boosters), do: []

  # A single booster shows its own set's cards and odds, on its page and on
  # that of a box it comes in, unless its recorded contents name another draw,
  # as the 30th Celebration Classic Collection booster does ("3 losowe karty z
  # Classic Collection"). The set's pack is recorded as "losowa karta z dodatku
  # <set>" or as that set's booster. A pack filed under a promo set holds none of
  # that set's cards as such.
  defp set_booster?(%Product{kind: :booster, edition: :en, set_name: name, contents: contents}) do
    cond do
      Set.promo?(%{name: name}) ->
        false

      is_nil(contents) ->
        true

      true ->
        name != nil and
          Enum.any?(contents.items, fn item ->
            item.type == :booster or String.contains?(item.name || "", "z dodatku #{name}")
          end)
    end
  end

  defp set_booster?(_product), do: false

  # Each set's odds across its packs and its cards, so the box's page lists
  # them without a trip to the single booster's page.
  defp set_odds(groups, boosters, market, context) do
    Enum.map(groups, fn {name, items} ->
      booster = Map.fetch!(boosters, name)

      Map.merge(Cards.SetCards.odds(booster.cardmarket_expansion_id, market, context), %{
        name: name,
        slug: booster.slug,
        count: Enum.sum(Enum.map(items, & &1.quantity))
      })
    end)
  end
end
