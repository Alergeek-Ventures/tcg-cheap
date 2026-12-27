defmodule TcgCheap.Sealed.FetchFailure do
  @moduledoc """
  Reports a failed shop fetch as an error: a log line and a Sentry event, so
  it becomes an Issue the owner is alerted about rather than only a line in
  Sentry Logs (Sentry's logger handler turns crashes alone into Issues).

  Events group per fetch kind, shop and failure reason, so a shop failing
  every night stays one Issue, and a new reason or another shop opens its own.
  The key keeps an HTTP status and a transport error's module, and drops the
  details that vary between nights (response snippets, dates).

  A pager failure that says what arrived (`{:pagination_changed, pages}` or
  `{:malformed_pagination, pages}`, a map per page) keeps a constant message:
  the pages go into the event's `reason` and the log line's `fetch_arrived`
  metadata.
  """

  require Logger

  @pager_reasons [:pagination_changed, :malformed_pagination]

  @type kind :: :sealed | :singles

  @spec report(kind(), String.t(), term()) :: :ok
  def report(kind, shop_key, reason) when kind in [:sealed, :singles] do
    message = "#{kind} fetch #{shop_key} failed: #{describe(reason)}"
    reason_key = reason_key(reason)

    Logger.error(message, log_metadata(reason))

    Sentry.capture_message(message,
      level: :error,
      fingerprint: ["shop-fetch", Atom.to_string(kind), shop_key, reason_key],
      tags: %{shop: shop_key, fetch: kind, fetch_reason: reason_key},
      extra: %{reason: inspect(reason)}
    )

    :ok
  end

  defp describe(reason) when is_exception(reason),
    do: "#{inspect(reason.__struct__)}: #{Exception.message(reason)}"

  defp describe(reason), do: inspect_reason(reason)

  @doc "The reason inspected, a pager failure without the pages that arrived."
  @spec inspect_reason(term()) :: String.t()
  def inspect_reason({reason, [%{} | _pages]}) when reason in @pager_reasons, do: inspect(reason)
  def inspect_reason(reason), do: inspect(reason)

  @doc "The metadata of a log line about the reason: the pages of a pager failure that arrived."
  @spec log_metadata(term()) :: keyword()
  def log_metadata({reason, [%{} | _] = pages}) when reason in @pager_reasons,
    do: [fetch_arrived: inspect(pages)]

  def log_metadata(_reason), do: []

  defp reason_key(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp reason_key({:http_status, status}), do: "http_status_#{status}"
  defp reason_key({:transport, module}) when is_atom(module), do: "transport_#{inspect(module)}"

  defp reason_key(reason) when is_tuple(reason) and is_atom(elem(reason, 0)),
    do: Atom.to_string(elem(reason, 0))

  defp reason_key(%module{}), do: inspect(module)
  defp reason_key(_reason), do: "other"
end
