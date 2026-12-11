defmodule TcgCheapWeb.ArticleFailure do
  @moduledoc """
  Reports an article's failure once per cache period: one log line with the
  stacktrace and one Sentry event grouped by region, article and kind.

  An article's read stores nothing in the cache when it raises, so every
  request runs it again. Reporting each request would turn one broken article
  into a flood of identical events, so the first failure in a cache period is
  reported and the rest are left to the article's status page. A failure of
  `title/1`, `description/1` or `cover/1` is reported the same way: those
  render on the home page and in every page's footer.
  """

  require Logger

  alias TcgCheap.Sealed.Cache

  @what %{
    read: "could not be read",
    title: "title/1 raised",
    description: "description/1 raised",
    cover: "cover/1 failed"
  }

  @doc """
  Reports `kind` (`:read`, `:title`, `:description` or `:cover`) for the
  article `module` in `region`, at most once per cache period.
  """
  @spec report(atom(), module(), TcgCheapWeb.Region.t(), Exception.t(), Exception.stacktrace()) ::
          :ok
  def report(kind, module, region, error, stacktrace) do
    now = System.monotonic_time(:millisecond)
    key = {__MODULE__, kind, module, region.code}

    # `System.monotonic_time/1` may be negative, so "never reported" is
    # `nil`, not 0: 0 would look like a moment in the future.
    case :persistent_term.get(key, nil) do
      reported_until when is_integer(reported_until) and reported_until > now ->
        :ok

      _expired_or_missing ->
        :persistent_term.put(key, now + Cache.cached_for_ms())

        what = Map.get(@what, kind, "failed")

        message =
          "Article #{inspect(module)} in #{region.code} #{what}: #{Exception.message(error)}"

        formatted = Exception.format(:error, error, stacktrace)

        Logger.error(message <> "\n" <> formatted)

        Sentry.capture_message(message,
          level: :error,
          fingerprint: ["article", Atom.to_string(kind), region.code, inspect(module)],
          tags: %{region: region.code, article: inspect(module), failure: kind},
          extra: %{stacktrace: formatted}
        )

        :ok
    end
  end
end
