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
  alias TcgCheapWeb.{Languages, Paths, Region, SEO}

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
          blocks: [block()],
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

  @doc "The day the article's facts were last checked, or `nil` when no data says."
  @callback updated_on() :: Date.t() | nil

  @doc "Makes a module an article of the guide."
  defmacro __using__(_opts) do
    quote do
      @behaviour TcgCheapWeb.Article
    end
  end

  # The topics Poland already had as LiveViews; their pages keep their URLs and
  # their routes, and are listed with the articles.
  @built_in [:booster_prices, :expensive_cards, :card_value]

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
          for country <- entries,
              File.dir?(Path.join(@dir, country)),
              file <- ModuleDir.files(Path.join(@dir, country)),
              do: {country, file}

        {:error, _missing} ->
          []
      end

    files != @files
  end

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

  @doc "The region's article on a topic, if it has one."
  @spec for_topic(Region.t(), atom()) :: module() | nil
  def for_topic(%Region{} = region, topic), do: Enum.find(modules(region), &(&1.topic() == topic))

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

  The strings are in the chosen language, the chrome's; the link is named in
  the target language and carries its `lang` and `hreflang`.
  """
  @spec notice(Region.t(), atom(), String.t()) ::
          %{
            language: String.t(),
            hreflang: String.t(),
            path: String.t(),
            text: String.t(),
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
          text: gettext("Ten artykuł jest w innym języku."),
          label: Languages.get(target.language).name()
        }
      end)
    else
      _same_language_or_no_target -> nil
    end
  end

  @doc """
  The article as a page reads it: its data, then its blocks, title and answer,
  all under the region's language, which formats its prices, numbers and dates.
  """
  @spec read(module(), Region.t()) :: read()
  def read(module, %Region{} = region) do
    now = DateTime.utc_now()

    Gettext.with_locale(TcgCheapWeb.Gettext, region.language, fn ->
      data = module.data(region, now)
      blocks = module.blocks(data)
      {intro, sections} = TcgCheapWeb.ArticleText.sections(blocks)

      %{
        data: data,
        title: module.title(data),
        description: module.description(data),
        updated_on: module.updated_on(),
        blocks: blocks,
        intro: intro,
        sections: sections
      }
    end)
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
          SEO.article(title, module.updated_on(), canonical),
          SEO.breadcrumbs([SEO.all_products_crumb(), {title, canonical}])
        ])
    )
  end
end
