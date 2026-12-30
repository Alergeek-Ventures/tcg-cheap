defmodule TcgCheap.Sealed.HomeBanner do
  @moduledoc """
  The home page's banner for a market: the most valuable cards the region's
  shops have in stock right now that can also be pulled — cards of sets
  stating their own odds (never borrowed ones) whose single booster a shop
  of the region sells, dearest Cardmarket trend first. The cards are the
  cards list's own read (`TcgCheap.Cards.Guide.browse/3`, in stock, trend
  descending) narrowed in the query to those sets, each with its cheapest
  shop offer of the ordinary print and what pulling it costs on average,
  computed as its set page's banner computes it
  (`TcgCheap.Cards.SetCards.packs/2` over the buyable booster's
  cheapest price). The trend beside the offer is the ordinary print's, so a
  card in stock only as a reverse or a special patterned print is left out.
  Shared like the home page's other reads, and reread when a fetch changes
  them; warmed up at start with the other home entries
  (`TcgCheap.Sealed.CacheWarmup`).
  """

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Guide
  alias TcgCheap.Sealed.{Cache, Expansions, Market, SetPage}

  # The banner rotates through the dearest ten such cards, each followed
  # by the next three.
  @shown 10

  @doc """
  The banner's cards for the market, in the shops-only list's order, read page
  by page until the banner is full or the list ends: `tops`
  holds the first `@shown` cards in stock in the ordinary print, dearest
  trend first, that belong
  to a set with its own pull rates and a buyable booster, whose own
  rarity has a rate and whose trend reaches `TcgCheap.Cards.SinglesBanner.price_floor/1`
  — each as the set banner reads a card (`card`, `image`,
  `path`, `price` its Cardmarket trend) plus its cheapest `offer` of that print, its
  `expansion_name`, that set's buyable `booster` and the card's `packs` and
  pull `cost`. `count` is how many cards the shops have in stock in all.
  `nil` when no such card is in stock.
  """
  @spec read(Market.t()) :: map() | nil
  def read(%Market{code: code} = market) do
    Cache.fetch({:home_banner, code}, fn -> read_banner(market) end)
  end

  defp read_banner(market) do
    boosters = qualifying_boosters(market)

    with %{} = boosters when map_size(boosters) > 0 <- boosters,
         %Decimal{} = floor <- Cards.SinglesBanner.price_floor(market),
         [_top | _] = tops <- banner_tops(boosters, floor, market) do
      %{count: Guide.count("", nil, market, true), tops: tops}
    else
      _none -> nil
    end
  end

  # In stock and dearest trend first, narrowed to the qualifying expansions:
  # the cards list's own scope (`/karty?dostepne=1`), from the trend a banner
  # names a card at, so a market short of valuable cards shows fewer of them.
  defp banner_filters(ids, floor),
    do: %{
      query: "",
      expansion: nil,
      expansions: ids,
      stock: :in,
      sort: :desc,
      band: {floor, nil}
    }

  # The expansions whose own observed rates price a pull and whose single
  # booster a shop of the market sells today, as its set page reads the
  # booster: the banner's sets, before any card is read. Borrowed odds are
  # another set's, so they never qualify a set.
  defp qualifying_boosters(market) do
    ids =
      Cards.list_sets!(query: [filter: [language: :en]])
      |> Enum.filter(&(&1.pull_rates && is_nil(&1.pull_rates.borrowed_from)))
      |> Enum.map(& &1.cardmarket_expansion_id)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    names = Expansions.names(ids)
    now = DateTime.utc_now()

    for id <- ids,
        booster = SetPage.booster(id, names[id], now, market),
        match?(%{preorder?: false, verdict: %{cheapest: %{price: %Decimal{}}}}, booster),
        into: %{} do
      {id, booster}
    end
  end

  # The first `@shown` rows whose own rarity has a rate, each with its pull
  # cost from its set's buyable booster (the set page's arithmetic,
  # `SetCards.packs/2` times the booster's cheapest price) and its image.
  # Rows arrive dearest first, already narrowed to qualifying sets; the
  # per-set read is memoized across the rows walked to find them.
  defp banner_tops(boosters, floor, market) do
    filters = banner_filters(Map.keys(boosters), floor)

    0
    |> walk(filters, {[], %{}}, boosters, market)
    |> with_images()
  end

  # Rows without an ordinary print's offer or a rate are only known once a
  # page is read, so a short banner reads the next page.
  defp walk(offset, filters, acc, boosters, market) do
    {rows, more?, _count} = Guide.browse(filters, offset, market)
    {picked, _sets} = acc = Enum.reduce_while(rows, acc, &step(&1, &2, boosters, market))

    if more? and length(picked) < @shown,
      do: walk(offset + length(rows), filters, acc, boosters, market),
      else: picked
  end

  # One row of the walk: a top when its rarity has a rate, halting once the
  # banner is full; the set reads threaded through stay memoized.
  defp step(
         %{offer: %{variant: :normal}, cardmarket_trend: %Decimal{}} = row,
         {picked, sets},
         boosters,
         market
       ) do
    case pull_of(row, sets, market) do
      {{_set, packs}, sets} when is_integer(packs) ->
        top = top_of(row, Map.fetch!(boosters, row.set.cardmarket_expansion_id), packs)
        picked = picked ++ [top]

        if length(picked) == @shown,
          do: {:halt, {picked, sets}},
          else: {:cont, {picked, sets}}

      {nil, sets} ->
        {:cont, {picked, sets}}
    end
  end

  defp step(_row, acc, _boosters, _market), do: {:cont, acc}

  # A row's packs from its set's rates and rarities, with the set read
  # memoized in the collection threaded through the walk; a card no rate
  # names has no packs. `SetCards.packs/2` is the set page's own count.
  defp pull_of(row, sets, market) do
    {set, sets} = set_of(row, sets, market)
    packs = Cards.SetCards.packs(row.card, set)
    {packs && {set, packs}, sets}
  end

  defp set_of(row, sets, market) do
    id = row.set.cardmarket_expansion_id

    case sets do
      %{^id => set} ->
        {set, sets}

      _sets ->
        set = Cards.SetCards.read(id, market)
        {set, Map.put(sets, id, set)}
    end
  end

  defp top_of(row, booster, packs) do
    %{
      card: row.card,
      image: nil,
      image_sources: Cards.Image.single_sources(row.set, row.card.number),
      path: row.path,
      price: row.cardmarket_trend,
      offer: row.offer,
      expansion_name: row.expansion_name,
      packs: packs,
      cost: Decimal.mult(booster.verdict.cheapest.item_price, packs),
      booster: booster
    }
  end

  defp with_images(picked) do
    images =
      picked
      |> Enum.map(&Map.put(&1.card, :image_sources, &1.image_sources))
      |> Guide.images()

    Enum.map(picked, fn top ->
      top |> Map.delete(:image_sources) |> Map.put(:image, images[top.card.id])
    end)
  end
end
