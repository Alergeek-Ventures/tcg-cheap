defmodule TcgCheap.Sealed.Refresh do
  @moduledoc """
  Fetches one shop through its feed client (`source`). Sealed offers commit
  first; singles are then stored and matched in a separate transaction under
  their own lock, so they never hold up sealed price recomputations.

  The sealed transaction upserts every sealed offer seen and `recompute/2`s: the
  offers just read are re-matched (manual assignments are kept), those of a set
  not released yet become pre-orders, automatic
  matches priced implausibly low are held out of prices (`Plausibility`), today's lowest
  shop price is recorded per product, and each product's availability, lowest
  price (or, with nothing in stock, lowest pre-order price) and image are
  refreshed. A failed fetch writes nothing; a shop listing no products at all
  counts as failed, so its last offers simply age out instead of staying
  current. A shop that lists singles but no sealed products, while its previous
  fetch left current sealed offers, has a failed sealed side: its sealed
  offers stay current, and its singles are stored. A fetch that keeps fewer
  than 30% of a large shop's previous sealed offers is stored but reported.
  """

  alias TcgCheap.Bot
  alias TcgCheap.Cards
  alias TcgCheap.Repo
  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{
    DailyPrice,
    Expansions,
    FetchFailure,
    FetchJournal,
    Market,
    MarketDailyPrice,
    Matcher,
    Offer,
    Plausibility,
    Shop,
    ShopFeed,
    ShopFetch,
    Shops
  }

  require Ash.Query
  require Logger

  @max_price_pln Decimal.new(1_000_000)

  # A stored fetch is reported as dropped offers when the shop's previous fetch
  # left at least `@dropped_min_previous` current sealed offers and this one has
  # fewer than `@dropped_below_percent` percent of them. Small shops are left
  # out: a shop with a handful of offers halves and doubles all the time.
  @dropped_min_previous 30
  @dropped_below_percent 30

  # Shops legally sell prerelease boxes about two weeks before a set's release;
  # an offer for sale earlier than that cannot be shipped yet.
  @prerelease_days 14

  # Matching reads names and set names; availability compares and updates
  # the rest. Kind and edition stay for the product's validations.
  @product_fields [
    :name,
    :set_name,
    :kind,
    :edition,
    :cardmarket_id,
    :cardmarket_expansion_id,
    :available,
    :lowest_price,
    :lowest_preorder_price,
    :image_url,
    :cardmarket_trend,
    :cardmarket_price_updated_on
  ]

  @doc """
  Fetches and stores the shop. `:paused` means a fetch with a journal in its
  `req_options` (`TcgCheap.Sealed.FetchJournal`) stopped for its step before it
  had read the whole shop; nothing was stored, and running it again goes on.
  """
  @spec run(Shop.t(), keyword()) ::
          {:ok, %{offers: non_neg_integer()}} | {:error, term()} | :paused
  def run(%Shop{} = shop, opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)
    req_options = Keyword.get(opts, :req_options, [])

    fetch = fn -> Bot.catch_stop(fn -> shop.source.fetch(shop, req_options) end) end

    case FetchJournal.catch_pause(fetch) do
      :paused ->
        :paused

      {:ok, []} ->
        {:error, :empty_feed}

      # Singles read apart failed: the sealed offers stay current, while the
      # shop's singles are left as they were and age out unless a later fetch
      # reads them again.
      # With no sealed offers either, FetchWorker reports it as a failed sealed fetch.
      {:partial, [], reason} ->
        {:error, reason}

      {:partial, sealed, reason} ->
        FetchFailure.report(:singles, shop.key, reason)

        with {:ok, sealed} <- in_pln(shop, sealed, now),
             do: store_sealed(shop, Enum.map(sealed, &Map.drop(&1, [:kind, :category])), now)

      {:ok, fetched} ->
        with {:ok, fetched} <- in_pln(shop, fetched, now), do: store_offers(shop, fetched, now)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp store_offers(shop, fetched, now) do
    {singles, sealed} = Enum.split_with(fetched, &(Map.get(&1, :kind) == :single))
    sealed = Enum.map(sealed, &Map.drop(&1, [:kind, :category]))

    with {:ok, counts} <- store_sealed_side(shop, sealed, now),
         {:ok, card_counts} <- Cards.Refresh.run(shop, singles, now) do
      {:ok, Map.merge(counts, card_counts)}
    end
  end

  # No sealed products next to singles, from a shop whose last fetch left
  # current sealed offers, is a renamed or emptied sealed category rather than
  # a shop that sells nothing: storing it would end every sealed offer at once.
  # The sealed side is reported failed and left as it was; the singles still
  # get stored.
  defp store_sealed_side(%Shop{singles_only: false} = shop, [], now) do
    if sealed_offers_current?(shop) do
      FetchFailure.report(:sealed, shop.key, :empty_sealed_listing)
      {:ok, %{offers: 0}}
    else
      store_sealed(shop, [], now)
    end
  end

  defp store_sealed_side(shop, sealed, now), do: store_sealed(shop, sealed, now)

  defp sealed_offers_current?(shop), do: current_sealed_offer_count(shop) > 0

  # The shop's offers seen at its latest sealed fetch, the same condition
  # `Sealed.current_offers/3` applies to every offer.
  defp current_sealed_offer_count(shop) do
    case ShopFetch
         |> Ash.Query.filter(shop == ^shop.key and kind == :sealed)
         |> Ash.read_one!(domain: Sealed) do
      nil ->
        0

      %ShopFetch{fetched_at: fetched_at} ->
        Ash.count!(Ash.Query.filter(Offer, shop == ^shop.key and last_seen_at == ^fetched_at),
          domain: Sealed
        )
    end
  end

  # A fetch stored with far fewer offers than the previous one is stored as it
  # is, since a real clearance looks the same, but reported: a changed
  # pagination or a split category would otherwise silently shrink the shop's
  # prices. Called once the transaction has committed.
  defp report_dropped_offers(shop, previous, fetched)
       when previous >= @dropped_min_previous and
              fetched * 100 < previous * @dropped_below_percent,
       do: FetchFailure.report(:sealed, shop.key, {:offers_dropped, previous, fetched})

  defp report_dropped_offers(_shop, _previous, _fetched), do: :ok

  # Every offer keeps the shop's own price (`shop_price`, which other markets
  # convert) and what it costs in the countries the shop prices apart
  # (`market_prices`). A shop abroad's `price` is stored in PLN, so it
  # compares with Polish shops and Cardmarket like any other offer: the price
  # the shop charges buyers in Poland where it was read, else the shop's own
  # at the latest NBP rate (`Market.pln_rate/2`: a rate over a week old fails
  # the fetch).
  defp in_pln(%Shop{currency: currency} = shop, offers, now) do
    offers =
      Enum.map(
        offers,
        &Map.merge(&1, %{
          shop_price: &1.price,
          currency: currency,
          polish_price: get_in(&1, [:market_prices, "PL"]),
          market_prices: stored_market_prices(shop, Map.get(&1, :market_prices, %{}))
        })
      )
      |> Enum.filter(&sold_to_poland?(shop, &1))

    converted =
      case shop.currency do
        "PLN" -> {:ok, offers}
        _abroad -> convert_to_pln(offers, currency, DateTime.to_date(now))
      end

    with {:ok, offers} <- converted do
      offers = Enum.map(offers, &Map.delete(&1, :polish_price))
      # The sanity ceiling is in PLN, not in the shop's currency: sealed
      # cases can legitimately cost over a million forints.
      {valid, invalid} = Enum.split_with(offers, &(not Decimal.gt?(&1.price, @max_price_pln)))

      if invalid != [],
        do:
          Logger.warning("sealed fetch #{shop.key}: skipped #{length(invalid)} over-limit prices")

      if valid == [] and invalid != [], do: {:error, :empty_feed}, else: {:ok, valid}
    end
  end

  defp convert_to_pln(offers, currency, today) do
    currencies =
      offers
      |> Enum.flat_map(&List.wrap(&1.polish_price))
      |> Enum.map(& &1.currency)
      |> Enum.uniq()

    with {:ok, rates} <- pln_rates([currency | currencies], today),
         do: {:ok, Enum.map(offers, &%{&1 | price: polish_price(&1, currency, rates)})}
  end

  defp pln_rates(currencies, today) do
    Enum.reduce_while(Enum.uniq(currencies), {:ok, %{}}, fn currency, {:ok, rates} ->
      case Market.pln_rate(currency, today) do
        {:ok, %{rate: rate}} -> {:cont, {:ok, Map.put(rates, currency, rate)}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  # `Shops` lets a shop state its Polish prices in złoty or in any currency
  # (its own, or the one Shopify Markets charges Poland in), converted at that
  # currency's rate. A sealed product it does not sell to Poland keeps a
  # converted `price`, which is never empty; its `market_prices` lack Poland,
  # so `Market` leaves it out of the Polish market.
  defp polish_price(%{polish_price: %{price: price, currency: "PLN"}}, _currency, _rates),
    do: price

  defp polish_price(%{polish_price: %{price: price, currency: charged}}, _currency, rates),
    do: to_pln(price, Map.fetch!(rates, charged))

  defp polish_price(%{price: price}, currency, rates),
    do: to_pln(price, Map.fetch!(rates, currency))

  # As `Offer.market_prices` stores them: nil for a shop that prices no
  # country apart.
  defp stored_market_prices(shop, prices) do
    if Shops.price_currencies(shop) == %{} do
      nil
    else
      for {country, %{price: price, currency: currency}} <- prices, into: %{} do
        {country, %{"price" => Decimal.to_string(price, :normal), "currency" => currency}}
      end
    end
  end

  # Poland's item price for a single is `offer.price` (no `market_prices`
  # lookup), so a single its shop prices for Poland apart and does not sell
  # there would show with a converted price of the shop's own: it is not
  # stored, in any country.
  defp sold_to_poland?(shop, %{kind: :single} = offer),
    do: not is_map_key(Shops.price_currencies(shop), "PL") or offer.polish_price != nil

  defp sold_to_poland?(_shop, _offer), do: true

  defp to_pln(price, rate), do: price |> Decimal.mult(rate) |> Decimal.round(2)

  # A shop read only for its singles (`Shop.singles_only`) has no sealed side
  # to store or recompute; its sealed products are dropped here.
  defp store_sealed(%Shop{singles_only: true}, _offers, _now), do: {:ok, %{offers: 0}}

  defp store_sealed(shop, offers, now) do
    previous = current_sealed_offer_count(shop)

    with {:ok, %{offers: fetched} = counts} <-
           Repo.transaction(
             fn ->
               lock_recompute()
               eans = Sealed.known_eans()
               upsert_offers(shop, offers, now)

               Sealed.record_shop_fetch!(%{shop: shop.key, fetched_at: now},
                 return_notifications?: true
               )

               recompute(now, rematch_after_fetch(shop, now, eans))
               %{offers: length(offers)}
             end,
             timeout: transaction_timeout()
           ) do
      report_dropped_offers(shop, previous, fetched)
      {:ok, counts}
    end
  end

  # A fetch also rewrites the barcode of the shop's manually assigned offers,
  # and those teach barcodes to every shop's matching.
  defp rematch_after_fetch(shop, now, eans_before),
    do: {:fetched, shop.key, now, changed_eans(eans_before)}

  # A manual write changes the matching of the offer it wrote and, through the
  # barcodes it taught, moved or took back, of every offer carrying one of them.
  defp rematch_after_write(%Offer{id: id}, eans_before),
    do: {:written, [id], changed_eans(eans_before)}

  defp rematch_after_write(_product_or_suggested_price, eans_before),
    do: {:written, [], changed_eans(eans_before)}

  # The barcodes that identify another product than before, or one no more.
  # Matching looks up an offer's own barcode only, so no other offer's match
  # depends on them.
  defp changed_eans(before) do
    now = Sealed.known_eans()

    for {ean, _id} <- Map.merge(before, now), Map.get(before, ean) != Map.get(now, ean), do: ean
  end

  @doc "How long a transaction that recomputes prices may take."
  def transaction_timeout, do: :timer.minutes(5)

  @typedoc """
  The offers whose match may have changed: all of them, those one fetch of a
  shop read, or those written by hand; the latter two with every offer carrying
  a barcode whose product changed.
  """
  @type rematch ::
          :all
          | {:fetched, shop_key :: String.t(), at :: DateTime.t(), changed_eans :: [String.t()]}
          | {:written, offer_ids :: [Ecto.UUID.t()], changed_eans :: [String.t()]}

  @doc """
  Re-matches offers and refreshes daily shop prices and product availability.
  Must run inside a transaction; concurrent recomputations are serialized.

  `rematch` names the offers to re-match. `:all` takes minutes and is required
  only when the catalogue or the matcher itself changed; a fetch and a manual
  write name the offers they touched and the barcodes they changed.
  Prices, availability and history always read every current offer.
  """
  @spec recompute(DateTime.t(), rematch()) :: :ok
  def recompute(%DateTime{} = now, rematch \\ :all) do
    lock_recompute()
    products = Sealed.list_products!(query: [select: @product_fields])
    rematch_offers(products, rematch)
    today = DateTime.to_date(now)
    rate = Market.eur_pln(today)

    matched =
      now
      |> Sealed.current_offers(:all,
        select: [
          :shop,
          :url,
          :product_id,
          :held_product_id,
          :manual?,
          :price,
          :shop_price,
          :currency,
          :market_prices,
          :in_stock,
          :preorder,
          :image_url
        ]
      )
      |> preorder_unreleased(products, today)
      |> hold_implausible(products, today, rate)
      |> Enum.filter(& &1.product_id)

    # A shop abroad counts at its price with delivery to Poland; one with an
    # unknown delivery price is only listed.
    current = Shops.compared(matched)

    record_shop_prices(current, today)
    update_products(products, current)
    Enum.each(Market.all() -- [Market.poland()], &record_market_prices(&1, matched, today))
    :ok
  end

  defp upsert_offers(shop, fetched, now) do
    inputs =
      Enum.map(
        fetched,
        &(&1
          |> Map.put_new(:preorder, false)
          |> preorder_by_title()
          |> Map.merge(%{shop: shop.key, last_seen_at: now}))
      )

    %Ash.BulkResult{status: :success} =
      Ash.bulk_create!(inputs, Offer, :upsert,
        domain: Sealed,
        return_errors?: true,
        stop_on_error?: true
      )
  end

  # An offer for sale whose title says pre-order is one, whatever the feed says.
  defp preorder_by_title(%{in_stock: true, title: title} = offer) do
    if Matcher.preorder_title?(title), do: %{offer | in_stock: false, preorder: true}, else: offer
  end

  defp preorder_by_title(offer), do: offer

  @doc "Runs a manual write and recomputes prices in the same transaction."
  @spec with_recompute((-> {:ok, record, list()} | {:error, term()})) ::
          {:ok, record} | {:error, term()}
        when record: struct()
  def with_recompute(fun) do
    # The lock comes before the write so simultaneous manual writes cannot
    # deadlock against the offer updates performed by recompute/1.
    with_recompute_lock(fn ->
      eans = Sealed.known_eans()

      case fun.() do
        {:ok, record, _notifications} ->
          recompute(DateTime.utc_now(), rematch_after_write(record, eans))
          {:ok, record}

        {:error, error} ->
          {:error, error}
      end
    end)
  end

  @doc """
  Runs a change to stored prices in one transaction under the recompute lock,
  so it cannot interleave with a recomputation. `fun` returns `{:ok, result}`
  to commit or `{:error, error}` to roll back; the caller logs and warms the
  caches only after this returns.
  """
  @spec with_recompute_lock((-> {:ok, result} | {:error, term()})) ::
          {:ok, result} | {:error, term()}
        when result: term()
  def with_recompute_lock(fun) do
    Repo.transaction(
      fn ->
        lock_recompute()

        case fun.() do
          {:ok, result} -> result
          {:error, error} -> Repo.rollback(error)
        end
      end,
      timeout: transaction_timeout()
    )
  end

  @doc """
  Takes the transaction-level advisory lock that serializes sealed recomputations.
  Must be called inside a transaction, before any write that `recompute/2` also
  touches (offers, products), so that transactions take their locks in one
  order and cannot deadlock. Taking it again in the same transaction is harmless.
  """
  @spec lock_recompute() :: :ok
  def lock_recompute do
    Repo.query!("SELECT pg_advisory_xact_lock(hashtext('tcg_cheap:sealed_recompute'))")
    :ok
  end

  defp rematch_offers(products, rematch) do
    offers =
      Sealed.list_offers!(
        query:
          [select: [:title, :ean, :image_url, :manual?, :product_id, :held_product_id, :shop]] ++
            rematch_filter(rematch)
      )

    # A shop selling one edition only matches against that edition's products.
    indexes =
      Matcher.indexes(products, Sealed.known_eans(), Enum.map(offers, &Shops.edition(&1.shop)))

    # An offer that no longer matches (nil) is unmatched again: a wrong match
    # poisons the price history more than a missing one. A held offer still
    # matching its product stays held; `hold_implausible/1` judges it again.
    for %Offer{manual?: false} = offer <- offers,
        id <- [Matcher.product_id(offer, Map.fetch!(indexes, Shops.edition(offer.shop)))],
        id != (offer.product_id || offer.held_product_id) do
      # Nothing subscribes to offer notifications; drop them inside the transaction.
      Sealed.match_offer!(offer, id, return_notifications?: true)
    end
  end

  # An offer in stock of a product nobody can ship yet (`unreleased?/3`) is
  # stored as a pre-order, whatever its shop says, and so is one whose URL says
  # so (`preorder_slug?/1`) until its product is known to be out; returns the
  # current offers as they now stand. Every fetch stores the shop's own stock
  # again (`upsert_offers/3`), so from the day the product can be shipped each
  # shop's next fetch puts its offers in stock.
  defp preorder_unreleased(offers, products, today) do
    released_on = Expansions.released_on()

    unreleased =
      for product <- products,
          unreleased?(product, released_on, today),
          into: MapSet.new(),
          do: product.id

    released =
      for product <- products,
          %Date{} = day <- [Expansions.release_day(product, released_on)],
          not Date.after?(day, today),
          into: MapSet.new(),
          do: product.id

    Enum.map(offers, fn offer ->
      id = offer.product_id || offer.held_product_id

      if offer.in_stock and
           (MapSet.member?(unreleased, id) or
              (preorder_slug?(offer) and not MapSet.member?(released, id))),
         do: Sealed.mark_offer_preorder!(offer, return_notifications?: true) |> elem(0),
         else: offer
    end)
  end

  # Shops of these platforms keep a product's URL when they change its title, so a
  # pre-order word there outlives the pre-order. A title's word is the shop's
  # present statement, also of a reprint sold ahead, and is judged as the offer
  # is stored (`preorder_by_title/1`).
  @slug_sources [ShopFeed.Quickbutik, ShopFeed.Storeborn]

  defp preorder_slug?(%{shop: key, url: url}) do
    case Shops.fetch(key) do
      {:ok, %Shop{source: source}} when source in @slug_sources ->
        url |> URI.parse() |> Map.get(:path) |> to_string() |> Matcher.preorder_title?()

      _other ->
        false
    end
  end

  # A set's products until `@prerelease_days` before its release. A product with a
  # day of its own (`Expansions.own_release_day/1`) has no prerelease: until that day.
  defp unreleased?(product, released_on, today) do
    case {Expansions.own_release_day(product), released_on[product.cardmarket_expansion_id]} do
      {%Date{} = day, _set_day} -> Date.after?(day, today)
      {nil, %Date{} = day} -> Date.diff(day, today) > @prerelease_days
      {nil, nil} -> false
    end
  end

  # Holds the automatic matches `Plausibility` finds implausibly cheap and
  # shows again the held ones it finds plausible; returns the current offers
  # as they now stand.
  defp hold_implausible(offers, products, today, rate) do
    verdicts = Plausibility.judge(offers, products, today, rate)

    Enum.map(offers, fn offer ->
      case {Map.get(verdicts, offer.id), offer} do
        {:implausible, %Offer{product_id: id}} when id != nil ->
          Sealed.hold_offer!(offer, id, return_notifications?: true)
          %{offer | product_id: nil, held_product_id: id}

        {:plausible, %Offer{held_product_id: id}} when id != nil ->
          Sealed.match_offer!(offer, id, return_notifications?: true)
          %{offer | product_id: id, held_product_id: nil}

        _unchanged ->
          offer
      end
    end)
  end

  # `upsert_offers/3` stamps every offer a fetch read with that fetch's time.
  defp rematch_filter(:all), do: []

  defp rematch_filter({:fetched, shop_key, at, eans}),
    do: [filter: [or: [[shop: shop_key, last_seen_at: at], [ean: [in: eans]]]]]

  defp rematch_filter({:written, ids, eans}),
    do: [filter: [or: [[id: [in: ids]], [ean: [in: eans]]]]]

  defp record_shop_prices(current, today) do
    previously_priced =
      for %{lowest_price: %Decimal{}, product_id: id} <-
            Sealed.list_daily_prices_on!(today, query: [select: [:product_id, :lowest_price]]),
          do: id

    current
    |> daily_prices(previously_priced, today)
    |> bulk_record(:record_shop_price)
  end

  # Poland's history is in `DailyPrice` (which also holds the Cardmarket
  # trend); every other market's goes to `MarketDailyPrice`, by the
  # same rules. Without a recent rate for a currency some offer needs, the
  # market's day is not recorded: a lowest price missing a shop would be wrong.
  defp record_market_prices(market, matched, today) do
    case Market.missing_rates(matched, market, today) do
      [] ->
        previously_priced =
          for %{lowest_price: %Decimal{}, product_id: id} <-
                Sealed.list_market_daily_prices_on!(market.code, today,
                  query: [select: [:product_id, :lowest_price]]
                ),
              do: id

        matched
        |> Market.compared(market, today)
        |> daily_prices(previously_priced, today)
        |> Enum.map(&Map.put(&1, :market, market.code))
        |> bulk_record(:record, MarketDailyPrice)

      missing ->
        Logger.warning(
          "#{market.code} prices not recorded on #{today}: no recent rate for #{inspect(missing)}"
        )
    end
  end

  # Today's lowest in-stock compared price and shop count of every product
  # with an offer, and of each one priced earlier today (now out of stock).
  defp daily_prices(current, previously_priced, today) do
    by_product = current |> Enum.filter(& &1.in_stock) |> Enum.group_by(& &1.product_id)
    ids = Enum.uniq(Enum.map(current, & &1.product_id) ++ previously_priced)

    Enum.map(ids, fn id ->
      offers = Map.get(by_product, id, [])

      %{
        product_id: id,
        date: today,
        lowest_price: offers |> Enum.map(& &1.price) |> Enum.min(Decimal, fn -> nil end),
        shops_in_stock: offers |> Enum.map(& &1.shop) |> Enum.uniq() |> length()
      }
    end)
  end

  defp update_products(products, current) do
    by_product = Enum.group_by(current, & &1.product_id)

    for product <- products,
        offers = Map.get(by_product, product.id, []),
        wanted = availability(product, offers),
        wanted !=
          Map.take(product, [:available, :lowest_price, :lowest_preorder_price, :image_url]) do
      Sealed.set_product_availability!(product, wanted, return_notifications?: true)
    end
  end

  defp availability(product, offers) do
    in_stock = offers |> Enum.filter(& &1.in_stock) |> Enum.sort_by(& &1.price, Decimal)
    preorders = if in_stock == [], do: Enum.filter(offers, & &1.preorder), else: []

    %{
      available: in_stock != [],
      lowest_price: List.first(in_stock) && hd(in_stock).price,
      lowest_preorder_price:
        preorders |> Enum.map(& &1.price) |> Enum.min(Decimal, fn -> nil end),
      image_url: image_url(product, in_stock ++ offers)
    }
  end

  # The photo stays while an offer still shows it, so a change of the cheapest
  # shop does not make `TcgCheap.Sealed.PhotoMirror` copy the product again.
  defp image_url(product, offers) do
    images = offers |> Enum.map(& &1.image_url) |> Enum.reject(&is_nil/1)

    if product.image_url in images,
      do: product.image_url,
      else: List.first(images, product.image_url)
  end

  @doc false
  def bulk_record(inputs, action, resource \\ DailyPrice)
  def bulk_record([], _action, _resource), do: :ok

  def bulk_record(inputs, action, resource) do
    %Ash.BulkResult{status: :success} =
      Ash.bulk_create!(inputs, resource, action,
        domain: Sealed,
        return_errors?: true,
        stop_on_error?: true
      )

    :ok
  end
end
