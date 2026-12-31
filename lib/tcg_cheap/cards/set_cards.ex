defmodule TcgCheap.Cards.SetCards do
  @moduledoc """
  An expansion's English cards by rarity with its set's pull rates and their
  prices in a market, as the product page of a single booster, the odds of a
  box and the expansion's page show them. They are the cards its boosters hold:
  an alternate print sold in another product only has its own page and its place in
  the card list.
  """

  alias TcgCheap.Cards
  alias TcgCheap.Cards.{Guide, Rarities, Set, SinglesBanner}
  alias TcgCheap.Cards.PullRates.Rate
  alias TcgCheap.Sealed.{ExpansionLogo, Market}

  @card_number ~r/\A(\D*)(\d+)(.*)\z/

  @doc """
  The expansion's pull rates and cards by rarity (`pull_rates` and `rarities`,
  see `odds/2`), with the cards per standard pack, its logo, the day the
  newest card price is from and whether it is a promo set (`promo?`), whose
  cards no booster holds.
  """
  @spec read(integer() | nil, Market.t(), map()) :: map()
  def read(id, %Market{} = market), do: read(id, market, Guide.context(market))

  def read(id, %Market{} = market, context) do
    {pull_rates, set} = id |> sets_with_cards() |> read_sets(market, context)

    Map.merge(set, %{
      standard_pack_size: pull_rates && pull_rates.cards_per_pack,
      logo_url: id && Map.get(ExpansionLogo.mirrored_urls(context[:expansion_logo_sources]), id)
    })
  end

  @doc """
  The expansion's pull rates (nil when none are known), its cards by rarity
  with their prices, the page the cards were listed on and the day the
  newest price is from.
  """
  @spec odds(integer() | nil, Market.t(), map()) :: map()
  def odds(id, %Market{} = market), do: odds(id, market, Guide.context(market))

  def odds(id, %Market{} = market, context) do
    {_pull_rates, set} = id |> sets_with_cards() |> read_sets(market, context)
    set
  end

  @doc "How many cards the cards by rarity hold."
  @spec card_count([%{cards: list()}]) :: non_neg_integer()
  def card_count(rarities), do: rarities |> Enum.map(&length(&1.cards)) |> Enum.sum()

  @doc """
  The cards by rarity narrowed to those whose id is in `ids`, for a search:
  a rarity left without cards disappears from the list.
  """
  @spec only_ids([%{cards: list()}], MapSet.t()) :: [%{cards: list()}]
  def only_ids(rarities, ids) do
    rarities
    |> Enum.map(
      &%{&1 | cards: Enum.filter(&1.cards, fn card -> MapSet.member?(ids, card.id) end)}
    )
    |> Enum.reject(&(&1.cards == []))
  end

  @doc """
  The pull rates with every rate pointing at its rarity's group in `rarities`
  (nil when the rarity has no group there), so its link stays on the list.
  """
  @spec retarget_rates(map(), [%{rarity: String.t() | nil}]) :: map()
  def retarget_rates(%{rates: rates} = pull_rates, rarities) do
    groups =
      rarities
      |> Enum.with_index()
      |> Map.new(fn {group, index} -> {group.rarity && String.downcase(group.rarity), index} end)

    rates =
      Enum.map(rates, fn rate ->
        rarity = rate.rarity && String.downcase(rate.rarity)
        %{rate | group: groups[rarity]}
      end)

    %{pull_rates | rates: rates}
  end

  @doc """
  The expansion's set as the expansion page shows it, with the card count,
  the most valuable cards (`top_cards`, with the packs and the booster's
  price to pull one; empty when a card in stock has no Cardmarket trend to
  rank by and could cost as much as the dearest trend, see `most_valuable/1`)
  and the singles banner, `nil` when we have neither pull rates nor cards.
  `booster` is the expansion's single booster summary or nil.
  """
  @spec with_singles(map(), map() | nil, Market.t()) :: map() | nil
  def with_singles(set, booster, %Market{} = market) do
    cards = Enum.flat_map(set.rarities, & &1.cards)

    top_cards = most_valuable(cards)

    deal = SinglesBanner.best_deal(cards, market)
    images = Guide.images(Enum.uniq_by(List.wrap(deal) ++ top_cards, & &1.id))

    top_cards =
      Enum.map(top_cards, fn card ->
        packs = packs(card, set)
        cheapest = booster && !booster.preorder? && booster.verdict.cheapest

        %{
          card: card,
          price: Guide.price(card),
          image: Map.fetch!(images, card.id),
          path: card.public_path,
          packs: packs,
          # Without delivery, as the card's own price: packs share a parcel.
          cost: if(packs && cheapest, do: Decimal.mult(cheapest.item_price, packs))
        }
      end)

    set =
      Map.merge(set, %{
        card_count: length(cards),
        top_cards: top_cards,
        singles: SinglesBanner.of_set(cards, deal, images)
      })

    if set.pull_rates || cards != [], do: set
  end

  # The set's cards ranked by their Cardmarket trend, or none where the
  # ranking would be incomplete: a card shops stock without a trend has no
  # trend to rank by, and when it could cost as much as the leader the banner,
  # the SEO description and the markdown name no card the most valuable.
  defp most_valuable(cards) do
    priced =
      cards
      |> Enum.filter(&Guide.price/1)
      |> Enum.sort_by(&Guide.price/1, {:desc, Decimal})

    unpriced = for card <- cards, is_nil(Guide.price(card)), card.offer_price, do: card

    case priced do
      [top | _] ->
        if Enum.any?(unpriced, &(Decimal.compare(&1.offer_price, Guide.price(top)) != :lt)),
          do: [],
          else: Enum.take(priced, 4)

      [] ->
        []
    end
  end

  @doc "Average packs for this printing, using only the set's own observed rates."
  @spec packs(map(), map()) :: pos_integer() | nil
  def packs(%{rarity: nil}, _set), do: nil
  def packs(_card, %{pull_rates: nil}), do: nil

  def packs(_card, %{pull_rates: %{borrowed_from: borrowed}}) when not is_nil(borrowed),
    do: nil

  def packs(card, set) do
    # Rates name rarities and cards ignoring case, as `set_pull_rates` checks
    # them; each rate already points at its rarity's group in the card list.
    rarity = card.rarity |> Rarities.label() |> String.downcase()
    group = Enum.find_index(set.rarities, &(&1.rarity && String.downcase(&1.rarity) == rarity))
    name = String.downcase(card.name)
    cards = if group, do: Enum.at(set.rarities, group).cards, else: []

    # A card the boosters do not hold is not in the list.
    rows =
      if Enum.any?(cards, &(&1.id == card.id)),
        do: Enum.filter(set.pull_rates.rates, &(&1.group == group)),
        else: []

    row =
      Enum.find(rows, &(&1.rate.card && String.downcase(&1.rate.card) == name)) ||
        Enum.find(rows, &is_nil(&1.rate.card))

    if row do
      count = if row.rate.card, do: 1, else: length(cards)

      row.rate
      |> Rate.packs()
      |> Decimal.mult(count)
      |> Decimal.round(0)
      |> Decimal.to_integer()
      |> max(1)
    end
  end

  defp read_sets(sets, market, context) do
    pull_rates = set_pull_rates(sets)

    cards =
      sets
      |> Enum.flat_map(&dated_cards/1)
      |> Guide.enrich(sets, market, context)

    rarities = by_rarity(cards)

    {pull_rates,
     %{
       pull_rates: pull_rates(pull_rates, rarities),
       rarities: rarities,
       promo?: sets != [] and Enum.all?(sets, &Set.promo?/1),
       cards_source_url: Enum.find_value(sets, & &1.cards_source_url),
       priced_on: priced_on(cards)
     }}
  end

  # A set's cards with its release day, which says whether a card is an old one
  # (`Expensive.old_card?/1`); the whole set on every card would fill the cache.
  defp dated_cards(set),
    do: Enum.map(booster_cards(set), &%{&1 | tcgdex_set: %{released_on: set.released_on}})

  # The set's cards without the alternate prints of its cards that were sold in
  # boxes and decks only (the "Yellow A Alternate" cards: Fates Collide's N 105a
  # beside its N 105). Such a card is numbered as the set's own card with a letter
  # behind; Aquapolis' 50a and 50b, of which there is no 50, are both in its boosters.
  # A promo set's cards are in none, so it keeps them all.
  defp booster_cards(set) do
    numbers = MapSet.new(set.cards, & &1.number)

    if Set.promo?(set),
      do: set.cards,
      else: Enum.reject(set.cards, &alternate_print?(&1.number, numbers))
  end

  defp alternate_print?(number, numbers) do
    case Regex.run(~r/\A(.*\d)[a-z]\z/, number) do
      [_, plain] -> MapSet.member?(numbers, plain)
      nil -> false
    end
  end

  # An expansion's English sets, a set and its gallery subsets, with their cards.
  defp sets_with_cards(nil), do: []

  defp sets_with_cards(expansion_id),
    do: Cards.list_english_sets_of_expansion!(expansion_id, load: [cards: :cardmarket_price])

  # The main set's pull rates, else a subset's.
  defp set_pull_rates(sets) do
    main = Set.by_expansion(sets) |> Map.values() |> List.first()
    Enum.find_value([main | sets], &(&1 && &1.pull_rates))
  end

  defp priced_on(cards) do
    cards
    |> Enum.map(&(&1.cardmarket_price && &1.cardmarket_price.priced_on))
    |> Enum.reject(&is_nil/1)
    |> Enum.max(Date, fn -> nil end)
  end

  defp pull_rates(nil, _rarities), do: nil

  # Each rate with its rarity as the card list spells it and the index of
  # that list's group, if any (`set_pull_rates` checks the two agree).
  defp pull_rates(pull_rates, rarities) do
    groups =
      rarities
      |> Enum.with_index()
      |> Map.new(fn {group, index} -> {group.rarity && String.downcase(group.rarity), index} end)

    rates =
      pull_rates.rates
      |> Enum.sort_by(&Rate.percent/1, Decimal)
      |> Enum.map(fn rate ->
        rarity = Rarities.label(rate.rarity)
        %{rate: rate, rarity: rarity, group: groups[String.downcase(rarity)]}
      end)

    %{
      rates: rates,
      sources: pull_rates.sources,
      borrowed_from: pull_rates.borrowed_from,
      checked_on: pull_rates.checked_on
    }
  end

  defp by_rarity(cards) do
    cards
    |> Enum.group_by(&(&1.rarity && Rarities.label(&1.rarity)))
    |> Enum.sort_by(fn {rarity, _cards} -> {Rarities.rank(rarity), rarity || ""} end)
    |> Enum.map(fn {rarity, cards} ->
      %{rarity: rarity, cards: Enum.sort_by(cards, &number_order(&1.number))}
    end)
  end

  # "TG05" after "TG04", "010" after "9": a letter prefix, then the number.
  defp number_order(number) do
    case Regex.run(@card_number, number) do
      [_, prefix, digits, rest] -> {prefix, String.to_integer(digits), rest}
      nil -> {number, 0, ""}
    end
  end
end
