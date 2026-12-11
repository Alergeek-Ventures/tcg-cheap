defmodule TcgCheapWeb.Article do
  @moduledoc """
  An article written for one region's readers, in that region's language.

  Each article is one module in `lib/tcg_cheap_web/articles/<country>/<topic>.ex`,
  where `<country>` is the file name of the country's module in
  `lib/tcg_cheap/countries/`; the modules are found by directory
  (`TcgCheap.ModuleDir`), like the countries and the languages, so adding an
  article is adding a file. Nothing else names the article: its route, its
  Markdown version, its link preview card, its sitemap entry, its `hreflang`
  alternates and its place in the region's menus come from here.

  An article's prose and the numbers it shows are written in the region's
  language, never translated: `data/2` and `blocks/1` are called under the
  region's Gettext locale, so `TcgCheapWeb.Format` writes the region's
  currency, numbers and dates. The page's chrome (header, menus, footer,
  notices) keeps following the visitor's chosen language.

  The blocks are renderer-independent: the HTML page
  (`TcgCheapWeb.ArticleComponents`) and the Markdown version
  (`TcgCheapWeb.ArticleMarkdown`) render the same list. Inline markup is only
  `[label](url)` and `**bold**`; everything else is text and is escaped.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.ModuleDir
  alias TcgCheap.Sealed.Cache
  alias TcgCheapWeb.{LanguageNames, Paths, Region, SEO}

  @typedoc """
  One piece of an article:

    * `:lead` - the answer, shown larger at the top;
    * `:h2` - a section heading;
    * `:p` - a paragraph;
    * `:list` - bullet points;
    * `:table` - a header row and the rows under it;
    * `:note` - a smaller aside, such as the method;
    * `:sources` - the `{label, url}` pages a claim came from.
  """
  @type block ::
          {:lead, String.t()}
          | {:h2, String.t()}
          | {:p, String.t()}
          | {:list, [String.t()]}
          | {:table, [String.t()], [[String.t()]]}
          | {:note, String.t()}
          | {:sources, [{String.t(), String.t()}]}

  @typedoc """
  An article read for one region: its title, answer, data and blocks, and the
  blocks as its renderers lay them out (what comes before its first \`:h2\`,
  then a section per heading).
  """
  @type read :: %{
          title: String.t(),
          description: String.t(),
          updated_on: Date.t() | nil,
          data: map(),
          intro: [block()],
          sections: [{String.t(), [block()]}]
        }

  @doc "The subject, the same atom across regions (`:booster_prices`, `:where_to_buy`, …)."
  @callback topic() :: atom()

  @doc "The article's last path segment, in the region's language."
  @callback slug() :: String.t()

  @doc """
  The headline, in the region's language. It must also render with `nil` data,
  for menus that do not read the article's data.
  """
  @callback title(map() | nil) :: String.t()

  @doc """
  The answer in at most 160 characters, in the region's language. It must also
  render with `nil` data, for menus that do not read the article's data.
  """
  @callback description(map() | nil) :: String.t()

  @doc "What the article reads: called under the region's language, with the region's market."
  @callback data(Region.t(), DateTime.t()) :: map()

  @doc "The article's blocks, built from `data/2`."
  @callback blocks(map()) :: [block()]

  @doc """
  The day the page shows, given the data it read (or `nil` where no data is
  read, as in the sitemap): the day of the numbers for a page that renders
  today's prices (`data.today`), and the day its prose was checked for a
  hand-written article. It is the kicker, the JSON-LD `dateModified`, the
  sitemap `lastmod` and the Markdown "as of" line.

  A page with both today's numbers and hand-checked facts names the day those
  facts were checked in a `:note` block, dated from `data`; this date is the
  page's, which is what search engines read.
  """
  @callback updated_on(map() | nil) :: Date.t() | nil

  @doc """
  The drawing of the home page's cover, from the data the article read: a map
  with the keys of the drawing the article chooses, such as `:cheapest` for
  the leaflet of the cheapest boosters, `:record` for a showcase or
  `:spread` for the spread of what cards cost; or `nil` for the plain
  cover.

  It is optional: without it the home page draws the plain cover and reads no
  data for it. An article that implements it must not raise on an empty
  market, like `data/2`: a read that raises only leaves the cover plain.
  """
  @callback cover(map()) :: map() | nil

  @optional_callbacks cover: 1

  @doc "Makes a module an article of the guide."
  defmacro __using__(_opts) do
    quote do
      @behaviour TcgCheapWeb.Article
    end
  end

  # The topics Poland already had as LiveViews; their pages keep their URLs and
  # their routes, and are listed with the articles.
  @built_in [:booster_prices, :expensive_cards, :card_value]

  @doc "The title of one of Poland's three pages, in the current language."
  @spec built_in_title(atom()) :: String.t()
  def built_in_title(:booster_prices), do: gettext("Ile kosztuje booster Pokémon?")
  def built_in_title(:expensive_cards), do: gettext("Najdroższe karty Pokémon")
  def built_in_title(:card_value), do: gettext("Ile jest warta twoja karta?")

  @dir Path.expand("articles", __DIR__)

  @countries (case File.ls(@dir) do
                {:ok, entries} ->
                  entries |> Enum.filter(&File.dir?(Path.join(@dir, &1))) |> Enum.sort()

                {:error, _no_articles} ->
                  []
              end)

  @files for country <- @countries,
             file <- ModuleDir.files(Path.join(@dir, country)),
             do: {country, file}

  for {country, file} <- @files do
    @external_resource Path.join([@dir, country, file])
  end

  @modules (for {country, file} <- @files do
              namespace = Module.concat(TcgCheapWeb.Articles, Macro.camelize(country))
              {country, ModuleDir.module(namespace, file)}
            end)

  @doc false
  def __mix_recompile__? do
    # Read the directory again, not the compile-time list: a country's first
    # article adds its directory, which the old list cannot name.
    files =
      case File.ls(@dir) do
        {:ok, entries} ->
          # Sorted as the compile-time list is: the filesystem's order is not,
          # and an unsorted comparison recompiled every article on every compile.
          for country <- Enum.sort(entries),
              File.dir?(Path.join(@dir, country)),
              file <- ModuleDir.files(Path.join(@dir, country)),
              do: {country, file}

        {:error, _missing} ->
          []
      end

    files != @files
  end

  @doc """
  The article directories: one per country file they are written for, named as
  the file is (`czechia`, not the module).
  """
  @spec countries() :: [String.t()]
  def countries, do: @countries

  @doc "Every article of every region."
  @spec all() :: [module()]
  def all, do: Enum.map(@modules, &elem(&1, 1))

  @doc """
  Every topic a page of any region is on, once each: the three pages Poland
  already had, then the articles' topics.
  """
  @spec topics() :: [atom()]
  def topics, do: Enum.uniq(@built_in ++ Enum.map(all(), & &1.topic()))

  @doc "The region's articles."
  @spec modules(Region.t()) :: [module()]
  def modules(%Region{} = region) do
    country = ModuleDir.name(region.country)
    for {dir, module} <- @modules, dir == country, do: module
  end

  @doc "The slugs of the region's articles, as the page links and analytics name them."
  @spec slugs(Region.t()) :: [String.t()]
  def slugs(%Region{} = region), do: Enum.map(modules(region), & &1.slug())

  @doc "The region's article on a topic, if it has one."
  @spec for_topic(Region.t(), atom()) :: module() | nil
  def for_topic(%Region{} = region, topic), do: Enum.find(modules(region), &(&1.topic() == topic))

  @doc false
  # The link title the home page and the footer read, tolerant of an article
  # whose title/1 raises on nil: one bad article must not answer every page of
  # its region with a 500. `Article.Check` rejects such an article at compile
  # time; this is the runtime net under it.
  @spec link_title(module(), Region.t()) :: String.t()
  def link_title(module, %Region{} = region) do
    module.title(nil)
  rescue
    error ->
      TcgCheapWeb.ArticleFailure.report(:title, module, region, error, __STACKTRACE__)
      module.topic() |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()
  end

  @doc false
  @spec link_description(module(), Region.t()) :: String.t()
  def link_description(module, %Region{} = region) do
    module.description(nil)
  rescue
    error ->
      TcgCheapWeb.ArticleFailure.report(:description, module, region, error, __STACKTRACE__)
      ""
  end

  @doc "The region's article under a slug, if it has one."
  @spec fetch(Region.t(), String.t()) :: module() | nil
  def fetch(%Region{} = region, slug), do: Enum.find(modules(region), &(&1.slug() == slug))

  @doc "The topic of a slug in the region, if an article has it."
  @spec topic_for_slug(Region.t(), String.t()) :: atom() | nil
  def topic_for_slug(%Region{} = region, slug) do
    case fetch(region, slug) do
      nil -> nil
      module -> module.topic()
    end
  end

  @doc "A topic's slug in the region, if it has an article on it."
  @spec slug(Region.t(), atom()) :: String.t() | nil
  def slug(%Region{} = region, topic) do
    case for_topic(region, topic) do
      nil -> nil
      module -> module.slug()
    end
  end

  @doc """
  The page on a topic in the region: its article, or one of the three pages
  Poland already had, or nil when the region has neither.
  """
  @spec path(Region.t(), atom()) :: String.t() | nil
  def path(%Region{} = region, topic), do: Paths.page_path(region, topic)

  @doc """
  The page on `topic` in another region whose language is `language`, with
  its path, or nil when no such region has one.
  """
  @spec same_topic_target(Region.t(), atom(), String.t()) :: {Region.t(), String.t()} | nil
  def same_topic_target(%Region{} = region, topic, language) do
    Enum.find_value(Region.all(), fn target ->
      with true <- target.code != region.code,
           true <- target.language == language,
           path when is_binary(path) <- Paths.page_path(target, topic) do
        {target, path}
      end
    end)
  end

  @doc """
  The notice to show when the chosen language is not the page's and a region in
  that language has a page on the same topic: nil otherwise.

  The sentence is in the chosen language, the chrome's; it names the language
  the page is written in, then names the chosen language before the target
  page's own title, which is the link and carries its `lang` and `hreflang`.
  """
  @spec notice(Region.t(), atom(), String.t()) ::
          %{
            language: String.t(),
            hreflang: String.t(),
            path: String.t(),
            article_language: String.t(),
            link_language: String.t(),
            label: String.t()
          }
          | nil
  def notice(%Region{} = region, topic, language) do
    with true <- language != region.language,
         {target, path} <- same_topic_target(region, topic, language) do
      Gettext.with_locale(TcgCheapWeb.Gettext, language, fn ->
        %{
          language: target.language,
          hreflang: target.hreflang,
          path: path,
          article_language: LanguageNames.adverb(region.language),
          link_language: capitalize_first(LanguageNames.adverb(target.language)),
          label: page_title(target, topic)
        }
      end)
    else
      _same_language_or_no_target -> nil
    end
  end

  # "Po polsku:" starts the second half of the notice's sentence; the adverb
  # is written lowercase for the first half ("... jest po czesku").
  defp capitalize_first(<<first::utf8, rest::binary>>),
    do: String.upcase(<<first::utf8>>) <> rest

  # The target page's title in its own language: its article's title or one of
  # Poland's three pages' (which have no article module).
  defp page_title(%Region{pages: pages} = region, topic) do
    if Map.has_key?(pages, topic) do
      built_in_title(topic)
    else
      case for_topic(region, topic) do
        nil -> ""
        module -> link_title(module, region)
      end
    end
  end

  @doc """
  The article as a page reads it: its data, then its blocks, title and answer,
  all under the region's language, which formats its prices, numbers and dates.

  Shared for the cache's lifetime like the guide's other whole-site reads: a
  page reads it twice (the dead render and the connected mount) and the
  Markdown version once more, and crawlers ask for both. The read takes the
  time itself, so a cache run after a fetch prices at the new stock.
  """
  @spec read(module(), Region.t()) :: read()
  def read(module, %Region{} = region) do
    if cache?() do
      Cache.fetch({:article, module, region.code}, fn -> read_in_region(module, region) end)
    else
      read_in_region(module, region)
    end
  end

  @doc false
  # The read as a result, for the pages that answer a failed article with the
  # 503 status page instead of a crash: only the article's own read (its data,
  # blocks, title and answer) is rescued, so a bug elsewhere in a page stays
  # the 500 it is.
  @spec read_or_error(module(), Region.t()) ::
          {:ok, read()} | {:error, Exception.t(), Exception.stacktrace()}
  def read_or_error(module, %Region{} = region) do
    {:ok, read(module, region)}
  rescue
    error -> {:error, error, __STACKTRACE__}
  end

  # A writer edits an article and the code reloads, but the cached read would
  # keep the old prose for ten minutes; in development there is no cache, so a
  # reload is enough. `code_reloader` is on only there (config/dev.exs).
  defp cache? do
    not (Code.ensure_loaded?(TcgCheapWeb.Endpoint) and
           TcgCheapWeb.Endpoint.config(:code_reloader))
  end

  # The cache hands the read task to another process, which is not in the
  # article's region, and formats with the region (its currency) as well as its
  # language: both are set here rather than inherited.
  defp read_in_region(module, region) do
    now = DateTime.utc_now()

    Region.with(region, fn ->
      Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
        build(module, region, now)
      end)
    end)
  end

  defp build(module, region, now) do
    data = module.data(region, now)
    {intro, sections} = TcgCheapWeb.ArticleText.sections(module.blocks(data))

    %{
      data: data,
      title: module.title(data),
      description: module.description(data),
      updated_on: module.updated_on(data),
      intro: intro,
      sections: sections
    }
  end

  @doc """
  An article's search metadata: canonical, `hreflang` alternates to the same
  topic in other regions, the region's home card, and Article JSON-LD whose
  `inLanguage` is the region's language, followed by the breadcrumbs. Call it
  under the region's language.
  """
  @spec seo(module(), Region.t(), map()) :: SEO.t()
  def seo(module, %Region{} = region, data) do
    title = module.title(data)
    canonical = Paths.url(path(region, module.topic()))

    SEO.compose(title, module.description(data), canonical,
      alternates: SEO.alternates(module.topic()),
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      structured_data:
        SEO.json_ld([
          SEO.article(title, module.updated_on(data), canonical),
          SEO.breadcrumbs([SEO.all_products_crumb(), {title, canonical}])
        ])
    )
  end
end
