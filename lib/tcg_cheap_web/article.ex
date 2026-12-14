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
  alias TcgCheapWeb.Article.Layouts
  alias TcgCheapWeb.{LanguageNames, Paths, Region, SEO}

  @typedoc """
  One piece of an article:

    * `:lead` - the answer, shown larger at the top;
    * `:h2` - a section heading; it may carry the brand mark of the company the
      section is about, as `{:h2, title, logo}`;
    * `:p` - a paragraph;
    * `:list` - bullet points;
    * `:table` - a header row and the rows under it; `:figures` marks a
      ranking whose phone layout puts the record on one line and its two
      figures side by side under it, and `:prose` a table of sentences rather
      than figures: its last column wraps where the others end, and on a phone
      each row becomes one block with its column named on the line;
    * `:note` - a smaller aside, such as the method;
    * `:caption` - a chart's own caption, ruled off from the block above;
    * `:sources` - the `{label, url}` pages a claim came from, alone or
      behind a disclosure that `summary` names (`sources_opts()`);
    * `:details` - a page's reference material behind a disclosure that its
      summary names, such as a firm's addresses and its fine print;
    * `:chips` - the row of big figures at the top of the Polish guides
      (`chip()`);
    * `:products` - packaging-photo tiles of products (`product_tile()`);
    * `:cards` - card-photo tiles of single cards (`card_tile()`);
    * `:bars` - one bar per row, the longest at full width (`bar()`);
    * `:shops` - the shops with what they have and their delivery
      (`shop_row()`);
    * `:kind` - one product kind: its photo beside a short text
      (`kind()`);
    * `:diagram` - a drawn schematic with numbered callouts and a legend
      (`diagram()`);
    * `:timeline` - paths through dated steps, side by side on a wide
      screen (`timeline()`);
    * `:compare` - two options compared in one column each, stacking on a
      phone (`compare()`);
    * `:compare_list` - the compact comparison list: one row per place,
      platform or firm with its filled icon, its name, the key fact in bold
      ink, one muted line and up to three short cells (`compare_list()`);
    * `:marks` - a checklist whose items carry filled marks instead of numbers
      (`mark()`);
    * `:basket` - the basket as a sum: each thing paid for, then the total
      (`basket()`);
    * `:steps` - numbered steps in a row, stacking on a phone (`step()`);
    * `:photos` - photographs the licence lets the page show, with their
      caption and credit (`photos()`);
    * `:toc` - the page's own contents: every section heading as an anchor
      link, so a long guide shows what it holds before its first section.

  Every block is plain data the article's `data/2` built under the region's
  language: no function receives the page, reads the database or knows the
  region beyond the links and formatted figures already in its maps. An empty
  list renders nothing, so an article may name a block the market cannot fill.
  """
  @type block ::
          {:lead, String.t()}
          | {:intro, intro()}
          | {:h2, String.t()}
          | {:h2, String.t(), %{src: String.t(), name: String.t()}}
          | {:p, String.t()}
          | {:list, [String.t()]}
          | {:table, [String.t()], [[String.t()]]}
          | {:table, [String.t()], [[String.t()]], :figures}
          | {:table, [String.t()], [[String.t()]], :prose}
          | {:note, String.t()}
          | {:caption, String.t()}
          | {:sources, [{String.t(), String.t()}]}
          | {:sources, [{String.t(), String.t()}], sources_opts()}
          | {:details, String.t(), [block()]}
          | {:chips, [chip()]}
          | {:products, [product_tile()]}
          | {:cards, [card_tile()]}
          | {:bars, [bar()]}
          | {:shops, [shop_row()]}
          | {:shops, [shop_row()], %{more: String.t() | nil}}
          | {:kind, kind()}
          | {:diagram, diagram()}
          | {:timeline, timeline()}
          | {:deadlines, deadlines()}
          | {:compare, compare()}
          | {:compare_list, compare_list()}
          | {:marks, [mark()]}
          | {:scale_rows, [scale_row()]}
          | {:basket, basket()}
          | {:steps, [step()]}
          | {:photos, photos()}
          | {:flow, flow()}
          | {:cases, cases()}
          | {:spread, spread()}
          | {:tally, tally()}
          | {:toc, String.t() | nil}

  @typedoc """
  One figure of `:chips`, the Polish guides' answer row: a small label above
  a big value, then a caption. Inline markup is allowed in the label and the
  caption, so a link or a bold word reads as it does in prose.
  """
  @type chip :: %{
          label: String.t(),
          value: String.t(),
          caption: String.t() | nil,
          detail: String.t() | nil
        }

  @typedoc """
  The title's answer beside its figure row: the same `lead` a `:lead` block
  carries, with the page's `chips` next to it on a wide screen and above it
  on a phone. Use it where the figures answer the lead; a page that only
  needs one of the two keeps the plain blocks.

  `opening` is the page's opening figure and its caption: a phone shows the
  lead, then that figure, then the chips, so the first picture is not pushed
  under the figures that summarise it; from 64rem the chips sit beside the lead
  and the figure runs under both.
  """
  @type intro :: %{
          required(:lead) => String.t(),
          required(:chips) => [chip()],
          optional(:opening) => [block()]
        }

  @typedoc """
  A drawn schematic, never a photograph: `kind` picks the drawing (`:slab`,
  a graded card in its case; `:card_checkpoints`, the points a buyer checks on
  a card; `:card_pair`, a genuine card beside a counterfeit;
  `:card_pair_stacked`, the same pair one above the other, wide enough to read
  on a phone; `:card_backs`, a genuine back beside a counterfeit one;
  `:card_backs_edition`, the international back beside the Japanese one;
  `:card_page`, the prices on a card page; `:card_wear`, the places a card
  wears; `:rarity_symbols`, the three rarity marks; `:parcel`, a shipped
  parcel; `:sealed`, a booster box and a pack; `:channels`, the six places a
  buyer can buy in; `:shop_checks`, four checks before paying a shop nobody
  knows; `:sealed_pair`, a sealed booster box beside an opened one; `:basket_sum`, a basket's
  product and delivery beside two shops' deliveries; `:card_post`, one card
  sleeved, boarded and enveloped; `:centering`, the two sides of a card with
  unequal margins; `:grade_scale`, three cards for 10, 9 and 8 with their
  wear; `:cost_stack`, the positions of a grading bill one over another;
  `:condition_scale`, the seven condition grades on one ladder; `:photo_set`, the
  five photographs a used card needs; `:buy_lanes`, a card's two ways from a
  seller to a buyer),
  `title` and `description` are
  the drawing's text alternative for a screen reader, and `callouts` are the
  legend's numbered lines in the drawing's order. `marks` puts each number
  beside the point it names, as `{x, y, point_x, point_y}`, or with its own
  number first when one difference is marked in two places; a drawing that
  names what it shows carries `labels` in the region's language. The drawing
  itself carries only the numbers, never a card's artwork or a grading
  company's logo. The legend is numbered; a kind that draws no numbers passes
  `numbered: false` and gets a plain list instead.
  """
  @type diagram :: %{
          optional(:numbered) => boolean(),
          optional(:marks) => [
            {number(), number(), number(), number()}
            | {number(), number(), number(), number(), number()}
          ],
          optional(:labels) => [String.t()],
          optional(:stamp) => boolean(),
          kind:
            :slab
            | :card_checkpoints
            | :card_pair
            | :card_pair_stacked
            | :card_backs
            | :card_backs_edition
            | :card_page
            | :card_wear
            | :rarity_symbols
            | :parcel
            | :sealed
            | :channels
            | :shop_checks
            | :sealed_pair
            | :basket_sum
            | :card_post
            | :condition_scale
            | :photo_set
            | :buy_lanes
            | :centering
            | :grade_scale
            | :cost_stack,
          title: String.t(),
          description: String.t(),
          callouts: [String.t()]
        }

  @typedoc """
  Paths through dated steps, such as the two Cardmarket protection timelines:
  each path's label and its steps, each a `when` at the dot and one line of
  what happens then. The paths read side by side on a wide screen and one
  under the other on a phone.

  A step may carry a `state`, which colours its dot and its date: `:hold`
  while the money waits somewhere, `:act` for a deadline the reader has to
  meet, `:back` when the money comes back. Optional `legend` spells the
  colours out above the paths, one entry per state that the page uses;
  without it the paths stay in ink, as before.

  A timeline with a single step in every path is a calendar of one date: a
  page that means a deadline rather than a sequence uses `:deadlines`
  instead.
  """
  @type timeline :: %{
          optional(:legend) => [%{state: atom(), label: String.t()}],
          title: String.t(),
          paths: [
            %{
              label: String.t(),
              steps: [
                %{
                  required(:when) => String.t(),
                  required(:text) => String.t(),
                  optional(:state) => atom()
                }
              ]
            }
          ]
        }

  @typedoc """
  One or more deadlines, each exactly one step: the block a page uses where a
  timeline would draw a calendar of a single date. Every path draws as a tile
  whose `when` stands in the large condensed face of the step's colour, above
  its one line of `text`; `drawing` puts a small filled drawing of the thing
  the deadline is about on the tile.
  """
  @type deadlines :: %{
          title: String.t(),
          paths: [
            %{
              optional(:drawing) => :envelope_tracked | :envelope_plain,
              label: String.t(),
              steps: [
                %{
                  required(:when) => String.t(),
                  required(:text) => String.t(),
                  optional(:state) => atom()
                }
              ]
            }
          ]
        }

  @typedoc """
  The money's path, such as buyer to Cardmarket to seller: coloured panels
  joined by arrows, each with a `label`, one line of `text`, and the
  `state` its colour means (`:pay`, `:hold`, `:receive`, `:back`).
  A row on a wide screen, one under the other on a phone; `note` is one
  closing line under the panels.
  """
  @type flow :: %{
          title: String.t(),
          steps: [
            %{
              optional(:drawing) => :hand_pay | :safe | :hand_receive,
              label: String.t(),
              text: String.t(),
              state: atom()
            }
          ],
          note: String.t() | nil
        }

  @typedoc """
  Two or more cases side by side, such as the two remedies a marketplace
  offers: each case's `title`, the `tone` its colour means (`:warn`,
  `:right`, or `:a`/`:b` for a neutral series), and its `lines`, each a
  short `label` over one `text`. The cases stand in one row on a wide screen
  and stack on a phone. `explanation` is one sentence under the cards, for
  what a row cannot say in two lines.
  """
  @type cases :: %{
          optional(:explanation) => String.t(),
          cases: [
            %{title: String.t(), tone: atom(), lines: [%{label: String.t(), text: String.t()}]}
          ]
        }

  @typedoc """
  One bar split between the shares of a whole, such as the cards in the two
  cheapest price bands: each row's linked `label`, its `value` and its
  `share` (any positive number, proportionally), and the `tone` that picks
  its colour. `total` is the line above the bar, `note` the line under the
  legend. The bar is decorative: the legend carries the same labels and
  figures as text.
  """
  @type spread :: %{
          optional(:total) => String.t() | nil,
          optional(:note) => String.t() | nil,
          rows: [
            %{
              label: String.t(),
              value: String.t(),
              share: number(),
              tone: atom(),
              path: String.t() | nil
            }
          ]
        }

  @typedoc """
  A count, a rate and their product, such as 100 cards at 0,10 zł: the two
  factors and the result as one large line beside a brick of cards seen from
  the side, with `tag` on the brick when the page names its hundred.
  `caption` is one line under it.
  """
  @type tally :: %{
          optional(:spoken) => String.t(),
          optional(:tag) => String.t(),
          count: String.t(),
          rate: String.t(),
          total: String.t(),
          caption: String.t() | nil
        }

  @typedoc """
  `:sources`' disclosure: the `summary` names the list ("Źródła (33) ·
  czytane 14 grudnia 2026"), which then stays collapsed on a phone and opens
  itself on a wide screen. A sources block without these stays the plain list.
  """
  @type sources_opts :: %{optional(:summary) => String.t() | nil}

  @typedoc """
  Two options compared in one column each: `columns` names the options, and
  every row starts with the aspect it compares, then one cell per option. The
  table stacks on a phone, each cell under its option's name.
  """
  @type compare :: %{columns: [String.t()], rows: [[String.t()]]}

  @typedoc """
  The compact comparison list: `rows` holds one `compare_list_row()` per
  place, platform or firm, and `columns` (optional) names the 2 or 3 short
  cells each row carries, in order. Rows stack on a phone, their cells as a
  labelled grid, and from 48rem the same rows are a table.
  """
  @type compare_list :: %{
          required(:rows) => [compare_list_row()],
          optional(:columns) => [String.t()]
        }

  @typedoc """
  One row of `:compare_list`: its `icon` (a filled mark: `:shop`,
  `:marketplace`, `:auction`, `:chain`, `:league`, `:abroad`,
  `:local`, `:forum`, `:desk` or `:firm`) or a named company's own mark
  (`logo`, a file under /images/brands) or, for a company with no usable
  mark, its short name set as one (`mark_text`), its name (linked out through `url`
  when given), the key fact in bold ink (`key`), one muted line (`line`), an
  optional figure of today's read (`fact`) and one short cell per column, each
  of at most six words. The row always prints its whole name; the mark only
  stands beside it.
  """
  @type compare_list_row :: %{
          required(:name) => String.t(),
          optional(:icon) => atom(),
          optional(:logo) => String.t(),
          optional(:mark_text) => String.t(),
          optional(:fact) => String.t() | nil,
          optional(:key) => String.t() | nil,
          optional(:line) => String.t() | nil,
          optional(:cells) => [String.t()],
          optional(:url) => String.t() | nil
        }

  @typedoc """
  One item of `:marks`: a filled mark (`:price`, `:truck`, `:basket`,
  `:calendar`, `:document`, `:card` or `:parcel`), its name and one line of
  what to check. The marks name what to check, not an order.
  """
  @type mark :: %{required(:icon) => atom(), required(:title) => String.t(), :text => String.t()}

  @typedoc """
  One row of `:scale_rows`: the grade's `label`, how far the track fills
  (`level`, 1 to 7) and the definition printed on that row.
  """
  @type scale_row :: %{
          required(:label) => String.t(),
          required(:level) => 1..7,
          required(:text) => String.t()
        }

  @typedoc """
  The basket of `:basket`: one row per thing paid for, each with its own
  number and an optional note, then the total under a rule. A page only draws
  it when its read has every number the sum needs. A `dashed` row is a
  condition rather than a fixed cost, and says so in its own line.
  """
  @type basket :: %{
          required(:rows) => [
            %{
              required(:label) => String.t(),
              required(:value) => String.t(),
              optional(:note) => String.t(),
              optional(:dashed) => boolean()
            }
          ],
          required(:total) => %{required(:label) => String.t(), required(:value) => String.t()},
          optional(:caption) => String.t()
        }

  @typedoc """
  One step of `:steps`: its name and one line of what happens in it. The
  steps stand in a row on a wide screen and stack on a phone.
  """
  @type step :: %{title: String.t(), text: String.t()}

  @typedoc """
  Photographs of `:photos`, each with its file under the site's images and its
  `alt` text for a screen reader. `caption` holds one short line per thing the
  picture shows, and `credit` names the source the licence asks for. One
  photograph fills the column; two stand side by side and share the caption.
  An item whose file exists at several widths carries them as `srcset` with the
  `sizes` the layout asks for, and its own `width` and `height` so the column
  reserves the place before the file arrives; `loading` and `fetchpriority`
  follow where the picture sits on the page.
  """
  @type photos :: %{
          optional(:credit) => String.t(),
          optional(:hero) => boolean(),
          items: [
            %{
              required(:src) => String.t(),
              required(:alt) => String.t(),
              optional(:srcset) => String.t(),
              optional(:sizes) => String.t(),
              optional(:width) => pos_integer(),
              optional(:height) => pos_integer(),
              optional(:loading) => String.t(),
              optional(:fetchpriority) => String.t()
            }
          ],
          caption: [String.t()]
        }

  @typedoc """
  One product of `:products`: the packaging photo (or the site's placeholder
  when `image` is nil), the name, the price and the line under it, which says
  the price's basis and the shop. `path` is the product page, already
  localized; `kind` picks the placeholder's shape.
  """
  @type product_tile :: %{
          name: String.t(),
          price: String.t(),
          note: String.t() | nil,
          path: String.t() | nil,
          image: String.t() | nil,
          placeholder: String.t() | nil,
          kind: atom() | nil
        }

  @typedoc """
  One card of `:cards`: its picture, name and price, the line under it
  (`meta`: set and number), the shop the price is from (`note`) and, where one
  is known, the Cardmarket trend (`market`) beside the logo that marks it. A
  card without a picture keeps the placeholder of the card lists.
  """
  @type card_tile :: %{
          name: String.t(),
          price: String.t(),
          meta: String.t() | nil,
          note: String.t() | nil,
          market: String.t() | nil,
          path: String.t() | nil,
          image: String.t() | nil
        }

  @typedoc """
  One row of `:bars`: a linked or plain `label`, the `value` at the bar's
  end, an optional `note` under the label, and `share` from 0 to 1, the
  longest row's being 1. A missing `share` draws the shortest bar; a nil
  `value` draws no bar and prints no figure, so an empty band keeps only its
  label on the axis.
  """
  @type bar :: %{
          label: String.t(),
          value: String.t() | nil,
          share: number() | nil,
          note: String.t() | nil,
          path: String.t() | nil
        }

  @typedoc """
  One shop of `:shops`: its `key` (the logo file, hidden when there is
  none), name, `url`, the one line under the name (`note`: what it has in
  stock and its delivery) and the delivery figure in the price column, if any.
  `delivery_known?` is false for a row whose delivery is the region's word for
  a rate the shop does not publish, so the figure is styled as missing; a row
  without a delivery column omits it.
  """
  @type shop_row :: %{
          required(:key) => String.t(),
          required(:name) => String.t(),
          required(:url) => String.t(),
          required(:note) => String.t() | nil,
          required(:delivery) => String.t() | nil,
          optional(:delivery_known?) => boolean()
        }

  @typedoc """
  One product kind of `:kind`: its name, the photo (or the placeholder), one
  or more short paragraphs beside it, each rendered as inline text, and the
  price with the product it prices (`product`, linked through `path`):
  `price` and `path` are nil when the market has none in stock.
  """
  @type kind :: %{
          name: String.t(),
          text: [String.t()],
          image: String.t() | nil,
          placeholder: String.t() | nil,
          kind: atom() | nil,
          price: String.t() | nil,
          product: String.t() | nil,
          path: String.t() | nil
        }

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
          sections: [TcgCheapWeb.ArticleText.section()]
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

  @doc """
  The drawing of the home page's cover for one article: its own `cover/1` when
  it has one, else the picture the article's layout draws from its own first
  visual (`TcgCheapWeb.Article.Layouts.cover/2`), or `nil` for the plain cover.

  An article converted onto a layout therefore needs no cover of its own.
  """
  @spec cover(module(), map()) :: map() | nil
  def cover(module, data) do
    if function_exported?(module, :cover, 1) do
      module.cover(data)
    else
      Layouts.cover(module.topic(), data)
    end
  end

  @doc """
  Whether the article draws a cover at all, so the home page reads its data only
  for the articles that can.

  A loaded module is taken as loaded: the home page loads every article it
  lists before it asks.
  """
  @spec draws_cover?(module()) :: boolean()
  def draws_cover?(module) do
    function_exported?(module, :cover, 1) or
      Layouts.coverable?(module.topic())
  end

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

  @doc """
  The topics the region's home page and footer link: every topic it has a page
  on, except the region's own articles where it keeps them out of its menus
  (`:articles_listed` in its definition, which defaults to `true`). Such an
  article keeps its page and its language notice; the home page and the footer
  leave it out, while the sitemap follows `indexed_topics/1`, so a released
  article is indexed even though no menu links it.
  """
  @spec listed_topics(Region.t()) :: [atom()]
  def listed_topics(%Region{} = region) do
    for topic <- topics(),
        region.articles_listed or Map.has_key?(region.pages, topic),
        do: topic
  end

  @doc """
  The topics whose pages search engines may index: every topic a region lists,
  and an article a region keeps out of its menus only when it names the topic
  in `:articles_indexed` (every article by default). The sitemap and the
  `hreflang` alternates follow this list, never the menus, so an article can be
  released to search while the home page and the footer still leave it out.
  """
  @spec indexed_topics(Region.t()) :: [atom()]
  def indexed_topics(%Region{} = region) do
    for topic <- topics(), indexed?(region, topic), do: topic
  end

  @doc "The region's articles."
  @spec modules(Region.t()) :: [module()]
  def modules(%Region{} = region) do
    country = ModuleDir.name(region.country)
    for {dir, module} <- @modules, dir == country, do: module
  end

  @doc "The slugs of the region's articles, as the page links and analytics name them."
  @spec slugs(Region.t()) :: [String.t()]
  def slugs(%Region{} = region), do: Enum.map(modules(region), & &1.slug())

  @doc """
  The article slugs the root layout's `data-slugs` gives analytics: every slug
  of a region that lists its articles, none in a region that keeps them out of
  its menus (`listed_topics/1`). Such a region's pages therefore carry exactly
  the slugs they carried before the article existed. The article page itself
  names the current slug on its own `<main>`, which a live navigation swaps,
  while the root layout's attributes are written only on a full load.
  """
  @spec page_slugs(Region.t()) :: [String.t()]
  def page_slugs(%Region{articles_listed: true} = region), do: slugs(region)
  def page_slugs(%Region{}), do: []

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
  topic in other regions that index it, the region's home card, and Article
  JSON-LD whose `inLanguage` is the region's language, followed by the
  breadcrumbs. Call it under the region's language.

  A region that keeps its articles out of its menus
  (`:articles_listed` in its definition) keeps them out of search too, unless
  it names the topic in `:articles_indexed`: an unreleased article answers
  `noindex, follow`, its alternates name only the regions that index the
  topic, and its sitemap leaves it out. A region's own pages (the three Poland
  already had) stay indexed.
  """
  @spec seo(module(), Region.t(), map()) :: SEO.t()
  def seo(module, %Region{} = region, data) do
    title = module.title(data)
    canonical = Paths.url(path(region, module.topic()))

    SEO.compose(title, module.description(data), canonical,
      robots: if(indexed?(region, module.topic()), do: "index, follow", else: "noindex, follow"),
      alternates:
        SEO.alternates(
          module.topic(),
          Enum.filter(Region.all(), &indexed?(&1, module.topic()))
        ),
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      structured_data:
        SEO.json_ld([
          SEO.article(title, module.updated_on(data), canonical),
          SEO.breadcrumbs([SEO.all_products_crumb(), {title, canonical}])
        ])
    )
  end

  # Whether the region's page on the topic is indexed: its own pages always
  # are, and so is an article it has on the topic when it lists its articles or
  # names the topic in `:articles_indexed`.
  defp indexed?(%Region{} = region, topic) do
    Map.has_key?(region.pages, topic) or
      (for_topic(region, topic) != nil and indexed_article?(region, topic))
  end

  defp indexed_article?(%Region{articles_indexed: :all} = region, _topic),
    do: region.articles_listed

  defp indexed_article?(%Region{articles_indexed: topics}, topic), do: topic in topics
end
