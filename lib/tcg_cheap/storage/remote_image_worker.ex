defmodule TcgCheap.Storage.RemoteImageWorker do
  @moduledoc """
  Backfills and refreshes the known card images, logos and photos without
  fetching during requests; with the `scans_only` argument the card databases'
  images alone.
  """
  use Oban.Worker,
    queue: :media,
    max_attempts: 3,
    unique: [period: :infinity, states: [:available, :scheduled, :executing]]

  alias TcgCheap.Storage.RemoteImageMirror

  @register_batch 500
  @mirror_batch 40

  @impl Oban.Worker
  def timeout(_job), do: :timer.minutes(20)

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"registered" => true} = args}) do
    if mirror(args) == @mirror_batch, do: {:snooze, 1}, else: :ok
  end

  def perform(%Oban.Job{args: args}) do
    RemoteImageMirror.register_all(@register_batch)

    if mirror(args) == @mirror_batch do
      case args |> Map.put("registered", true) |> new() |> Oban.insert() do
        {:ok, _job} -> :ok
        {:error, reason} -> {:error, reason}
      end
    else
      :ok
    end
  end

  defp mirror(args), do: RemoteImageMirror.run(@mirror_batch, args["scans_only"] == true)

  @doc "Starts a complete bounded scan and mirror run (also scheduled by cron)."
  @spec enqueue() :: {:ok, Oban.Job.t()} | {:error, term()}
  def enqueue, do: %{} |> new() |> Oban.insert()
end
