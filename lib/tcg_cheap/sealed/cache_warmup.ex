defmodule TcgCheap.Sealed.CacheWarmup do
  @moduledoc """
  Reads the shared entries that the home pages and every page's footer show
  (`TcgCheap.Sealed.Cache`) once the application starts, so the first visitors
  after a deploy do not wait for them. Each entry then refreshes in the
  background as its readers find it expired.

  It also reads every entry again when a job that changes what they are read
  from has finished (`reread_soon/0`, attached to Oban's job events by
  `attach/0`): without it, on a quiet site the first visitor after the nightly
  jobs would be served what the entries read before them.

  The list follows `TcgCheapWeb.HomeLive.mount/3`, its articles and
  `TcgCheapWeb.SiteFooter`: an entry left out is read by its first reader, as
  before.
  """

  use Task, restart: :temporary

  alias TcgCheap.Cards
  alias TcgCheap.Countries

  alias TcgCheap.Sealed.{
    BoosterGuide,
    Cache,
    Deals,
    Expansions,
    HomeBanner,
    Market,
    SetStock,
    ShopDirectory,
    Shops,
    Stock
  }

  require Logger

  # What the cached reads come from: shop offers and prices (a shop's fetch,
  # stored by its last step), the Cardmarket catalogue and prices, the TCGdex
  # cards, and the exchange rates that prices abroad and card values use.
  # REBEL's suggested prices are read by no cached entry.
  @source_workers Enum.map(
                    [
                      TcgCheap.Sealed.FetchWorker,
                      TcgCheap.Sealed.CatalogueImportWorker,
                      TcgCheap.Cards.SyncWorker,
                      TcgCheap.Pricing.ExchangeRateWorker
                    ],
                    &inspect/1
                  )

  # A re-read holds its place this long after it ends, so that the jobs of a
  # run that lasts hours cause one re-read in ten minutes at most, not one
  # after the other for as long as the run goes on: each re-read is the
  # database time of every entry and, for every entry stored, a scan of all
  # processes. Ten minutes is how long a reader takes an entry as fresh anyway.
  @reread_gap_ms :timer.minutes(10)

  @refreshes TcgCheap.Sealed.Cache.Refreshes
  @handler "tcg-cheap-cache-reread"

  def start_link(_arg), do: Task.start_link(&run/0)

  @doc "Attaches the handler of Oban's finished jobs; called at app start."
  @spec attach() :: :ok
  def attach do
    _detached = :telemetry.detach(@handler)

    case :telemetry.attach(@handler, [:oban, :job, :stop], &__MODULE__.handle_event/4, nil) do
      :ok -> :ok
      {:error, reason} -> Logger.warning("cache not re-read after jobs: #{inspect(reason)}")
    end
  end

  # A shop's fetch is one job per shop and a whole-site run takes hours: only a
  # job that finished its work counts (not a snooze to the next step, not a
  # failure, which stores nothing), and `reread_soon/0` coalesces them.
  # :telemetry detaches a handler that raises, so a failure is only logged.
  @doc false
  def handle_event(_event, _measurements, %{state: :success, job: %{worker: worker}}, _config)
      when worker in @source_workers do
    reread_soon()
  catch
    kind, reason ->
      Logger.warning(
        "cache re-read not started: #{Exception.format(kind, reason, __STACKTRACE__)}"
      )
  end

  def handle_event(_event, _measurements, _metadata, _config), do: :ok

  @doc """
  Reads every cached entry again in the background, once all the jobs that
  finished before this call are stored. At most one re-read runs and one waits:
  a call made while one waits does nothing, because the waiting one reads
  after it too.
  """
  @spec reread_soon() :: :ok
  def reread_soon do
    {:ok, _pid} = Task.Supervisor.start_child(@refreshes, &reread_coalesced/0)
    :ok
  end

  defp reread_coalesced do
    waiting = {{__MODULE__, :waiting}, self()}
    running = {{__MODULE__, :running}, self()}

    if :global.set_lock(waiting, [node()], 0) do
      true = :global.set_lock(running, [node()], :infinity)
      :global.del_lock(waiting, [node()])

      try do
        {us, :ok} = :timer.tc(&Cache.reread_all/0)
        Logger.info("Cache re-read finished in #{div(us, 1000)} ms")
        Process.sleep(@reread_gap_ms)
      after
        :global.del_lock(running, [node()])
      end
    end

    :ok
  end

  @doc "Reads every entry; one that fails is logged and left to its first reader."
  @spec run() :: :ok
  def run do
    {us, _} = :timer.tc(fn -> Enum.each(reads(), &read/1) end)
    Logger.info("Cache warm-up finished in #{div(us, 1000)} ms")
  end

  defp reads do
    shared = [
      &BoosterGuide.guide/0,
      &Cards.Expensive.overview/0,
      &Cards.Value.guide/0,
      # Shared by every market's shops page.
      &ShopDirectory.counts/0
    ]

    # Each region's home page and its deals.
    deals = for market <- Market.all(), do: fn -> Deals.current(market) end

    # The newest sets each region's footer shows, per market.
    newest_sets =
      for market <- Market.all(), do: fn -> Expansions.newest(1, market) end

    # The singles banner, and with it the home page's banner of the dearest cards in stock
    # (`TcgCheap.Sealed.HomeBanner`), read the same way.
    banners =
      for market <- Market.all(),
          Shops.singles?(market),
          do: [fn -> Cards.SinglesBanner.market(market) end, fn -> HomeBanner.read(market) end]

    # Each singles market's card list in its default (all cards) scope.
    discoveries =
      for market <- Market.all(),
          Shops.singles?(market),
          do: fn -> Cards.Guide.discovery(market, false) end

    # Every product page reads each region's stock for its alternates, and the
    # products list's price order reads Poland's too (its own list needs only
    # the stored availability).
    stock =
      for market <- Market.all(),
          do: fn -> Stock.in_stock_ids(market, DateTime.utc_now()) end

    # Each region's shops page and the sets it lists.
    guides =
      for market <- Market.all(),
          ShopDirectory.available?(market),
          do: [fn -> ShopDirectory.directory(market) end, fn -> SetStock.stock(market) end]

    # Every region with a graded cards page links to it from its footer, and
    # that link asks whether the market has a slab.
    graded =
      for region <- Countries.regions(),
          region.pages[:graded_cards],
          {:ok, market} <- [Market.fetch(region.code)],
          do: fn -> Cards.Graded.graded(market) end

    # The deck page's examples, priced in each region's shops.
    decks = for market <- Market.all(), do: fn -> Cards.DeckExamples.priced(market) end

    shared ++
      List.flatten(deals) ++
      newest_sets ++
      List.flatten(banners) ++
      discoveries ++
      stock ++
      List.flatten(guides) ++ graded ++ decks
  end

  defp read(fun) do
    fun.()
  rescue
    error ->
      Logger.warning(
        "Cache warm-up read failed: " <> Exception.format(:error, error, __STACKTRACE__)
      )
  end
end
