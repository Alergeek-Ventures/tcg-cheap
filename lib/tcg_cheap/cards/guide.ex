defmodule TcgCheap.Cards.Guide do
  @moduledoc "Bounded, local read models for public English single-card pages."
  import Ecto.Query
  alias TcgCheap.Cards

  alias TcgCheap.Cards.{
    Bands,
    Card,
    Expensive,
    Image,
    Matcher,
    Offer,
    Price,
    Reference,
    Set,
    StampedVersions
  }

  alias TcgCheap.{Repo, Storage}

  alias TcgCheap.Sealed.{Cache, Catalogue, ExpansionLogo, Expansions, Market, PriceGuide, Shops}

  # A card's printings, in the order its page answers with them: normal, then
  # reverse, then special. The one statement of the rule, read by `printing/3`
  # for the card readers and by `primary_offers/1` for the page's own rows.
  @printings [:normal, :reverse, :special]

  def slug(card, collisions \\ MapSet.new()) do
    name = Catalogue.slug(card.name, 0) |> String.replace_suffix("-0", "")
    base = "#{card.number}-#{name}"
    if MapSet.member?(collisions, card.id), do: base <> "-" <> card.tcgdex_id, else: base
  end

  @doc """
  The number as printed at the bottom of the card, "014/159": what people read
  off the card and type into a search. Needs the card's `tcgdex_set`. Black
  Star promos and the basic energy sets print no set total, subset cards
  ("GG43", "TG05") count against their subset, not the set, and Classic
  Collection reprints may carry their original set's number, so those keep the
  bare number rather than show a total the card may not carry.
  """
  def printed_number(%{number: number, tcgdex_set: %{official_card_count: count, name: set_name}})
      when is_integer(count) and count > 0 do
    if number =~ ~r/\A\d+\z/ and not ((set_name || "") =~ ~r/Promo|Energy|Classic Collection/),
      do: "#{number}/#{count}",
      else: number
  end

  def printed_number(card), do: card.number

  def path(card, expansion_name, expansion_id, collisions \\ nil),
    do:
      "/rozszerzenia/#{Catalogue.slug(expansion_name, expansion_id)}/karty/#{slug(card, collisions || collision_ids())}"

  def find(expansion_slug, card_slug) do
    with [_, id] <- Regex.run(~r/-(\d+)\z/, expansion_slug),
         id = String.to_integer(id),
         name when is_binary(name) <- Map.get(Expansions.names([id]), id) do
      # Every slug form starts with "<number>-", so only cards whose number
      # prefixes the slug can match, and only they can collide with it. The
      # slug is the prefix-tested argument, so the number needs no escaping.
      cards =
        from(c in Card,
          join: s in Set,
          on: c.tcgdex_set_id == s.id,
          where: s.language == "en" and s.cardmarket_expansion_id == ^id,
          where: fragment("starts_with(?, ? || '-')", ^card_slug, c.number)
        )
        |> Repo.all()
        |> Ash.load!([:tcgdex_set, :cardmarket_price])

      collisions = collision_ids([id], Enum.map(cards, & &1.number))
      exact = Enum.find(cards, &(slug(&1, collisions) == card_slug))

      identified =
        Enum.find(cards, fn card ->
          String.starts_with?(card_slug, card.number <> "-") and
            String.ends_with?(card_slug, "-" <> card.tcgdex_id)
        end)

      legacy = Enum.filter(cards, &String.starts_with?(card_slug, &1.number <> "-"))

      card =
        exact || identified ||
          case legacy do
            [only] -> only
            _ -> nil
          end

      if card, do: {:ok, card, name, path(card, name, id, collisions)}, else: :error
    else
      _ -> :error
    end
  end

  @doc false
  # The cards whose slug within their set needs the printed TCGdex id
  # (`path/4`), for a read model that links its own rows.
  @spec collisions([integer()] | nil, [String.t()] | nil) :: MapSet.t()
  def collisions(ids \\ nil, numbers \\ nil), do: collision_ids(ids, numbers)

  # Collisions use the stable TCGdex id, including subset, only where necessary.
  # One bounded catalogue query per read model, never one query per link.
  defp collision_ids(ids \\ nil, numbers \\ nil) do
    query =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        where: s.language == "en",
        select: {s.cardmarket_expansion_id, c}
      )

    query = if ids, do: where(query, [_, s], s.cardmarket_expansion_id in ^ids), else: query

    query = if numbers, do: where(query, [c], c.number in ^numbers), else: query

    query
    |> Repo.all()
    |> Enum.group_by(fn {id, c} -> {id, slug(c)} end)
    |> Enum.flat_map(fn {_key, rows} ->
      if length(rows) > 1, do: Enum.map(rows, fn {_, c} -> c.id end), else: []
    end)
    |> MapSet.new()
  end

  @page_size 30

  @doc """
  The cards the market's shops sell (`compared_query/1`), searched, counted
  and paged in SQL, each with its cheapest offer and verdict in the market's
  currency. A market where no shop sells singles (`Shops.singles?/1`) lists
  every card of the catalogue instead, with its Cardmarket trend alone.

  Scope: `stock: :in` (or `shops_only: true`) lists only cards a shop of the
  market has in stock; `shops_only: false` lists every matching card of the
  catalogue (with its Cardmarket trend where it has one), in stock or not;
  with neither key the text search's two groups (`:in` then `:out`) remain.
  """
  # Empty discovery only includes in-stock cards, so its other section is
  # necessarily empty. Do not run the catalogue query again to prove that.
  def browse(%{query: "", stock: :out}, _offset, _market), do: {[], false, 0}

  def browse(filters, offset, %Market{} = market) do
    query = browse_query(filters, market)
    search = String.downcase(filters.query)
    names = apostrophe_spellings(search)
    relevance = relevance(filters.query)

    order = [
      desc: dynamic([_, s], fragment("lower(?) = ANY(?)", s.name, ^names)),
      desc: dynamic([_, _, o], not is_nil(o.card_id)),
      desc: dynamic([c], fragment("lower(?) = ANY(?)", c.name, ^names)),
      desc: dynamic([c], fragment("ltrim(?, '0') = ltrim(?, '0')", c.number, ^search)),
      desc: relevance,
      # Equal matches, such as a Pokémon's many printings, dearest first, as
      # the list without a search opens.
      desc_nulls_last: dynamic([_, _, _, p], p.trend),
      desc_nulls_last: dynamic([_, s], s.released_on),
      asc: dynamic([c], c.number),
      asc: dynamic([c], c.id)
    ]

    order =
      case Map.get(filters, :sort) do
        :asc ->
          [{:asc_nulls_last, dynamic([_, _, _, p], p.trend)} | order]

        :desc ->
          [{:desc_nulls_last, dynamic([_, _, _, p], p.trend)} | order]

        nil ->
          if filters.query == "",
            do: [desc_nulls_last: dynamic([_, _, _, p], p.trend)] ++ order,
            else: order
      end

    # The sort already reads every matching card, so the window counts them
    # in the same pass.
    rows =
      from([c, s, o, p] in query,
        order_by: ^order,
        offset: ^offset,
        limit: ^(@page_size + 1),
        select: %{card: c, set: s, cardmarket: p, count: over(count())}
      )
      |> Repo.all()

    count =
      case rows do
        [%{count: count} | _] -> count
        [] -> 0
      end

    page = rows |> Enum.take(@page_size) |> Enum.map(&Map.delete(&1, :count))

    {card_rows(page, market), length(rows) > @page_size, count}
  end

  # The rows the card list shows and the card scanner reuses: a card, its set
  # and its Cardmarket price in, its cheapest shop, verdict, price, link and
  # image out, in the order given. One query for the images and one for the
  # offers, never one per row.
  defp card_rows(page, %Market{} = market) do
    ids = Enum.map(page, & &1.set.cardmarket_expansion_id)
    numbers = Enum.map(page, & &1.card.number)
    collisions = collision_ids(ids, numbers)
    names = Expansions.names(ids)

    mirrored =
      page
      |> Enum.flat_map(&Image.single_sources(&1.set, &1.card.number))
      |> Enum.map(&Image.source_hash/1)
      |> Storage.mirrored_image_urls(:thumbnail)

    context = context(market)
    offers = in_stock_prices(Enum.map(page, & &1.card.id), market)

    Enum.map(page, fn %{cardmarket: cardmarket} = row ->
      name = Map.fetch!(names, row.set.cardmarket_expansion_id)
      card = %{row.card | cardmarket_price: cardmarket, tcgdex_set: row.set}
      card_offers = Map.get(offers, card.id, [])
      card_context = for_card(context, card_offers)
      {variant, variant_offers} = primary_offers(card_offers)
      offer = List.first(variant_offers)

      image =
        row.set
        |> Image.single_sources(card.number)
        |> Enum.find_value(&Map.get(mirrored, Image.source_hash(&1)))

      row
      |> Map.delete(:cardmarket)
      |> Map.merge(%{
        card: card,
        offer: offer,
        price: cheapest_price(card_offers),
        abroad_only?: card_context.abroad_only?,
        verdict: card_verdict(variant_offers, card, variant, card_context),
        cardmarket_trend: Market.in_market(cardmarket && cardmarket.trend, context.rate, market),
        expansion_name: name,
        path: path(card, name, row.set.cardmarket_expansion_id, collisions),
        image: image
      })
    end)
  end

  # How many ids one scanner frame may name: the best match and its reprints.
  @scanner_ids 20

  @doc """
  The cards of these TCGdex ids as `browse/3` rows, in the order asked: the
  card scanner's results. An id the catalogue does not know is left out.
  """
  @spec scanner_rows([String.t()], Market.t()) :: [map()]
  def scanner_rows(tcgdex_ids, %Market{} = market) when is_list(tcgdex_ids) do
    ids = tcgdex_ids |> Enum.take(@scanner_ids) |> Enum.uniq()

    found =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        left_join: p in Price,
        on: p.cardmarket_id == c.cardmarket_id,
        where: c.tcgdex_id in ^ids and s.language == "en",
        where: not is_nil(s.cardmarket_expansion_id),
        select: %{card: c, set: s, cardmarket: p}
      )
      |> Repo.all()
      |> Map.new(&{&1.card.tcgdex_id, &1})

    card_rows(for(id <- ids, row = found[id], do: row), market)
  end

  # The list's price is the cheapest compared offer, as the page query used to
  # take it in SQL; `in_stock_prices/2` already sorts the card's offers by it.
  defp cheapest_price([cheapest | _]), do: cheapest.price
  defp cheapest_price([]), do: nil

  # The offers the card's page answers with (`page/3`): those of its first
  # variant in stock, as `printing/3` chooses it, cheapest first.
  defp primary_offers(offers) do
    by_variant = Enum.group_by(offers, & &1.variant)

    case printing(
           first_price(by_variant[:normal]),
           first_price(by_variant[:reverse]),
           first_price(by_variant[:special])
         ) do
      {variant, _price} -> {variant, Map.fetch!(by_variant, variant)}
      nil -> {nil, []}
    end
  end

  # The first offer's price of a printing; `in_stock_prices/2` sorts them
  # cheapest first.
  defp first_price([%{price: %Decimal{} = price} | _offers]), do: price
  defp first_price(_none), do: nil

  # Other printings a card's page offers when nobody stocks it.
  @versions 4
  # The best offer first, as the card list judges it.
  @verdict_ranks %{cheaper: 0, similar: 1, pennies: 1, unknown: 2, expensive: 3}
  # As for sealed deals: this far under its reference, an offer is more often
  # matched to the wrong card than a real bargain.
  @suspect_ratio Decimal.new("0.6")

  @doc """
  Other cards of a card's name in stock now (its other printings: Illustration
  Rare, Special Illustration Rare, reprints in other sets), as `browse/2` rows,
  at most #{@versions}: its own set's first, then the best offers, by verdict
  and by how far the price is under the delivered Cardmarket reference the
  verdict uses.
  """
  def in_stock_versions(card, %Market{} = market) do
    name = String.downcase(card.name)
    context = context(market)

    # Exact names come first in a search, so the first page holds them; the
    # card itself is out of stock, so `stock: :in` leaves it out.
    {rows, _more?, _count} = browse(%{query: card.name, stock: :in}, 0, market)

    rows
    |> Enum.filter(&(&1.offer != nil and String.downcase(&1.card.name) == name))
    |> Enum.sort_by(&version_rank(&1, card.tcgdex_set_id, context))
    |> Enum.take(@versions)
  end

  # A ratio under `@suspect_ratio` ranks as unjudged, after the unjudged
  # honest ones, as a suspect sealed offer does; a missing ratio (nil) sorts
  # after any number.
  defp version_rank(
         %{card: printing, set: set, offer: offer, verdict: verdict, abroad_only?: abroad_only?},
         set_id,
         context
       ) do
    reference =
      reference(printing.cardmarket_price, offer.variant, %{context | abroad_only?: abroad_only?})

    ratio =
      if reference && Decimal.positive?(reference), do: Decimal.div(offer.price, reference)

    suspect? = ratio != nil and Decimal.lt?(ratio, @suspect_ratio)
    rank = if suspect?, do: @verdict_ranks.unknown, else: Map.fetch!(@verdict_ranks, verdict)

    {set.id != set_id, rank, suspect?, ratio && Decimal.to_float(ratio)}
  end

  @doc """
  How many cards of the market's shops a search finds, in stock or not, in an
  optional expansion. With `shops_only` set, only that scope is counted:
  the cards in stock when true, every matching card when false.
  """
  def count(query, expansion, %Market{} = market, shops_only \\ nil) do
    filters = %{query: query, expansion: expansion}
    filters = if is_nil(shops_only), do: filters, else: Map.put(filters, :shops_only, shops_only)
    Repo.aggregate(browse_query(filters, market), :count)
  end

  @doc """
  The ids of the cards a search finds in an expansion, in stock or not, by
  the same words and typos as the card list ("matching_cards").
  """
  @spec matching_ids(String.t(), integer()) :: [String.t()]
  def matching_ids(query, expansion) do
    words = String.split(query, ~r/\s+/, trim: true)
    Repo.all(matching_cards(words, expansion))
  end

  # Exact collector numbers and name/set words outrank incidental substrings,
  # including when the query combines several identity fields.
  defp relevance(query) do
    query
    |> String.downcase()
    |> String.split(~r/\s+/, trim: true)
    |> Enum.reduce(dynamic(fragment("0 + 0")), fn word, score ->
      number = String.trim_leading(word, "0")

      dynamic(
        [c, s],
        ^score +
          fragment(
            "CASE WHEN lower(?) = ANY(?) OR ltrim(?, '0') = ? OR lower(?) = ? OR ? = ANY(regexp_split_to_array(lower(?), '[^[:alnum:]]+')) THEN 1 ELSE 0 END",
            c.name,
            ^apostrophe_spellings(word),
            c.number,
            ^number,
            s.abbreviation,
            ^word,
            ^word,
            c.name
          )
      )
    end)
  end

  # A search or an expansion picks its cards first, through the cards'
  # indexes, and only their current offers are grouped; a search of a few
  # hundred cards never groups the offers of all of them.
  defp browse_query(filters, market) do
    words = String.split(filters.query, ~r/\s+/, trim: true)
    expansion = Map.get(filters, :expansion)

    query =
      if Shops.singles?(market),
        do: offered_cards(filters, words, expansion, market),
        else: catalogue_cards(filters, words, expansion, market)

    query
    |> expansions_filter(Map.get(filters, :expansions))
    |> rarity_filter(Map.get(filters, :rarity))
    |> rated_filter(Map.get(filters, :rated?, false))
    |> band_filter(Map.get(filters, :band), market)
  end

  # A caller narrowing to sets it picked itself (the home page's banner):
  # the same query and order, with the set list as one more narrowing.
  defp expansions_filter(query, nil), do: query
  defp expansions_filter(query, []), do: where(query, false)

  defp expansions_filter(query, ids) do
    where(query, [_, s, _, _], s.cardmarket_expansion_id in ^ids)
  end

  # One rarity, for a list that contrasts cards of the same class.
  defp rarity_filter(query, nil), do: query
  defp rarity_filter(query, rarity), do: where(query, [c], c.rarity == ^rarity)

  # Only cards whose trend says what they cost (`Expensive.old_card?/1`), for a
  # list that values cards by it.
  defp rated_filter(query, false), do: query

  defp rated_filter(query, true),
    do: where(query, [_, s], is_nil(s.released_on) or s.released_on >= ^Expensive.since())

  # The amount a row shows, in SQL: the trend converted at the market's rate
  # and rounded as the row's price is – to the market's decimals and, from the
  # amount it writes whole prices from (Sweden's kronor from 10 kr), to whole
  # units of that amount, not of the raw product: 12,495 kr reads "13 kr",
  # because the hundredths round up first as `TcgCheapWeb.Format.price/1` does.
  # Filtering and bucketing read the same expression, so a card sits in the
  # band of the price its row shows. A market without such a threshold rounds
  # to its decimals, as it always has.
  @shown_amount "CASE WHEN round(? * ?, ?) >= ? THEN " <>
                  "round(round(? * ?, 2)) ELSE round(? * ?, ?) END"
  @shown_at_least @shown_amount <> " >= ?"
  @shown_below @shown_amount <> " < ?"
  @shown_bucket "width_bucket(" <> @shown_amount <> ", ?::numeric[])"

  # The list's scope as a boolean: only a `shops_only` the caller set, else
  # the legacy `stock` group, in stock unless it says otherwise.
  defp shops_scope?(filters),
    do: Map.get(filters, :shops_only, Map.get(filters, :stock, :in) == :in)

  # A price band is in the market's currency while the trend is in euro, so
  # the band compares that shown amount. A card Cardmarket has no price for
  # (or no rate converts today) shows in no band: that is the remainder beside
  # them.
  defp band_filter(query, nil, _market), do: query

  defp band_filter(query, :missing, market) do
    case Market.cardmarket_rate(market, Date.utc_today()) do
      %{rate: _rate} -> where(query, [_, _, _, p], is_nil(p.trend))
      # Without a rate a card's price is unknown, not missing: listing every
      # card as unpriced would be false.
      nil -> where(query, false)
    end
  end

  defp band_filter(query, {from, to}, market) do
    case Market.cardmarket_rate(market, Date.utc_today()) do
      %{rate: rate} ->
        query
        |> at_least(rate, market, from)
        |> below(to, rate, market)

      nil ->
        where(query, false)
    end
  end

  defp at_least(query, rate, market, from) do
    where(
      query,
      [_, _, _, p],
      fragment(
        @shown_at_least,
        p.trend,
        ^rate,
        ^market.decimals,
        ^market.whole_prices_from,
        p.trend,
        ^rate,
        p.trend,
        ^rate,
        ^market.decimals,
        ^from
      )
    )
  end

  defp below(query, nil, _rate, _market), do: query

  defp below(query, to, rate, market) do
    where(
      query,
      [_, _, _, p],
      fragment(
        @shown_below,
        p.trend,
        ^rate,
        ^market.decimals,
        ^market.whole_prices_from,
        p.trend,
        ^rate,
        p.trend,
        ^rate,
        ^market.decimals,
        ^to
      )
    )
  end

  @doc """
  How many cards of the list (`browse/3`'s filters) each of the market's price
  bands holds, and how many no band holds: the cards without a Cardmarket
  price. The bands and that remainder add up to the list's counter, counted
  in the list's scope (`shops_only`, else the cards in stock), which the
  counter states whatever the list leads with. Without an exchange rate no
  amount is known, so no band states a count.
  """
  @spec band_counts(map(), Market.t()) :: %{
          bands: [{Bands.band(), non_neg_integer() | nil}],
          missing: non_neg_integer() | nil,
          total: non_neg_integer() | nil
        }
  def band_counts(filters, %Market{} = market) do
    bands = Bands.all(market)

    case Market.cardmarket_rate(market, Date.utc_today()) do
      %{rate: rate} ->
        query =
          filters
          |> Map.put(:band, nil)
          |> Map.put(:shops_only, shops_scope?(filters))
          |> Map.delete(:stock)
          |> browse_query(market)

        # Each card's band as a column of its own first: a band expression in
        # the GROUP BY would carry a second copy of its parameters, which
        # PostgreSQL would not read as the selected one.
        buckets =
          select(
            query,
            [_, _, _, _],
            ^%{bucket: band_bucket(rate, market, Bands.edges(market))}
          )

        found =
          from(b in subquery(buckets),
            group_by: b.bucket,
            select: {b.bucket, count()}
          )
          |> Repo.all()
          |> Map.new()

        # A bucket is the position of the edge its band starts at; bucket 0
        # lies below zero, where no card's price is.
        counts =
          bands
          |> Enum.with_index(1)
          |> Enum.map(fn {band, index} -> {band, Map.get(found, index, 0)} end)

        missing = Map.get(found, nil, 0)

        %{
          bands: counts,
          missing: missing,
          total: missing + Enum.sum(Enum.map(counts, &elem(&1, 1)))
        }

      # No rate converts no trend, so the menu states no counts at all rather
      # than calling every card one Cardmarket has not priced.
      nil ->
        %{bands: Enum.map(bands, &{&1, nil}), missing: nil, total: nil}
    end
  end

  defp band_bucket(rate, market, edges) do
    dynamic(
      [_, _, _, p],
      fragment(
        @shown_bucket,
        p.trend,
        ^rate,
        ^market.decimals,
        ^market.whole_prices_from,
        p.trend,
        ^rate,
        p.trend,
        ^rate,
        ^market.decimals,
        type(^edges, {:array, :decimal})
      )
    )
  end

  # A search also finds the cards no shop stocks (they have pages with the
  # Cardmarket price), after those in stock. Without a search, `shops_only`
  # holds only the cards that can be bought now, while the card list's
  # default scope (`shops_only: false`) holds every card of the catalogue,
  # in stock or not; the legacy `stock` groups keep their meaning when no
  # `shops_only` is set.
  defp offered_cards(filters, words, expansion, market) do
    query =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        left_join: o in subquery(stocked_cards(words, expansion, market)),
        on: o.card_id == c.id,
        left_join: p in Price,
        on: p.cardmarket_id == c.cardmarket_id,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id)
      )

    cond do
      Map.get(filters, :shops_only) == true ->
        query = stock_filter(query, :in)

        if filters.query == "",
          do: query,
          else: where(query, [c], c.id in subquery(matching_cards(words, expansion)))

      Map.get(filters, :shops_only) == false ->
        if filters.query == "" and is_nil(expansion),
          do: query,
          else: where(query, [c], c.id in subquery(matching_cards(words, expansion)))

      true ->
        query = stock_filter(query, Map.get(filters, :stock))

        if filters.query == "" do
          where(query, [_, _, o], not is_nil(o.card_id))
        else
          where(query, [c], c.id in subquery(matching_cards(words, expansion)))
        end
    end
  end

  # Without singles shops every card is listed as the list's first part (its
  # "in stock" one) and none as out of stock, so the list and its expansions'
  # counts hold every card of a set. The offers' join stays for the list's
  # shape; it finds none.
  defp catalogue_cards(filters, words, expansion, market) do
    query =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        left_join: o in subquery(stocked_cards([], nil, market)),
        on: o.card_id == c.id,
        left_join: p in Price,
        on: p.cardmarket_id == c.cardmarket_id,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id)
      )

    query =
      if words == [] and is_nil(expansion),
        do: query,
        else: where(query, [c], c.id in subquery(matching_cards(words, expansion)))

    if Map.get(filters, :stock) == :out, do: where(query, false), else: query
  end

  # Per card, whether it has an in-stock, ungraded offer that counts in the
  # market's prices. The list only needs that to filter and order; the price it
  # shows comes from `in_stock_prices/2` for the page's cards, so this query
  # skips the per-offer price arithmetic and the home-shop decision.
  defp stocked_cards(words, expansion, market) do
    all? = words == [] and is_nil(expansion)
    matching = matching_cards(words, expansion)
    terms = Market.price_terms(market, Date.utc_today())

    offers =
      from(o in current_query(),
        where: ^counted(market, Map.keys(terms)),
        where: ^priced_apart(terms, market),
        where: o.in_stock and is_nil(o.grading),
        group_by: o.card_id,
        select: %{card_id: o.card_id}
      )

    # As an array, the matching cards reach their offers through the offers'
    # card index instead of a scan of every offer.
    if all?,
      do: offers,
      else: where(offers, [o], fragment("? = ANY(ARRAY(?))", o.card_id, subquery(matching)))
  end

  defp matching_cards(words, expansion) do
    typos = typos(words)

    cards =
      from(c in Card,
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        select: c.id
      )
      |> expansion_filter(expansion)

    Enum.reduce(words, cards, fn word, query ->
      if word in typos, do: typo_filter(query, word), else: word_filter(query, word)
    end)
  end

  # "161/131" as printed at the bottom of a card: card 161 of a set of 131.
  # Numbers past the count are its secret cards, so the count names the set.
  defp word_filter(query, word) do
    case Regex.run(~r"\A0*(\d{1,4})/0*(\d{1,4})\z", word) do
      [_, number, count] -> printed_number_filter(query, number, String.to_integer(count))
      nil -> text_filter(query, word)
    end
  end

  defp printed_number_filter(query, number, count) do
    sets = from(s in Set, where: s.official_card_count == ^count, select: s.id)

    where(
      query,
      [c],
      fragment("ltrim(?, '0') = ?", c.number, ^number) and
        fragment("? = ANY(ARRAY(?))", c.tcgdex_set_id, subquery(sets))
    )
  end

  # Every condition is on the card itself, the set's ones as a list of set
  # ids, so that Postgres combines the cards' trigram and number indexes.
  defp text_filter(query, word) do
    escaped = String.replace(word, ~r/[\\%_]/, fn char -> "\\" <> char end)
    pattern = "%" <> escaped <> "%"
    names = apostrophe_spellings(pattern)
    number = String.trim_leading(word, "0")

    sets =
      from(s in Set,
        where:
          fragment("? ILIKE ANY(?)", s.name, ^names) or ilike(s.abbreviation, ^pattern) or
            ilike(s.tcgdex_id, ^pattern),
        select: s.id
      )

    where(
      query,
      [c],
      fragment("? ILIKE ANY(?)", c.name, ^names) or ilike(c.number, ^pattern) or
        fragment("ltrim(?, '0') = ?", c.number, ^number) or
        fragment("? = ANY(ARRAY(?))", c.tcgdex_set_id, subquery(sets))
    )
  end

  # Names are stored with either apostrophe ("Erika's", "Erika’s") and typed
  # with either. A name is compared with both spellings, as a rewritten column
  # would not use the names' trigram index.
  defp apostrophe_spellings(text),
    do: Enum.uniq(for mark <- ["'", "’"], do: String.replace(text, ["'", "’"], mark))

  # A misspelt card name, within one edit of a name word's start ("meoth"
  # finds Meowth), through the names' ParadeDB index.
  defp typo_filter(query, word),
    do: where(query, [c], fragment("? &&& ?::text::pdb.fuzzy(1, t)", c.name, ^word))

  # Shorter words are prefixes still being typed; one edit would match
  # almost anything.
  @min_typo_length 4

  # A letters-only word that no card name and no set name, abbreviation or id
  # holds is a typo. One that some card holds is meant as typed, even when no
  # shop sells that card.
  defp typos(words) do
    case Enum.filter(words, &typo_candidate?/1) do
      [] ->
        []

      candidates ->
        held =
          candidates
          |> Enum.with_index(1)
          |> Enum.map_join(", ", fn {_word, index} ->
            pattern = "'%' || $#{index}::text || '%'"

            "EXISTS (SELECT 1 FROM sealed_tcgdex_cards WHERE name ILIKE #{pattern}) OR " <>
              "EXISTS (SELECT 1 FROM sealed_tcgdex_sets WHERE name ILIKE #{pattern} " <>
              "OR abbreviation ILIKE #{pattern} OR tcgdex_id ILIKE #{pattern})"
          end)

        %{rows: [found]} = Repo.query!("SELECT " <> held, candidates)
        for {word, false} <- Enum.zip(candidates, found), do: word
    end
  end

  defp typo_candidate?(word),
    do: String.length(word) >= @min_typo_length and Regex.match?(~r/\A\p{L}+\z/u, word)

  @doc """
  The market's card list without a search or an expansion: its first page
  (`browse/3`), its expansion filter and the cards each price band and the
  remainder hold (`band_counts/2`). `shops_only` (default true, the cards in
  stock the banner counts) picks the list's scope; the card list's default
  asks for false. The same for every visitor of the market, so shared for a
  few minutes; later pages are read as they are asked for.
  """
  def discovery(%Market{} = market, shops_only \\ true) do
    Cache.fetch({:card_discovery, market.code, shops_only}, fn ->
      filters = %{query: "", expansion: nil, shops_only: shops_only}

      %{
        available: browse(filters, 0, market),
        expansions: expansion_facets(filters, market),
        bands: band_counts(filters, market)
      }
    end)
  end

  @doc """
  The expansions of the cards a search finds, for the list's expansion filter:
  newest first, each with its logo and the number of its cards in the list's
  scope; the chosen one stays listed when the search leaves none of it.
  """
  def expansion_facets(filters, %Market{} = market) do
    logos = ExpansionLogo.mirrored_urls()
    # Named per expansion as the product list names it, not after one of its
    # TCGdex sets ("Brilliant Stars", not "Brilliant Stars Trainer Gallery").
    counts =
      from(
        [c, s] in browse_query(
          %{filters | expansion: nil}
          |> Map.put(:shops_only, shops_scope?(filters))
          |> Map.delete(:stock),
          market
        ),
        group_by: s.cardmarket_expansion_id,
        order_by: [desc_nulls_last: max(s.released_on)],
        select: %{id: s.cardmarket_expansion_id, count: count(c.id, :distinct)}
      )
      |> Repo.all()

    chosen =
      if filters.expansion && !Enum.any?(counts, &(&1.id == filters.expansion)),
        do: [%{id: filters.expansion, count: 0}],
        else: []

    names = Expansions.names(Enum.map(counts ++ chosen, & &1.id))

    for expansion <- counts ++ chosen,
        name = Map.get(names, expansion.id),
        do:
          Map.merge(expansion, %{name: name, edition: :en, logo_url: Map.get(logos, expansion.id)})
  end

  defp stock_filter(query, :in), do: where(query, [_, _, o], not is_nil(o.card_id))
  defp stock_filter(query, :out), do: where(query, [_, _, o], is_nil(o.card_id))
  defp stock_filter(query, nil), do: query

  defp expansion_filter(query, nil), do: query
  defp expansion_filter(query, id), do: where(query, [_, s], s.cardmarket_expansion_id == ^id)

  # Shipping dominates when trend is below the shipping component of the
  # backend reference. Reference alone owns shipping thresholds/amounts.
  def shipping_dominates?(price, variant, market) do
    trend = price && if(variant == :reverse, do: price.trend_holo, else: price.trend)
    delivered = variant != :special && Reference.delivered_eur(trend, market)
    !!(delivered && Decimal.lt?(trend, Decimal.sub(delivered, trend)))
  end

  # "Pennies": a card at most 3 zł, or as much in another market's currency
  # (`Market.pln_limit/3`).
  @pennies_pln Decimal.new(3)
  @good_share Decimal.new("0.95")

  @doc """
  What a market's card prices are judged with on `today`: the market, the day
  itself (`date`), the euro's rate there (`Market.cardmarket_rate/2`) and the
  most a card may cost to be "pennies" (`card_verdict/4`), nil when a rate is
  unknown.
  """
  @spec context(Market.t(), Date.t()) :: %{
          market: Market.t(),
          date: Date.t(),
          abroad_only?: boolean(),
          rate: %{rate: Decimal.t(), date: Date.t()} | nil,
          pennies_max: Decimal.t() | nil
        }
  def context(%Market{} = market, %Date{} = today \\ Date.utc_today()),
    do: %{
      market: market,
      date: today,
      abroad_only?: not Shops.own_singles?(market),
      rate: Market.cardmarket_rate(market, today),
      pennies_max: pennies_max(market, today)
    }

  defp pennies_max(market, today), do: Market.pln_limit(@pennies_pln, market, today)

  @doc """
  The context for one card, from its in-stock, ungraded offers that count in
  the market (their `shop`s): the card is "abroad-only" when it has some and
  none is a shop at home. Its price is then the item price without delivery,
  as every card's is in a market without singles shops at home (see
  `Shops.own_singles?/1`): a buyer takes many such cards in one parcel. A card
  with an offer of a shop at home keeps the delivery of the shops abroad that
  compete with it, and a card without offers keeps the market's rule.
  """
  def for_card(%{abroad_only?: true} = context, _offers), do: context

  def for_card(context, offers) do
    abroad_only? =
      offers != [] and not Enum.any?(offers, &Market.domestic?(&1.shop, context.market))

    %{context | abroad_only?: abroad_only?}
  end

  # With delivery, as a buyer pays it where a shop at home competes; the bare
  # trend where the card's price has no delivery either.
  defp reference(price, variant, %{abroad_only?: false} = context),
    do: Reference.in_market(price, variant, context.rate, context.market)

  defp reference(price, variant, context),
    do: Reference.bare_in_market(price, variant, context.rate, context.market)

  # The reference a card's page shows: the one its shops are compared with, or
  # the bare trend, the card's price everywhere else (`price/1`), where no shop
  # has the card (`sold?`) or the delivered reference is unknown.
  defp page_reference(price, variant, context, sold?) do
    delivered = if sold?, do: reference(price, variant, context)

    {
      delivered || Reference.bare_in_market(price, variant, context.rate, context.market),
      not context.abroad_only? and not is_nil(delivered)
    }
  end

  @doc """
  A card's verdict from its in-stock, ungraded offers of one printing (each
  `price` the compared one in the `context`'s market, `Market.compared/3`),
  cheapest judged against the card's Cardmarket reference: shops price
  singles after Cardmarket, so it is the typical price, with delivery where a
  shop at home competes (`for_card/2`). The limits are a sealed product's
  (`PriceGuide.limits/2`): good up to 95% of it, normal up to 110%,
  expensive above. A good price must also be 95% of the card's bare
  Cardmarket price at most: under a cheap card's delivered reference the
  shipping, not the card, would make it look good. Without a reference there
  is no verdict (`:unknown`), nor for an old card, whose trend does not say
  what it costs (`Expensive.old_card?/1`).
  """
  def card_verdict([], _card, _variant, _context), do: :unavailable

  def card_verdict(offers, card, variant, context) do
    cheapest = Enum.min_by(offers, & &1.price, Decimal)
    reference = reference(card.cardmarket_price, variant, context)

    cond do
      # Special patterns and first editions have no reference of their own.
      variant == :special or "firstEdition" in card.variants or is_nil(reference) ->
        :unknown

      Expensive.old_card?(card) ->
        :unknown

      pennies?(cheapest, reference, card.cardmarket_price, variant, context) ->
        :pennies

      true ->
        bare =
          Reference.bare_in_market(card.cardmarket_price, variant, context.rate, context.market)

        reference_verdict(cheapest.price, reference, bare, context.market)
    end
  end

  # The limits are rounded down to the currency's step (a whole unit, or
  # 0.10 euro or pound), so under a few of them the normal limit can fall
  # below the reference itself: a price no dearer than Cardmarket is never
  # expensive.
  defp reference_verdict(price, reference, bare, market) do
    case PriceGuide.rate(
           price,
           card_limits(reference, bare, market),
           {:cheaper, :similar, :expensive}
         ) do
      :expensive -> if Decimal.lte?(price, reference), do: :similar, else: :expensive
      verdict -> verdict
    end
  end

  # The delivered reference's limits, the good one also at most 95% of the
  # bare Cardmarket price. That one is not rounded down to a whole unit: a
  # bare card price of a few units would lose most of its 5% to rounding.
  defp card_limits(reference, nil, market), do: PriceGuide.limits(reference, market)

  defp card_limits(reference, bare, market) do
    limits = PriceGuide.limits(reference, market)
    %{limits | good_max: Decimal.min(limits.good_max, Decimal.mult(bare, @good_share))}
  end

  # "Pennies in both places" requires a cheap shop price too: at most
  # `@pennies_pln` and no more than the delivered reference. Never mask an
  # expensive offer.
  defp pennies?(_cheapest, _reference, _price, _variant, %{pennies_max: nil}), do: false

  defp pennies?(cheapest, reference, price, variant, context) do
    Decimal.lte?(cheapest.price, context.pennies_max) and
      Decimal.lte?(cheapest.price, reference) and
      shipping_dominates?(price, variant, context.market)
  end

  @doc """
  The answer a card page leads with: the first variant with a shop price,
  else the first one.
  """
  def primary(%{answers: answers}), do: Enum.find(answers, & &1.cheapest) || hd(answers)

  @doc """
  Whether "no Cardmarket price" about this answer would read as the card having
  none: the answer is not judged, while Cardmarket prices a print of the card.
  """
  @spec misread_unknown?(map(), map()) :: boolean()
  def misread_unknown?(page, answer),
    do: answer.verdict == :unknown and Enum.any?(page.answers, & &1.reference)

  @doc """
  What the card costs on Cardmarket without delivery, to say beside `answer`
  as the card's own price: nil without an answer, for a print the page does not
  rate, and where the trend does not price the card (`misread_unknown?/2`).
  """
  @spec answer_trend(map(), map() | nil) :: Decimal.t() | nil
  def answer_trend(_page, nil), do: nil

  def answer_trend(page, answer) do
    if answer.variant == primary(page).variant and not misread_unknown?(page, answer),
      do: answer.trend
  end

  @doc """
  The ordinary print's Cardmarket trend in the market's currency, without
  delivery, beside an answer that is a special print: no Cardmarket price is
  that print's own, and its price says nothing of the ordinary card's. Also
  beside a reverse holo where the card has stamped prices, which are to be read
  against the ordinary card's. Nil for another answer and without a trend.
  """
  @spec ordinary_trend(map()) :: Decimal.t() | nil
  def ordinary_trend(%{price: price} = page) do
    answer = primary(page)

    if answer.cheapest != nil and
         (answer.variant == :special or
            (answer.variant == :reverse and stamped_prices(page) != [])),
       do: Market.in_market(price && price.trend, page.rate, page.market)
  end

  @doc """
  The card's stamped versions Cardmarket prices as products of their own
  (`StampedVersions`), each with its trend in EUR (`eur`) and in the market's
  currency without delivery (`price`); those without a price are left out. They
  stand beside the card's own price and feed nothing else: no verdict, list,
  total or history reads them.
  """
  @spec stamped_prices(map()) :: [
          %{cardmarket_id: pos_integer(), stamp: String.t(), eur: Decimal.t(), price: Decimal.t()}
        ]
  def stamped_prices(%{card: card, rate: rate, market: market}) do
    versions = StampedVersions.of(card.tcgdex_id)
    trends = trends(Enum.map(versions, & &1.cardmarket_id))

    for version <- versions,
        trend = trends[version.cardmarket_id],
        price = Market.in_market(trend, rate, market),
        do: Map.merge(version, %{eur: trend, price: price})
  end

  defp trends([]), do: %{}

  defp trends(cardmarket_ids) do
    [filter: [cardmarket_id: [in: cardmarket_ids]], select: [:cardmarket_id, :trend]]
    |> then(&Cards.list_card_prices!(query: &1))
    |> Map.new(&{&1.cardmarket_id, &1.trend})
  end

  @doc """
  The answer of the printing with the card's cheapest in-stock offer, nil when
  no shop has the card; the page's own answer (`primary/1`) on a tie.
  """
  @spec cheapest_answer(map()) :: map() | nil
  def cheapest_answer(%{answers: answers} = page) do
    [primary(page) | answers]
    |> Enum.filter(& &1.cheapest)
    |> Enum.min_by(& &1.cheapest.price, Decimal, fn -> nil end)
  end

  @doc """
  Whether another printing has the card's lowest price (`cheapest_answer/1`),
  so the answer's own (`primary/1`) is not called the cheapest.
  """
  @spec lower_print?(map()) :: boolean()
  def lower_print?(page) do
    lowest = cheapest_answer(page)
    lowest != nil and lowest.variant != primary(page).variant
  end

  @doc """
  The cheapest in-stock offer of another printing that costs less than the
  page's answer, nil when none is known to. The page judges the answer's
  printing alone (`primary/1`), so it names this offer beside its verdict. An
  answer with delivery in its price, a shop abroad's, is compared with what the
  others cost delivered (`Market.delivered_price/2`).
  """
  @spec cheaper_printing(map()) :: map() | nil
  def cheaper_printing(page) do
    answer = primary(page)
    if answer.cheapest, do: cheaper_printing(page, answer)
  end

  defp cheaper_printing(page, %{variant: variant, cheapest: own}) do
    delivered? = not page.abroad_only? and not Market.domestic?(own.shop, page.market)

    offers =
      for offer <- page.offers,
          counted_in_stock?(offer) and offer.variant != variant,
          %Decimal{} = price <- [page.compared[offer.id]],
          cost = if(delivered?, do: delivered(offer, price, page.market), else: price),
          Decimal.lt?(cost, own.price),
          do: {cost, %{offer | price: price}}

    case offers do
      [] -> nil
      offers -> offers |> Enum.min_by(&elem(&1, 0), Decimal) |> elem(1)
    end
  end

  # Nil, which leaves the offer out, when its delivery is not known. `offer.price`
  # is its item price (`page/4`).
  defp delivered(offer, compared, market),
    do: offer |> Market.compared_offer(offer.price, compared) |> Market.delivered_price(market)

  @doc """
  A card's page in the market: every current offer of its shops there, each
  `price` the item price in the market's currency, with `compared` (by offer
  id) its compared price, nil for a shop only listed; and an answer per
  variant from the in-stock, ungraded offers.
  """
  def page(card, name, path, %Market{} = market) do
    today = Date.utc_today()

    # By the price compared in the answers: a shop abroad's with delivery,
    # unless the card has no shop at home (`for_card/2`). At one price, in the
    # order the page answers with the printings.
    priced =
      [card.id]
      |> current_offers()
      |> priced_offers(market, today)
      |> Enum.sort_by(fn {offer, item, compared} ->
        {not offer.in_stock, Decimal.to_float(compared || item),
         Enum.find_index(@printings, &(&1 == offer.variant)), offer.shop, offer.id}
      end)
      |> Enum.uniq_by(fn {offer, _item, _compared} -> listing(offer) end)
      |> Enum.uniq_by(fn {offer, item, _compared} -> {look(offer), row_price(offer, item)} end)
      |> Enum.uniq_by(fn {offer, _item, _compared} -> {look(offer), differences(offer)} end)

    priced = mark_non_holo(priced, card)
    offers = for {offer, item, _compared} <- priced, do: %{offer | price: item}
    compared = for {offer, _item, %Decimal{} = price} <- priced, do: %{offer | price: price}
    counted = Enum.filter(compared, &counted_in_stock?/1)
    context = market |> context(today) |> for_card(counted)

    variants =
      Enum.uniq(
        [:normal | Enum.map(offers, & &1.variant)] ++
          if("reverse" in card.variants, do: [Reference.print(:reverse, card)], else: [])
      )

    answers =
      variants
      |> Enum.sort_by(&Enum.find_index(@printings, fn v -> v == &1 end))
      |> Enum.map(fn variant ->
        in_stock =
          Enum.filter(
            compared,
            &(&1.in_stock and is_nil(&1.grading) and &1.variant == variant)
          )

        verdict = card_verdict(in_stock, card, variant, context)

        {reference, reference_with_delivery?} =
          page_reference(card.cardmarket_price, variant, context, counted != [])

        %{
          variant: variant,
          cheapest: Enum.min_by(in_stock, & &1.price, Decimal, fn -> nil end),
          reference: reference,
          reference_with_delivery?: reference_with_delivery?,
          trend:
            Reference.bare_in_market(card.cardmarket_price, variant, context.rate, context.market),
          verdict: verdict
        }
      end)

    %{
      card: card,
      expansion_name: name,
      path: path,
      market: market,
      rate: context.rate,
      pennies_max: context.pennies_max,
      abroad_only?: context.abroad_only?,
      answers: answers,
      offers: offers,
      compared: Map.new(priced, fn {offer, _item, compared} -> {offer.id, compared} end),
      image: image(card),
      price: card.cardmarket_price
    }
  end

  # What a buyer can tell a shop's offers of one card apart by. A shop lists the
  # same card on several pages, at times at different prices; the page shows such
  # a listing once, at its cheapest in stock.
  defp listing(offer),
    do:
      {offer.shop, offer.variant, offer.condition, offer.grading,
       Matcher.listing_words(offer.title)}

  # What a row says of a listing. The other words of an ordinary or a reverse
  # print's title are not on the page. A special print is named by its title's
  # words, so those tell its rows apart.
  defp look(%{variant: :special} = offer), do: listing(offer)

  defp look(offer),
    do:
      {offer.shop, offer.variant, offer.condition, offer.grading, offer.language, offer.in_stock,
       Matcher.first_edition?(offer.title)}

  defp row_price(%{variant: :special}, _item), do: nil
  defp row_price(_offer, item), do: Decimal.normalize(item)

  @doc """
  Whether an ordinary print's row needs the word "holo": its title says so, and
  the same shop's row that looks like it has a title that does not.
  """
  @spec holo_beside_plain?(map(), [map()]) :: boolean()
  def holo_beside_plain?(%{variant: :normal} = offer, offers) do
    Matcher.says_holo?(offer.title) and
      Enum.any?(offers, &(look(&1) == look(offer) and not Matcher.says_holo?(&1.title)))
  end

  def holo_beside_plain?(_offer, _offers), do: false

  @doc """
  Whether a card page's ordinary offer is of the copy without foil of a card
  whose own print is holo, as a theme deck holds it (`mark_non_holo/2`).
  """
  @spec non_holo?(map()) :: boolean()
  def non_holo?(%{__metadata__: %{non_holo?: true}}), do: true
  def non_holo?(_offer), do: false

  # Rarities whose copies are holo, or are sold both ways: a Common's plain copy
  # is its own print and needs no word.
  @holo_rarities ["Rare", "Holo Rare"]

  # A copy is without foil where its title says so of a card that has a holo print,
  # by the catalogue or by the same shop's holo copy, sold out or not; or where the
  # title says nothing and the shop also sells the card as holo, for more. Another
  # shop's holo copy tells nothing of a title without the word.
  defp mark_non_holo(priced, %{rarity: rarity} = card) when rarity in @holo_rarities do
    holo =
      for {%{variant: :normal} = offer, item, _compared} <- priced,
          Matcher.says_holo?(offer.title),
          do: {offer, item}

    holo_print? = "holo" in (card.variants || [])

    for {offer, item, compared} <- priced do
      if offer.variant == :normal and
           (named_non_holo?(offer, holo, holo_print?) or under_holo?(offer, item, holo)),
         do: {Ash.Resource.set_metadata(offer, %{non_holo?: true}), item, compared},
         else: {offer, item, compared}
    end
  end

  defp mark_non_holo(priced, _card), do: priced

  defp named_non_holo?(offer, holo, holo_print?) do
    Matcher.says_non_holo?(offer.title) and
      (holo_print? or Enum.any?(holo, fn {other, _item} -> other.shop == offer.shop end))
  end

  defp under_holo?(offer, item, holo) do
    not Matcher.says_non_holo?(offer.title) and not Matcher.says_holo?(offer.title) and
      Enum.any?(holo, fn {other, price} ->
        look(other) == look(offer) and Decimal.lt?(item, price)
      end)
  end

  # Rows that look alike at different prices: one, the cheapest, where only a
  # shop's own codes tell their titles apart, and each its own where a title
  # states what the dearer copy is.
  defp differences(%{variant: :special}), do: nil
  defp differences(offer), do: Matcher.print_differences(offer.title)

  defp image(card) do
    sources = Image.single_sources(card.tcgdex_set, card.number)
    first_mirrored(sources, mirrored_hashes(sources))
  end

  defp mirrored_hashes(sources) do
    sources
    |> Enum.map(&Image.source_hash/1)
    |> Storage.list_mirrored_remote_images!()
    |> MapSet.new(& &1.id)
  end

  defp first_mirrored(sources, mirrored),
    do: Enum.find(sources, &MapSet.member?(mirrored, Image.source_hash(&1)))

  # Keep freshness (including successful empty fetches) owned by Sealed.
  # The OR predicate is bounded by shop count, and card_id remains in SQL.
  # A poor or damaged copy is no offer of its card, even one assigned by hand
  # before its shop changed the title.
  @doc false
  def current_query do
    since = DateTime.add(DateTime.utc_now(), -3 * 86_400, :second)
    latest = Cards.latest_fetches!(since)

    current =
      Enum.reduce(latest, dynamic(false), fn {shop, seen}, acc ->
        dynamic([o], ^acc or (o.shop == ^shop and o.last_seen_at == ^seen))
      end)

    from(o in Offer,
      where: ^current,
      where: is_nil(o.language) or o.language == "en",
      where: is_nil(o.condition) or o.condition != :poor
    )
  end

  @doc """
  The current offers that count in the market's card prices, its cheapest
  shop and the shop count, each `price` the compared one in the market's
  currency (`Market.price_terms/2`, `Market.compared/3` in SQL): a shop
  abroad's includes its delivery to the market. Use it as a subquery, and
  only for prices and counts: its other fields lose their types (a UUID
  comes back as raw bytes).

  `reads` says how much of the market the caller reads, which decides how the
  per-card decision of `for_card/2` is joined (see `card_home/4`): `:all_cards`
  for a caller that reads every card, `:some_cards` for one that narrows to a
  few cards with its own filter.
  """
  @spec compared_query(Market.t(), :all_cards | :some_cards) :: Ecto.Query.t()
  def compared_query(%Market{} = market, reads) when reads in [:all_cards, :some_cards] do
    terms = Market.price_terms(market, Date.utc_today())
    bare = Map.new(terms, fn {shop, {item, _delivery}} -> {shop, {item, nil}} end)
    item_only = compared_price(bare, market)

    query = from(o in counted_query(market, terms), as: :offer)

    if Shops.own_singles?(market) do
      query
      |> card_home(reads, market, terms)
      |> select_merge(
        ^%{
          price:
            dynamic(
              [o, h],
              fragment(
                "CASE WHEN ? THEN ? ELSE ? END",
                h.home == false,
                ^item_only,
                ^compared_price(terms, market)
              )
            ),
          # The same decision the price carries, for a caller that labels it:
          # false exactly when the card is abroad-only (see `card_home/4`).
          home: dynamic([o, h], h.home)
        }
      )
    else
      # No shop of the market's own sells singles, so every card is sold only
      # by shops abroad: the same decision the price carries.
      select_merge(query, ^%{price: item_only, home: dynamic([o], fragment("FALSE"))})
    end
  end

  @doc """
  The printing a card's page answers with and that offer's price, given its
  cheapest in-stock offer of each: the first of #{inspect(@printings)} it has
  one for, which is also how `primary_offers/1` picks the page's own rows. Nil
  when it has none.
  """
  @spec printing(Decimal.t() | nil, Decimal.t() | nil, Decimal.t() | nil) ::
          nil | {atom(), Decimal.t()}
  def printing(normal, reverse, special) do
    @printings
    |> Enum.zip([normal, reverse, special])
    |> Enum.find_value(fn
      {variant, %Decimal{} = price} -> {variant, price}
      _none -> nil
    end)
  end

  # The current offers that count in the market, before any price is chosen.
  defp counted_query(market, terms) do
    from(o in current_query(),
      where: ^counted(market, Map.keys(terms)),
      where: ^priced_apart(terms, market)
    )
  end

  # `for_card/2` in SQL, joined to each offer as `home`: whether a shop at
  # home has an in-stock, ungraded offer of the card that counts. It is nil for
  # a card with none, and false exactly when the card is abroad-only. The
  # price expression carries no subquery of its own, which the outer query
  # repeats.
  #
  # One grouped table over the market computes the decision once per card, a
  # hash join: right for a caller that reads every card (the planner cannot
  # push an outer card filter into a grouped subquery, so it would still scan
  # the market for a set or a search). A lateral lookup of the card's offers
  # reaches only the cards an outer query wants, through the offers' card
  # index, but costs an index probe for each offer, which is dear for the
  # whole market.
  defp card_home(query, :all_cards, market, terms),
    do: join_homes(query, market, terms)

  defp card_home(query, :some_cards, market, terms) do
    home =
      from(i in counted_query(market, terms),
        where: i.card_id == parent_as(:offer).card_id and i.in_stock and is_nil(i.grading),
        select: ^%{home: at_home_any(market)}
      )

    from([o] in query, left_lateral_join: h in subquery(home), on: true)
  end

  defp join_homes(query, market, terms) do
    homes =
      from(i in counted_query(market, terms),
        where: i.in_stock and is_nil(i.grading),
        group_by: i.card_id,
        select: ^%{card_id: dynamic([i], i.card_id), home: at_home_any(market)}
      )

    from([o] in query, left_join: h in subquery(homes), on: h.card_id == o.card_id)
  end

  # Whether any of a card's offers is a shop's at home.
  defp at_home_any(market) do
    at_home = Enum.filter(Shops.keys(), &Market.domestic?(&1, market))
    dynamic([i], fragment("bool_or(? = ANY(?))", i.shop, type(^at_home, {:array, :string})))
  end

  defp counted_in_stock?(offer), do: offer.in_stock and is_nil(offer.grading)

  # `Market.priced/3` for cards: the compared price is the item price for a
  # card without a shop at home (`for_card/2`).
  defp priced_offers(offers, market, today, context \\ nil) do
    priced = Market.priced(offers, market, today)
    context = context || context(market, today)

    abroad_only =
      priced
      |> Enum.filter(fn {offer, _item, compared} -> compared && counted_in_stock?(offer) end)
      |> Enum.group_by(fn {offer, _item, _compared} -> offer.card_id end, &elem(&1, 0))
      |> Enum.filter(fn {_card_id, offers} -> for_card(context, offers).abroad_only? end)
      |> MapSet.new(&elem(&1, 0))

    # Each offer says so, for the shop notes beside a price (`OfferComponents`).
    for {offer, item, compared} <- priced do
      bare? = context.abroad_only? or MapSet.member?(abroad_only, offer.card_id)

      {Map.put(offer, :abroad_only?, bare?), item,
       compared && if(bare?, do: item, else: compared)}
    end
  end

  # Poland's prices are the offers' own (`price`), so it needs no `shop_price`.
  defp counted(%Market{code: "pl"}, keys), do: dynamic([o], o.shop in ^keys)

  defp counted(_market, keys), do: dynamic([o], o.shop in ^keys and not is_nil(o.shop_price))

  # One branch per kind of terms, not per shop: most shops of a market share
  # theirs. Poland's own shops keep the offer's stored price, the default.
  defp compared_price(terms, market) do
    terms
    |> Enum.group_by(fn {_shop, shop_terms} -> shop_terms end, fn {shop, _terms} -> shop end)
    |> Enum.reject(fn {shop_terms, _shops} -> shop_terms == {:price, nil} end)
    |> Enum.reduce(dynamic([o], o.price), fn {{item, delivery}, shops}, acc ->
      price = delivered(item_price(item, market), delivery)
      dynamic([o], fragment("CASE WHEN ? THEN ? ELSE ? END", o.shop in ^shops, ^price, ^acc))
    end)
  end

  # The offers of shops that price the market's country apart without a
  # price there are left out, as `Market.priced/3` leaves them out.
  defp priced_apart(terms, %Market{country: country}) do
    terms
    |> Enum.flat_map(fn
      {shop, {{:market_price, apart, shops_own}, _delivery}} -> [{shop, apart, shops_own}]
      _other -> []
    end)
    |> Enum.group_by(fn {_shop, apart, shops_own} -> {apart, shops_own} end, &elem(&1, 0))
    |> Enum.reduce(dynamic(true), fn {{apart, shops_own}, shops}, acc ->
      dynamic(
        [o],
        ^acc and
          (o.shop not in ^shops or
             (is_nil(o.market_prices) and ^(shops_own != nil)) or
             (fragment("jsonb_exists(?, ?)", o.market_prices, ^country) and ^(apart != nil)))
      )
    end)
  end

  defp item_price(:price, _market), do: dynamic([o], o.price)

  # What the shop charges a buyer in the market's country, as
  # `Market.shop_price/3` reads it: the offer's price for the country, or the
  # shop's own price for an offer stored before prices by country were read.
  defp item_price({:market_price, apart, shops_own}, %Market{country: country} = market) do
    in_country =
      dynamic(
        [o],
        fragment("(jsonb_extract_path_text(?, ?, 'price'))::numeric", o.market_prices, ^country)
      )

    dynamic(
      [o],
      fragment(
        "CASE WHEN ? IS NULL THEN ? WHEN jsonb_exists(?, ?) THEN ? END",
        o.market_prices,
        ^in_market(shops_own, dynamic([o], o.shop_price), market),
        o.market_prices,
        ^country,
        ^in_market(apart, in_country, market)
      )
    )
  end

  defp item_price(terms, market), do: in_market(terms, dynamic([o], o.shop_price), market)

  defp in_market(nil, _price, _market), do: dynamic(fragment("NULL::numeric"))
  defp in_market(:shop_price, price, _market), do: price

  defp in_market({:shop_price, from_pln, to_pln}, price, market),
    do: rounded(dynamic(^price * type(^from_pln, :decimal) / type(^to_pln, :decimal)), market)

  # `Market.rounded/2` in SQL: a whole-unit currency keeps its hundredths
  # below one unit.
  defp rounded(amount, %Market{decimals: 0}),
    do:
      dynamic(
        fragment(
          "CASE WHEN round(?, 2) > 0 AND round(?, 2) < 1 THEN round(?, 2) ELSE round(?, 0) END",
          ^amount,
          ^amount,
          ^amount,
          ^amount
        )
      )

  defp rounded(amount, %Market{decimals: decimals}),
    do: dynamic(fragment("round(?, ?::integer)", ^amount, ^decimals))

  defp delivered(item, nil), do: item

  defp delivered(item, {shipping, nil}), do: dynamic(^item + type(^shipping, :decimal))

  defp delivered(item, {shipping, free_from}),
    do:
      dynamic(
        fragment(
          "CASE WHEN ? >= ? THEN ? ELSE ? + ? END",
          ^item,
          type(^free_from, :decimal),
          ^item,
          ^item,
          type(^shipping, :decimal)
        )
      )

  def current_offers(card_ids) do
    from(o in current_query(),
      where: o.card_id in ^card_ids,
      order_by: [desc: o.in_stock, asc: o.price, asc: o.shop, asc: o.id]
    )
    |> Repo.all()
  end

  @doc """
  The cards of these sets with their prices in the market: the cheapest
  in-stock offer (`offer_price`, `offer_shop`, `offer_variant`; `normal_offer`,
  the normal print's; `ordinary_offer`, that of any print but a special one)
  and the Cardmarket trend, alone and as the card's price is
  compared (`for_card/2`), in its currency.
  """
  def enrich(cards, sets, %Market{} = market),
    do: enrich(cards, sets, market, context(market))

  @doc false
  def enrich(cards, sets, %Market{} = market, context) do
    offers = in_stock_prices(Enum.map(cards, & &1.id), market, context)

    names =
      context[:expansion_names] || Expansions.names(Enum.map(sets, & &1.cardmarket_expansion_id))

    collisions = collision_ids(Enum.map(sets, & &1.cardmarket_expansion_id))
    sets = Map.new(sets, &{&1.id, &1})

    Enum.map(cards, fn card ->
      set = Map.fetch!(sets, card.tcgdex_set_id)
      rows = Map.get(offers, card.id, [])
      name = Map.get(names, set.cardmarket_expansion_id)

      card
      |> with_prices(rows, context)
      |> with_public_identity(set, name, collisions)
    end)
  end

  defp in_stock_prices(card_ids, market, context \\ nil) do
    from(o in current_query(),
      where: o.card_id in ^card_ids and o.in_stock and is_nil(o.grading),
      select:
        map(o, [
          :id,
          :card_id,
          :price,
          :shop_price,
          :currency,
          :market_prices,
          :shop,
          :title,
          :variant,
          :condition,
          :in_stock,
          :grading
        ])
    )
    |> Repo.all()
    |> priced_offers(market, (context && context[:date]) || Date.utc_today(), context)
    |> Enum.flat_map(fn
      {offer, item, %Decimal{} = compared} -> [Market.compared_offer(offer, item, compared)]
      {_offer, _item, nil} -> []
    end)
    |> Enum.sort_by(&{Decimal.to_float(&1.price), &1.shop, &1.id})
    |> Enum.group_by(& &1.card_id)
  end

  defp with_prices(card, offers, context) do
    trend = card.cardmarket_price && card.cardmarket_price.trend
    context = for_card(context, offers)

    card
    |> Map.put(:abroad_only?, context.abroad_only?)
    |> Map.put(:offer_price, if(offers != [], do: hd(offers).price))
    |> Map.put(:offer_shop, if(offers != [], do: hd(offers).shop))
    |> Map.put(:offer_variant, if(offers != [], do: hd(offers).variant))
    |> Map.put(:ordinary_offer, Enum.find(offers, &(&1.variant != :special)))
    # Only a normal print compares with the Cardmarket trend, as on the card's page.
    |> Map.put(:normal_offer, Enum.find(offers, &(&1.variant == :normal)))
    |> Map.put(:cardmarket_trend, Market.in_market(trend, context.rate, context.market))
    |> Map.put(:cardmarket_delivered, reference(card.cardmarket_price, :normal, context))
  end

  defp with_public_identity(card, set, name, collisions) do
    card
    |> Map.put(:image_sources, Image.single_sources(set, card.number))
    |> Map.put(:expansion_name, name)
    |> Map.put(
      :public_path,
      if(name, do: path(card, name, set.cardmarket_expansion_id, collisions))
    )
  end

  @doc "Resolves the public identity of the one card selected for the market banner."
  def with_public_identity(card) do
    set = card.tcgdex_set
    name = Map.get(Expansions.names([set.cardmarket_expansion_id]), set.cardmarket_expansion_id)
    collisions = collision_ids([set.cardmarket_expansion_id], [card.number])
    with_public_identity(card, set, name, collisions)
  end

  @doc "In-stock card prices for the market banner, without building thousands of links and image URLs."
  def market_cards(%Market{} = market) do
    rows =
      from([c, s, _o, p] in browse_query(%{query: "", expansion: nil}, market),
        select: {
          struct(c, [:id, :tcgdex_id, :tcgdex_set_id, :name, :number, :variants]),
          struct(s, [
            :id,
            :tcgdex_id,
            :cardmarket_expansion_id,
            :card_images_url,
            :abbreviation,
            :cards_source_url,
            :released_on
          ]),
          struct(p, [:cardmarket_id, :trend])
        }
      )
      |> Repo.all()

    offers = in_stock_prices(Enum.map(rows, fn {card, _, _} -> card.id end), market)

    context = context(market)

    Enum.map(rows, fn {card, set, price} ->
      %{card | cardmarket_price: price, tcgdex_set: set}
      |> with_prices(Map.get(offers, card.id, []), context)
    end)
  end

  @doc "How many cards the English sets of named expansions hold."
  def catalogue_size do
    from(c in Card,
      join: s in Set,
      on: c.tcgdex_set_id == s.id,
      where: s.language == "en" and not is_nil(s.cardmarket_expansion_id)
    )
    |> Repo.aggregate(:count)
  end

  @doc "The Cardmarket product ids of the cards in our catalogue."
  def cardmarket_ids do
    from(c in Card,
      where: not is_nil(c.cardmarket_id),
      distinct: true,
      select: c.cardmarket_id
    )
    |> Repo.all()
  end

  @doc "How many shops counted in the market's card prices have an ungraded card in stock."
  def shop_count(%Market{} = market) do
    from(o in subquery(compared_query(market, :all_cards)),
      where: o.in_stock and is_nil(o.grading),
      select: count(o.shop, :distinct)
    )
    |> Repo.one()
  end

  @doc """
  A card's price wherever a page names one: its Cardmarket trend in the
  market's currency, without delivery, nil when Cardmarket has none. Shops
  price singles after Cardmarket, so its trend is the source of truth the
  guide's figures start from; the shops' offers are judged against it.
  """
  def price(card), do: Map.get(card, :cardmarket_trend)

  @doc "The mirrored source image of each card by id (nil when not mirrored yet), in one query."
  def images(cards) do
    mirrored = cards |> Enum.flat_map(& &1.image_sources) |> mirrored_hashes()
    Map.new(cards, &{&1.id, first_mirrored(&1.image_sources, mirrored)})
  end

  @doc """
  How many of an expansion's English cards have an answer on their page in
  the market (an in-stock, ungraded current offer, as in `sitemap_cards/1`).
  """
  @spec in_stock_count(integer(), Market.t()) :: non_neg_integer()
  def in_stock_count(expansion_id, %Market{} = market) do
    from(c in Card,
      join: o in subquery(compared_query(market, :some_cards)),
      on: o.card_id == c.id and o.in_stock and is_nil(o.grading),
      join: s in Set,
      on: c.tcgdex_set_id == s.id,
      where: s.language == "en" and s.cardmarket_expansion_id == ^expansion_id,
      select: count(c.id, :distinct)
    )
    |> Repo.one()
  end

  # Only the market's cards whose page has an answer: an in-stock, ungraded
  # current offer there, the same rule as page/4. The rest stay reachable but
  # noindex. Each comes with its expansion, whose set page lists it. Paths are
  # Polish (`Paths.localize/2` gives the region's).
  @spec sitemap_cards(Market.t()) :: [{integer(), String.t(), String.t()}]
  def sitemap_cards(%Market{} = market) do
    cards =
      from(c in Card,
        join: o in subquery(compared_query(market, :all_cards)),
        on: o.card_id == c.id and o.in_stock and is_nil(o.grading),
        join: s in Set,
        on: c.tcgdex_set_id == s.id,
        where: s.language == "en" and not is_nil(s.cardmarket_expansion_id),
        distinct: true,
        select: {c, s.cardmarket_expansion_id}
      )
      |> Repo.all()

    names = Expansions.names(Enum.map(cards, &elem(&1, 1)))
    collisions = collision_ids()

    for {card, id} <- cards,
        name = Map.get(names, id),
        name,
        do: {id, name, path(card, name, id, collisions)}
  end
end
