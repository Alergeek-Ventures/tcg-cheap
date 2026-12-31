defmodule TcgCheap.Application do
  @moduledoc false

  use Application

  alias TcgCheap.Sealed.{CacheWarmup, FetchWorker}

  @impl true
  def start(_type, _args) do
    # libvips picks the loader from the content, so this limits it to the
    # formats that TcgCheap.Storage.ImageDownload accepts.
    :ok = Vix.Vips.allow_loaders([:jpeg, :png, :webp, :gif])
    # Before anything can crash with a visitor's location in its state.
    :ok = TcgCheapWeb.LocationLogFilter.install()
    FetchWorker.attach_failure_reports()
    :ok = TcgCheap.JobShutdown.attach()
    :ok = CacheWarmup.attach()

    children = [
      TcgCheapWeb.Telemetry,
      TcgCheap.Repo,
      # Migrates before anything uses the database; a failing migration stops
      # the start, so a new container never becomes healthy on a bad schema.
      {Ecto.Migrator, repos: Application.fetch_env!(:tcg_cheap, :ecto_repos)},
      {AshAuthentication.Supervisor, otp_app: :tcg_cheap},
      {TcgCheapWeb.AdminLoginLimiter, Application.get_env(:tcg_cheap, :admin_login_limiter, [])},
      # The same fixed window: report photos the server signs per address, and
      # checks per photo.
      Supervisor.child_spec(
        {TcgCheapWeb.AdminLoginLimiter,
         name: TcgCheapWeb.ReportPhotoLimiter, limit: 10, window_ms: :timer.hours(1)},
        id: TcgCheapWeb.ReportPhotoLimiter
      ),
      {DNSCluster, query: Application.get_env(:tcg_cheap, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: TcgCheap.PubSub},
      {Task.Supervisor, name: TcgCheap.Storage.DownloadSupervisor},
      TcgCheap.BoundedRequest,
      TcgCheap.Bot.Hosts,
      {Oban, Application.fetch_env!(:tcg_cheap, Oban)},
      {Task.Supervisor, name: TcgCheap.Sealed.Cache.Refreshes},
      CacheWarmup,
      # Start to serve requests, typically the last entry
      TcgCheapWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: TcgCheap.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Keeps the endpoint configuration in step with application upgrades.
  @impl true
  def config_change(changed, _new, removed) do
    TcgCheapWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
