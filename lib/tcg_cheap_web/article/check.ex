defmodule TcgCheapWeb.Article.Check do
  @moduledoc """
  Compile-time checks of the articles (`TcgCheapWeb.Article`): a region's
  articles must not share a slug or a topic, and a slug must be the URL a
  visitor can type — lowercase ASCII kebab-case, and not one of the region's
  own pages.

  A mistake here is a page that returns the wrong region's page, shadows the
  scanner, or cannot be linked; with dozens of articles written by different
  hands it is also easy to make. The checks run when this module compiles, so a
  bad article stops the build with the region and the offending value named.

  This is a module of its own because the articles `use TcgCheapWeb.Article`,
  so they do not exist yet while it compiles. The callbacks are called through
  a nested module: a module body cannot call a local function defined in it.
  """

  alias TcgCheap.ModuleDir
  alias TcgCheapWeb.{Article, Region}

  # The link callbacks are also read with `nil` by the home page, every page's
  # footer and the sitemap. A clause that raises there takes down a page every
  # visitor of the region sees, so their shape is checked here where the build
  # can name the article.
  defmodule LinkText do
    @moduledoc false

    def check!(region, module) do
      title = call_nil!(region, module, :title)

      unless is_binary(title) and title != "" do
        raise ArgumentError,
              "#{region.code}: #{inspect(module)}.title(nil) must return a non-empty string, " <>
                "got #{inspect(title)}"
      end

      description = call_nil!(region, module, :description)

      unless is_binary(description) and description != "" do
        raise ArgumentError,
              "#{region.code}: #{inspect(module)}.description(nil) must return a non-empty " <>
                "string, got #{inspect(description)}"
      end

      if String.length(description) > 160 do
        raise ArgumentError,
              "#{region.code}: #{inspect(module)}.description(nil) is " <>
                "#{String.length(description)} characters, over the 160 a meta description " <>
                "keeps: #{inspect(description)}"
      end

      case call_nil!(region, module, :updated_on) do
        %Date{} ->
          :ok

        other ->
          raise ArgumentError,
                "#{region.code}: #{inspect(module)}.updated_on(nil) must return a Date, " <>
                  "got #{inspect(other)}"
      end
    end

    defp call_nil!(region, module, function) do
      case nil_call(module, function) do
        {:ok, value} ->
          value

        {:error, error} ->
          raise ArgumentError,
                "#{region.code}: #{inspect(module)}.#{function}(nil) raised " <>
                  "#{inspect(error.__struct__)}: #{Exception.message(error)}; " <>
                  "the home page and the footer call it with nil"
      end
    end

    # Raising is left to the caller: an article's exception is wrapped in one
    # that names the article, not re-raised as it is.
    defp nil_call(module, function) do
      {:ok, apply(module, function, [nil])}
    rescue
      error -> {:error, error}
    end
  end

  # Wait for every article module the parallel compiler is still building: a
  # module named by a variable is no compile-time dependency of its own.
  for module <- Article.all(), do: Code.ensure_compiled!(module)

  # An article directory must name a country file: `articles/cz/` (a typo for
  # `czechia`) compiles, is kept off every route by `modules/1`, and would
  # otherwise leave its writer with a page that never appears.
  countries = MapSet.new(Region.all(), &ModuleDir.name(&1.country))

  for country <- Article.countries(), country not in countries do
    raise ArgumentError,
          "articles/#{country} matches no country: there is no lib/tcg_cheap/countries/#{country}.ex"
  end

  for region <- Region.all() do
    modules = Article.modules(region)
    slugs = Enum.map(modules, & &1.slug())
    topics = Enum.map(modules, & &1.topic())
    pages = Map.values(region.slugs) ++ Map.values(region.pages)

    for {slug, copies} <- Enum.frequencies(slugs), copies > 1 do
      raise ArgumentError, "#{region.code}: two articles share the slug #{inspect(slug)}"
    end

    for {topic, copies} <- Enum.frequencies(topics), copies > 1 do
      raise ArgumentError, "#{region.code}: two articles share the topic #{inspect(topic)}"
    end

    for slug <- slugs, not Regex.match?(~r/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, slug) do
      raise ArgumentError,
            "#{region.code}: article slug #{inspect(slug)} is not lowercase ASCII kebab-case"
    end

    # `TcgCheapWeb.SetCanonical` reads the end of a one-segment path with
    # `Paths.expansion_id/1` (`-<digits>`), so it would 301 the article to a set
    # page; the Markdown and link-preview routes would still serve it.
    for slug <- slugs, Regex.match?(~r/-\d+\z/, slug) do
      raise ArgumentError,
            "#{region.code}: article slug #{inspect(slug)} ends in -<digits>, " <>
              "which the site takes for a set URL and redirects; end it with a word instead"
    end

    for slug <- slugs, slug in pages do
      raise ArgumentError,
            "#{region.code}: article slug #{inspect(slug)} is also a page of the region"
    end

    for topic <- topics, Map.has_key?(region.pages, topic) do
      raise ArgumentError,
            "#{region.code}: topic #{inspect(topic)} is also a page of the region"
    end

    # A topic released to search must have an article: a typo in
    # `:articles_indexed` would otherwise leave the article unindexed, or a
    # deleted article would keep a sitemap entry that answers 404.
    for topic <- if(region.articles_indexed == :all, do: [], else: region.articles_indexed),
        topic not in topics do
      raise ArgumentError,
            "#{region.code}: :articles_indexed names #{inspect(topic)}, " <>
              "which no article of the region has"
    end

    for module <- modules do
      LinkText.check!(region, module)
    end
  end
end
