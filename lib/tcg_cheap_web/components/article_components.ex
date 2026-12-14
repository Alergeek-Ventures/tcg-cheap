defmodule TcgCheapWeb.ArticleComponents do
  @moduledoc """
  The articles' blocks as HTML, in the guide's article layout
  (`TcgCheapWeb.BoosterPriceLive`'s classes): a lead, then a section per `:h2`
  with its paragraphs, lists, tables and notes. Inline markup is rendered by
  `TcgCheapWeb.ArticleText`; everything else is escaped.
  """

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ListingComponents, only: [product_image: 1]
  import TcgCheapWeb.OfferComponents, only: [shop_logo: 1]

  alias TcgCheapWeb.ArticleText

  # The language wrapper below walks the render tree LiveView keeps for change
  # tracking: `%Phoenix.LiveView.Rendered{dynamic: (changed? -> [dynamic])}`
  # and a comprehension's keyed entry `{key, vars, (vars_changed, track?) ->
  # [dynamic]}`. Both are documented and typed in LiveView's engine, but not an
  # API promise: `mix.exs` allows `phoenix_live_view ~> 1.2`, so a later minor
  # version may change either shape. On a LiveView upgrade, open an article page
  # with another language chosen and use it once; an unexpected shape raises
  # with this module named instead of rendering the visitor's language.
  #
  # A LiveComponent is not supported inside an article slot: LiveView renders
  # components outside its parent's dynamic closure, so the wrapper cannot set
  # the article's language while a component runs. There is none today; the
  # guard below makes adding one fail loudly rather than silently render in the
  # visitor's language.

  # The guides' brand marks in one table: the file, the file's own pixel size
  # so the browser reserves the box before the image arrives, and the optical
  # multiplier that brings every mark to the same visual height. Height here is
  # optical, not the bounding box: a solid all-caps wordmark reads heavier than
  # a lowercase one drawn to the same box, so it takes a smaller box to sit at
  # the same weight beside its neighbours. A file missing from the table fails
  # loudly rather than rendering an unsized mark.
  @brands %{
    "allegro" => %{name: "Allegro", w: 145, h: 50, optical: 0.99},
    "allegro-lokalnie" => %{name: "Allegro Lokalnie", w: 1004, h: 134, optical: 0.95},
    "cardmarket" => %{name: "Cardmarket", w: 2805, h: 395, optical: 0.95},
    "vinted" => %{name: "Vinted", w: 83, h: 27, optical: 0.95},
    "olx" => %{name: "OLX", w: 207, h: 119, optical: 0.95},
    "facebook" => %{name: "Facebook", w: 2938, h: 427, optical: 0.95},
    "cgc" => %{name: "CGC", w: 130, h: 28, optical: 0.95},
    "psa" => %{name: "PSA", w: 405, h: 152, optical: 0.976},
    "pca" => %{name: "PCA", w: 253, h: 81, optical: 1.75}
  }

  attr :src, :string, required: true, doc: "the mark's file under /images/brands"
  attr :size, :atom, default: :row, values: [:row, :head, :panel]

  attr :decorative, :boolean,
    default: false,
    doc: "true where the words beside it already name the brand"

  attr :label, :string,
    default: nil,
    doc: "the words the mark stands for, when they are longer than the brand's own name"

  @doc """
  A brand's own mark, drawn straight on whatever it lands on: no plate, no
  border, no tint of ours. The size is one of the kit's three optical heights,
  a list row, a section head or the money path's panel, and the mark's own
  width and height ride on the `img` so the row does not jump while it loads.
  Its `alt` is the brand's name unless the words beside it already say it.
  """
  def brand_mark(assigns) do
    brand = assigns.src |> Path.basename() |> Path.rootname()
    spec = Map.fetch!(@brands, brand)

    assigns =
      assign(assigns,
        brand: brand,
        name: spec.name,
        w: spec.w,
        h: spec.h,
        optical: spec.optical
      )

    ~H"""
    <img
      class={["article-brand", "article-brand-" <> Atom.to_string(@size), "article-brand-" <> @brand]}
      style={"--brand-optical: #{@optical}"}
      src={@src}
      alt={if @decorative, do: "", else: @label || @name}
      width={@w}
      height={@h}
      loading="lazy"
      decoding="async"
    />
    """
  end

  @doc """
  The brand a mark's file belongs to, or nil for a file that is not one: a list
  row whose name repeats it does not print that name a second time.
  """
  def brand_name(src) do
    case Map.fetch(@brands, src |> Path.basename() |> Path.rootname()) do
      {:ok, spec} -> spec.name
      :error -> nil
    end
  end

  attr :read, :map,
    required: true,
    doc: "the article read for the page (`TcgCheapWeb.Article.read/2`)"

  def article_body(assigns) do
    ~H"""
    <div :if={@read.intro != []} class="expensive-section expensive-column expensive-prose">
      <.article_block :for={block <- @read.intro} block={block} sections={@read.sections} />
    </div>
    <section
      :for={section <- @read.sections}
      id={section.id}
      class="expensive-section expensive-column expensive-prose"
    >
      <h2>
        <%!-- The heading's own words already name the brand, so the mark is
        decoration here and keeps an empty `alt`. --%>
        <.brand_mark :if={section.logo} src={section.logo.src} size={:head} decorative />
        {inline(section.title)}
      </h2>
      <.article_block
        :for={block <- section.blocks}
        block={block}
        sections={@read.sections}
      />
    </section>
    """
  end

  attr :block, :any, required: true
  attr :sections, :list, default: [], doc: "the read's sections, for the contents block"

  def article_block(%{block: {:lead, text}} = assigns) do
    assigns = assign(assigns, text: text)

    ~H"""
    <p class="expensive-lead">{inline(@text)}</p>
    """
  end

  # The contents block is the only one that needs the rest of the page: it is
  # the list of every section's heading and anchor.
  def article_block(%{block: {:toc, label}} = assigns) do
    assigns = assign(assigns, label: label)

    ~H|<.article_toc label={@label} sections={@sections} />|
  end

  def article_block(%{block: {:p, text}} = assigns) do
    assigns = assign(assigns, text: text)
    ~H|<p>{inline(@text)}</p>|
  end

  def article_block(%{block: {:list, items}} = assigns) do
    assigns = assign(assigns, items: items)

    ~H"""
    <ul>
      <li :for={item <- @items}>{inline(item)}</li>
    </ul>
    """
  end

  def article_block(%{block: {:table, header, rows}} = assigns) do
    assigns = assign(assigns, header: header, rows: rows)

    ~H"""
    <div class={[
      "article-table",
      length(@header) >= 4 && "article-table-stacked"
    ]}>
      <table class="pull-rates">
        <thead>
          <tr>
            <th :for={cell <- @header} scope="col">{inline(cell)}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @rows}>
            <td :for={{cell, label} <- Enum.zip(row, @header)} data-label={label}>
              {inline(cell)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  def article_block(%{block: {:table, header, rows, :figures}} = assigns) do
    assigns = assign(assigns, header: header, rows: rows)

    ~H"""
    <div class="article-table article-table-stacked article-table-figures">
      <table class="pull-rates">
        <thead>
          <tr>
            <th :for={cell <- @header} scope="col">{inline(cell)}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @rows}>
            <td :for={{cell, label} <- Enum.zip(row, @header)} data-label={label}>
              {inline(cell)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  # A table of sentences rather than figures: its last column wraps where the
  # others end, and on a phone each row becomes one block whose cells carry
  # their column's name on the same line, because a sentence needs the width.
  def article_block(%{block: {:table, header, rows, :prose}} = assigns) do
    assigns = assign(assigns, header: header, rows: rows)

    ~H"""
    <div class="article-table article-table-stacked article-table-prose">
      <table class="pull-rates">
        <thead>
          <tr>
            <th :for={cell <- @header} scope="col">{inline(cell)}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @rows}>
            <td :for={{cell, label} <- Enum.zip(row, @header)} data-label={label}>
              {inline(cell)}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  def article_block(%{block: {:note, text}} = assigns) do
    assigns = assign(assigns, text: text)
    ~H|<p class="table-note">{inline(@text)}</p>|
  end

  def article_block(%{block: {:caption, text}} = assigns) do
    assigns = assign(assigns, text: text)
    ~H|<p class="article-bars-caption">{inline(@text)}</p>|
  end

  def article_block(%{block: {:sources, sources}} = assigns) do
    assigns = assign(assigns, sources: sources, summary: nil)

    ~H|<.sources_list sources={@sources} summary={@summary} />|
  end

  def article_block(%{block: {:sources, sources, opts}} = assigns) do
    assigns = assign(assigns, sources: sources, summary: opts[:summary])

    ~H|<.sources_list sources={@sources} summary={@summary} />|
  end

  def article_block(%{block: {:intro, intro}} = assigns) do
    assigns = assign(assigns, intro: intro)

    ~H|<.article_intro lead={@intro.lead} chips={@intro.chips} opening={Map.get(@intro, :opening, [])} />|
  end

  def article_block(%{block: {:details, summary, blocks}} = assigns) do
    assigns = assign(assigns, summary: summary, blocks: blocks)

    ~H"""
    <details class="article-details">
      <summary>{inline(@summary)}</summary>
      <.article_block :for={block <- @blocks} block={block} />
    </details>
    """
  end

  def article_block(%{block: {:chips, rows}} = assigns) do
    assigns = assign(assigns, rows: rows)
    ~H|<.chips rows={@rows} />|
  end

  def article_block(%{block: {:products, rows}} = assigns) do
    assigns = assign(assigns, rows: rows)
    ~H|<.product_tiles rows={@rows} />|
  end

  def article_block(%{block: {:cards, rows}} = assigns) do
    assigns = assign(assigns, rows: rows)
    ~H|<.card_tiles rows={@rows} />|
  end

  def article_block(%{block: {:card_mosaic, mosaic}} = assigns) do
    assigns = assign(assigns, mosaic: mosaic)
    ~H|<.card_mosaic mosaic={@mosaic} />|
  end

  def article_block(%{block: {:slab_gallery, gallery}} = assigns) do
    assigns = assign(assigns, gallery: gallery)
    ~H|<.slab_gallery gallery={@gallery} />|
  end

  def article_block(%{block: {:bars, rows}} = assigns) do
    assigns = assign(assigns, rows: rows)
    ~H|<.bars rows={@rows} />|
  end

  def article_block(%{block: {:shops, rows}} = assigns) do
    assigns = assign(assigns, rows: rows, more: nil)
    ~H|<.shop_rows rows={@rows} more={@more} />|
  end

  def article_block(%{block: {:shops, rows, opts}} = assigns) do
    assigns = assign(assigns, rows: rows, more: opts[:more])
    ~H|<.shop_rows rows={@rows} more={@more} />|
  end

  def article_block(%{block: {:compare_list, list}} = assigns) do
    assigns = assign(assigns, list: list)
    ~H|<.compare_list list={@list} />|
  end

  def article_block(%{block: {:marks, marks}} = assigns) do
    assigns = assign(assigns, marks: marks)
    ~H|<.marks marks={@marks} />|
  end

  def article_block(%{block: {:scale_rows, rows}} = assigns) do
    assigns = assign(assigns, rows: rows)
    ~H|<.scale_rows rows={@rows} />|
  end

  def article_block(%{block: {:basket, basket}} = assigns) do
    assigns = assign(assigns, basket: basket)
    ~H|<.basket basket={@basket} />|
  end

  # The three safe gifts, one tile a budget: the photos of what it buys, the
  # contents in a child's words, one sentence on why it cannot disappoint and
  # the total with the shop it comes from. A budget with nothing in stock is
  # one sentence.
  def article_block(%{block: {:gifts, gifts}} = assigns) do
    assigns = assign(assigns, gifts: gifts)

    ~H"""
    <div class="article-gifts">
      <section :for={gift <- @gifts} class="article-gift">
        <h3 class="article-gift-budget">{inline(gift.label)}</h3>
        <%= if gift[:empty] do %>
          <p class="article-gift-empty">{inline(gift.empty)}</p>
        <% else %>
          <div class="article-gift-photos">
            <a :for={item <- gift.items} href={item.path} class="article-gift-photo">
              <.product_image
                small_photo={item.image}
                photo={item[:photo] || item.image}
                page_photo={item[:page_photo]}
                blur={item[:placeholder]}
                kind={item[:kind]}
                sizes="(max-width: 47.99rem) 100vw, 14rem"
                alt=""
                class="boosters-shelf-image"
              />
            </a>
          </div>
          <p class="article-gift-what">{inline(gift.what)}</p>
          <p class="article-gift-why">{inline(gift.safety)}</p>
          <p class="article-gift-total">{gift.total}</p>
        <% end %>
      </section>
    </div>
    """
  end

  def article_block(%{block: {:kind, kind}} = assigns) do
    assigns = assign(assigns, kind: kind)
    ~H|<.kind kind={@kind} />|
  end

  def article_block(%{block: {:diagram, drawing}} = assigns) do
    assigns = assign(assigns, drawing: drawing)
    ~H|<.diagram drawing={@drawing} />|
  end

  def article_block(%{block: {:timeline, timeline}} = assigns) do
    assigns = assign(assigns, timeline: timeline)
    ~H|<.timeline timeline={@timeline} />|
  end

  def article_block(%{block: {:deadlines, deadlines}} = assigns) do
    assigns = assign(assigns, deadlines: deadlines)
    ~H|<.deadlines deadlines={@deadlines} />|
  end

  def article_block(%{block: {:compare, compare}} = assigns) do
    assigns = assign(assigns, compare: compare)
    ~H|<.compare compare={@compare} />|
  end

  def article_block(%{block: {:steps, steps}} = assigns) do
    assigns = assign(assigns, steps: steps)
    ~H|<.steps steps={@steps} />|
  end

  def article_block(%{block: {:photos, photos}} = assigns) do
    assigns = assign(assigns, photos: photos)
    ~H|<.photos photos={@photos} />|
  end

  def article_block(%{block: {:flow, flow}} = assigns) do
    assigns = assign(assigns, flow: flow)
    ~H|<.flow flow={@flow} />|
  end

  def article_block(%{block: {:cases, cases}} = assigns) do
    assigns = assign(assigns, cases: cases)
    ~H|<.cases cases={@cases} />|
  end

  def article_block(%{block: {:spread, spread}} = assigns) do
    assigns = assign(assigns, spread: spread)
    ~H|<.spread spread={@spread} />|
  end

  def article_block(%{block: {:tally, tally}} = assigns) do
    assigns = assign(assigns, tally: tally)
    ~H|<.tally tally={@tally} />|
  end

  attr :rows, :list, required: true

  @doc """
  The Polish guides' answer row (\`.expensive-stats\`) as an article block:
  each chip a label, a big figure, and a caption that says what the figure is
  of. Nothing renders for no chips.
  """
  def chips(assigns) do
    ~H"""
    <ul
      :if={@rows != []}
      class={["expensive-stats", "article-chips", "article-chips-#{min(length(@rows), 5)}"]}
    >
      <li :for={chip <- @rows} class="expensive-stat">
        <p class="expensive-stat-label">{inline(chip.label)}</p>
        <p class="expensive-stat-value">{inline(chip.value)}</p>
        <p :if={chip[:caption] || chip[:detail]} class="expensive-stat-caption">
          {inline(chip[:caption] || "")}<span :if={chip[:detail]}>{inline(chip.detail)}</span>
        </p>
      </li>
    </ul>
    """
  end

  attr :lead, :string, required: true
  attr :chips, :list, default: []

  attr :opening, :list,
    default: [],
    doc: "the page's opening figure and its caption, shown under the lead"

  @doc """
  The title's answer, its opening figure and its figure row together: on a
  phone the lead, then the opening figure, then the chips; on a wide screen the
  chips sit beside the lead and the figure below both, so the reader meets the
  picture before the small figures that summarise it.
  """
  def article_intro(assigns) do
    ~H"""
    <div class={["article-intro", @chips != [] && "article-intro-with-chips"]}>
      <p class="expensive-lead">{inline(@lead)}</p>
      <div :if={@opening != []} class="article-intro-opening">
        <.article_block :for={block <- @opening} block={block} />
      </div>
      <.chips :if={@chips != []} rows={@chips} />
    </div>
    """
  end

  attr :rows, :list, required: true

  @doc """
  Product tiles on the home page's shelf: the packaging photo (the site's
  placeholder when a product has none), the name, the price, and the line that
  says the price's basis and the shop. Nothing renders for no products; a
  single one renders as one tile, as the Markdown page lists it.
  """
  def product_tiles(assigns) do
    ~H"""
    <ul
      :if={@rows != []}
      class={["boosters-shelf", "article-products", "article-products-#{min(length(@rows), 4)}"]}
    >
      <li :for={row <- @rows}>
        <a href={row.path} class="boosters-shelf-item">
          <.product_image
            small_photo={row.image}
            photo={row.image}
            blur={row[:placeholder]}
            kind={row[:kind]}
            sizes="(max-width: 42rem) 40vw, 12rem"
            alt=""
            class="boosters-shelf-image"
          />
          <span class="boosters-shelf-name">{row.name}</span>
          <strong>{row.price}</strong>
          <span :if={row[:note]} class="shops-meta">{row.note}</span>
        </a>
      </li>
    </ul>
    """
  end

  attr :rows, :list, required: true

  @doc """
  Card tiles as the card lists draw a card: the picture (the lists' own
  placeholder when none is mirrored), the name, the set and number, the shop's
  price with the shop it is from, and the Cardmarket trend under its mark.
  Nothing renders for no cards; a ranking of one card renders as one tile, as
  the Markdown page lists it.
  """
  def card_tiles(assigns) do
    ~H"""
    <ul
      :if={@rows != []}
      class={[
        "expensive-tiles",
        "article-cards",
        length(@rows) in 1..3 && "article-cards-#{length(@rows)}"
      ]}
    >
      <li :for={row <- @rows}>
        <a href={row.path} class="expensive-tile">
          <img
            :if={row[:image]}
            src={row.image}
            alt={row.name}
            loading="lazy"
            width="245"
            height="342"
          />
          <span
            :if={!row[:image]}
            class="expensive-tile-card"
            role={row[:photo_missing] && "img"}
            aria-hidden={!row[:photo_missing]}
            aria-label={row[:photo_missing]}
          >
            <svg class="article-card-fallback" viewBox="0 0 100 140" aria-hidden="true">
              <rect x="10" y="5" width="80" height="130" rx="4" />
              <rect x="20" y="22" width="60" height="50" />
              <path d="M20 90h60M20 103h45M20 116h30" />
            </svg>
            <span :if={row[:photo_missing]} class="expensive-tile-card-label">
              {row[:photo_missing]}
            </span>
          </span>
          <span class="expensive-tile-name">{row.name}</span>
          <span :if={row[:meta]} class="expensive-tile-meta">{row.meta}</span>
          <strong class="expensive-tile-value">{row.price}</strong>
          <span :if={row[:note]} class="expensive-stock">{row.note}</span>
        </a>
      </li>
    </ul>
    """
  end

  attr :mosaic, :map, required: true

  @doc """
  The page's opening picture where no photograph is free to use: the cards
  themselves, two fanned rows of six across the column and two rows of four on
  a phone, each drawn no wider than the catalogue's own image. No price stands
  on them — the tile row keeps the prices — and the one line under them says
  what they are and how many the read held. The rules live with the component
  because the row is this page's own; the guide's shared sheet keeps the rest.
  """
  def card_mosaic(assigns) do
    ~H"""
    <figure :if={@mosaic.cards != []} class="article-card-mosaic">
      <style phx-no-curly-interpolation>
        .article-card-mosaic { margin: 1.5rem 0; max-inline-size: 64rem; }
        .article-card-mosaic-cards { display: grid; gap: .5rem .25rem; grid-template-columns: repeat(6, minmax(0, 1fr)); padding-inline-start: 1.75rem; }
        .article-card-mosaic-cards img { aspect-ratio: 5 / 7; border-radius: .2rem; box-shadow: 0 .15rem .4rem rgba(0, 0, 0, .35); display: block; inline-size: 100%; margin-inline-start: -1.75rem; object-fit: cover; }
        .article-card-mosaic figcaption { color: var(--muted-ink); font-size: .9375rem; line-height: 1.45; margin-block-start: .6rem; }
        @media (max-width: 47.99rem) {
          .article-card-mosaic-cards { gap: .4rem .2rem; grid-template-columns: repeat(4, minmax(0, 1fr)); padding-inline-start: 1.25rem; }
          .article-card-mosaic-cards img { margin-inline-start: -1.25rem; }
          .article-card-mosaic-cards img:nth-child(n + 9) { display: none; }
        }
      </style>
      <div class="article-card-mosaic-cards">
        <img
          :for={card <- @mosaic.cards}
          src={card.src}
          alt={card[:alt]}
          width="245"
          height="342"
          loading="eager"
          fetchpriority="high"
          decoding="async"
        />
      </div>
      <figcaption>{inline(@mosaic.caption)}</figcaption>
    </figure>
    """
  end

  attr :gallery, :map, required: true

  @doc """
  Real slabs side by side, one figure each so every caption stands under its
  own photograph: four columns at a desk, two on a phone, and no column wider
  than the shop's picture, so nothing is enlarged. Each caption names the card,
  its grade and the shop, with the price only of an offer in stock today; with
  none in stock the pictures stay and one line under them says so.
  """
  def slab_gallery(assigns) do
    ~H"""
    <div :if={@gallery.items != []} class="article-slab-gallery">
      <style phx-no-curly-interpolation>
        .article-slab-gallery { margin: 1.5rem 0; max-inline-size: 64rem; }
        .article-slab-gallery-grid { display: grid; gap: 1rem .75rem; grid-template-columns: repeat(2, minmax(0, 1fr)); }
        .article-slab-gallery figure { margin: 0; }
        .article-slab-gallery img { block-size: auto; border: 1px solid var(--rule); display: block; inline-size: 100%; }
        .article-slab-gallery figcaption { color: var(--muted-ink); font-size: .875rem; line-height: 1.4; margin-block-start: .4rem; }
        .article-slab-gallery-note { color: var(--muted-ink); font-size: .9375rem; line-height: 1.45; margin-block-start: .75rem; }
        @media (min-width: 48rem) {
          .article-slab-gallery-grid { grid-template-columns: repeat(4, minmax(0, 1fr)); }
        }
      </style>
      <div class="article-slab-gallery-grid">
        <figure :for={item <- @gallery.items}>
          <img src={item.src} alt={item.alt} loading="lazy" decoding="async" />
          <figcaption>{inline(item.caption)}</figcaption>
        </figure>
      </div>
      <p :if={@gallery[:note]} class="article-slab-gallery-note">{inline(@gallery[:note])}</p>
    </div>
    """
  end

  attr :rows, :list, required: true

  @doc """
  One bar a row, as the booster guide's per-set chart: the linked label with
  its note, the bar in ink and the value at its end. Nothing renders for no
  rows.
  """
  def bars(assigns) do
    ~H"""
    <ul :if={@rows != []} class="boosters-sets article-bars">
      <li :for={row <- @rows}>
        <span class="boosters-set-name">
          <strong>
            <a :if={row[:path]} href={row.path} class="article-bar-link">{row.label}</a>
            <span :if={!row[:path]}>{row.label}</span>
          </strong>
          <time :if={row[:note]}>{row.note}</time>
        </span>
        <span class="boosters-set-price">
          <span
            :if={bar_drawn?(row)}
            class="boosters-set-bar"
            style={"--share: #{bar_share(row)}"}
          ></span>
          <strong :if={row[:value]}>{row.value}</strong>
        </span>
      </li>
    </ul>
    """
  end

  # A row with a figure draws its bar: a missing share is the shortest the CSS
  # draws. An empty band keeps its label on the axis but draws nothing, even
  # with a share: the CSS gives a bar at least 2 px, which would show a count
  # the band does not have.
  defp bar_drawn?(row) do
    row[:value] != nil and (not is_number(row[:share]) or row[:share] > 0)
  end

  # A bar's share of the track, 0 to 1: a missing or unusable share is the
  # shortest the CSS draws, never a bar past its track.
  defp bar_share(row) do
    case row[:share] do
      share when is_number(share) -> share |> max(0) |> min(1) |> to_string()
      _none -> "0"
    end
  end

  attr :sources, :list, required: true
  attr :summary, :string, default: nil

  @doc """
  The pages a claim came from. With a `summary` the list sits behind a
  disclosure that names it, closed on a phone and open on a wide screen where
  the browser supports `::details-content`; without one it stays the plain
  list every other article keeps.
  """
  def sources_list(assigns) do
    ~H"""
    <ul :if={@summary == nil} class="article-sources">
      <li :for={{label, url} <- @sources}>
        <a :if={ArticleText.safe_url?(url)} href={url}>{label}</a>
        <span :if={!ArticleText.safe_url?(url)}>{label}</span>
      </li>
    </ul>
    <details :if={@summary && @sources != []} class="article-sources-details">
      <summary>{@summary}</summary>
      <ul class="article-sources">
        <li :for={{label, url} <- @sources}>
          <a :if={ArticleText.safe_url?(url)} href={url}>{label}</a>
          <span :if={!ArticleText.safe_url?(url)}>{label}</span>
        </li>
      </ul>
    </details>
    """
  end

  attr :rows, :list, required: true

  attr :more, :string,
    default: nil,
    doc: "the disclosure's summary, with %{count} for the shops it hides"

  @doc """
  Shop rows on the offers' grid: the shop's logo (its name alone when it has
  no logo file), its name, what it has in stock and its delivery, the delivery
  figure where one is known, and the link out. Nothing renders for no shops.
  More than five shops show five, and the rest sit behind a disclosure whose
  summary names how many are hidden; `more` is that summary's wording, with
  %{count} for the number.
  """
  def shop_rows(assigns) do
    {shown, rest} =
      if assigns[:more], do: Enum.split(assigns.rows, 5), else: {assigns.rows, []}

    assigns = assign(assigns, shown: shown, rest: rest)

    ~H"""
    <ul :if={@shown != []} class="offer-list article-shops">
      <.shop_row :for={row <- @shown} row={row} />
    </ul>
    <details :if={@rest != []} class="article-shops-more">
      <summary>{String.replace(@more, "%{count}", Integer.to_string(length(@rest)))}</summary>
      <ul class="offer-list article-shops">
        <.shop_row :for={row <- @rest} row={row} />
      </ul>
    </details>
    """
  end

  attr :row, :map, required: true

  defp shop_row(assigns) do
    ~H"""
    <li class="offer">
      <.shop_logo shop={@row.key} />
      <div class="offer-shop">
        <strong>{inline(@row.name)}</strong>
        <span :if={@row[:note]} class="offer-delivery">{inline(@row.note)}</span>
      </div>
      <p
        :if={@row[:delivery]}
        class={["offer-price", @row[:delivery_known?] == false && "offer-price-unknown"]}
      >
        <strong :if={@row[:delivery_known?] != false}>{inline(@row.delivery)}</strong>
        <span :if={@row[:delivery_known?] != false}>{gettext("Dostawa")}</span>
        <span :if={@row[:delivery_known?] == false}>{inline(@row.delivery)}</span>
      </p>
      <a href={@row.url} class="offer-link" rel="noopener">{gettext("Do sklepu")}</a>
    </li>
    """
  end

  attr :list, :map, required: true

  # A wordmark already says the brand's name: printing that name again beside
  # it would set the same word twice on one line. The name stays in the mark's
  # `alt` and in the row data, so the .md twin still reads it.
  defp repeats_name?(row) do
    case row[:logo] do
      src when is_binary(src) -> brand_name(src) == row.name
      _ -> false
    end
  end

  # A row may name the place after the firm the mark belongs to, as
  # "PCA · Paryż": the mark already says "PCA", so the row prints "Paryż". The
  # split only applies when the mark really is that firm's, or when the row has
  # no mark and sets its name in the mark's place.
  defp name_parts(row) do
    case row[:name] do
      name when is_binary(name) -> name_parts(row, name)
      _ -> {nil, nil}
    end
  end

  defp name_parts(row, name) do
    with [mark, place] <- String.split(name, " · ", parts: 2),
         true <- row[:name_as_mark] || (is_binary(row[:logo]) && brand_name(row.logo) == mark) do
      {mark, place}
    else
      _ -> {nil, name}
    end
  end

  # The word a markless firm sets in the mark's place: the firm alone, not the
  # place beside it.
  defp mark_word(row) do
    case name_parts(row) do
      {mark, _place} when is_binary(mark) -> mark
      {nil, name} -> if row[:name_as_mark], do: name
    end
  end

  # The words the row prints beside its mark: the place alone when the mark
  # already names the firm, and nothing when the mark repeats the whole name.
  defp place_name(row) do
    case name_parts(row) do
      {nil, name} -> if row[:name_as_mark] || repeats_name?(row), do: nil, else: name
      {_mark, place} -> place
    end
  end

  # A list whose marks only begin the row name puts them in one fixed-width
  # slot, so every place starts at the same x down the column.
  defp mark_slot?(row),
    do: row[:name_as_mark] || match?({mark, _} when is_binary(mark), name_parts(row))

  @doc """
  The compact comparison list: one row per place, platform or firm, a mark at
  the row head, its name, the key fact in bold ink, one muted line and the
  row's optional 2 to 3 short cells (columns of at most six words each). A row
  with a `url` links its name out. A row of a named company takes the brand's
  own mark (`logo`) straight on the row's surface; a generic place keeps its
  glyph. A named company with no mark to show sets its name in the mark's place
  instead of borrowing a glyph that is not its own (`name_as_mark`). A mark
  already spells the firm, so a row named "PCA · Paryż" prints only "Paryż" and
  keeps the full name in the mark's `alt`; the marks then share one fixed-width
  slot so the place starts at the same x in every row. A row with no mark at all
  keeps its whole name. On a phone each row is a stack with the cells as a
  labelled grid; from 48rem the same rows are a real table.
  """
  def compare_list(assigns) do
    rows = assigns.list.rows

    # One glyph repeated down every row tells the reader nothing: the mark
    # column appears when the rows differ in kind or any row is a named
    # company with its own logo.
    logos? = Enum.any?(rows, & &1[:logo])
    icons = rows |> Enum.map(& &1[:icon]) |> Enum.uniq()
    names? = Enum.any?(rows, & &1[:name_as_mark])

    assigns =
      assign(assigns,
        rows: rows,
        show_mark?: logos? or names? or length(icons) > 1,
        mark_slot?: Enum.any?(rows, &mark_slot?/1)
      )

    ~H"""
    <table :if={@list.rows != []} class="article-compare-list">
      <thead>
        <tr>
          <td></td>
          <th :for={column <- @list[:columns] || []} scope="col">{inline(column)}</th>
        </tr>
      </thead>
      <tbody>
        <tr :for={row <- @rows}>
          <th scope="row">
            <span class="article-compare-list-head">
              <span
                :if={@mark_slot? and (row[:logo] || row[:name_as_mark])}
                class="article-compare-list-mark"
              >
                <.brand_mark :if={row[:logo]} src={row.logo} size={:row} label={row.name} />
                <span :if={row[:name_as_mark]} class="article-compare-list-mark-name">
                  {inline(mark_word(row))}
                </span>
              </span>
              <.brand_mark
                :if={!@mark_slot? and row[:logo]}
                src={row.logo}
                size={:row}
                label={row.name}
              />
              <.place_icon :if={!row[:logo] and @show_mark? and row[:icon]} icon={row[:icon]} />
              <span :if={place_name(row)} class="article-compare-list-name">
                <a :if={row[:url]} href={row.url} rel="noopener">{inline(place_name(row))}</a>
                <span :if={!row[:url]}>{inline(place_name(row))}</span>
              </span>
            </span>
            <strong :if={row[:key]} class="article-compare-list-key">{inline(row.key)}</strong>
            <span :if={row[:line]} class="article-compare-list-line">{inline(row.line)}</span>
            <span :if={row[:fact]} class="article-compare-list-fact">{inline(row.fact)}</span>
          </th>
          <td :for={{cell, index} <- Enum.with_index(row[:cells] || [])}>
            <span class="article-compare-list-cell-label">
              {Enum.at(@list[:columns] || [], index)}
            </span>
            <span class="article-compare-list-cell-text">{inline(cell)}</span>
          </td>
        </tr>
      </tbody>
    </table>
    """
  end

  attr :label, :string, required: true
  attr :sections, :list, required: true

  @doc """
  The page's contents: every section's heading as an anchor link. On a phone it
  is one closed disclosure a thumb opens; on a desk the same list stands open
  in two columns, so a long guide shows what it holds before its first section.
  The block renders nothing when the page has no sections.
  """
  def article_toc(assigns) do
    ~H"""
    <nav :if={@sections != []} class="article-toc" aria-label={@label}>
      <details class="article-toc-phone">
        <summary>{@label}</summary>
        <ol class="article-toc-list">
          <li :for={section <- @sections}>
            <a href={"#" <> section.id}>{inline(section.title)}</a>
          </li>
        </ol>
      </details>
      <div class="article-toc-desk">
        <p class="article-toc-title">{@label}</p>
        <ol class="article-toc-list">
          <li :for={section <- @sections}>
            <a href={"#" <> section.id}>{inline(section.title)}</a>
          </li>
        </ol>
      </div>
    </nav>
    """
  end

  attr :icon, :atom, default: nil

  @doc false
  # The filled mark at a comparison row's head: one solid shape per kind of
  # place, so the eye finds a row before it reads its name.
  def place_icon(assigns) do
    ~H"""
    <svg
      class="article-compare-list-icon"
      viewBox="0 0 24 24"
      aria-hidden="true"
      focusable="false"
      fill="currentColor"
    >
      <%= case @icon do %>
        <% :shop -> %>
          <path d="M2 8h20l-1.7-4.4H3.7z" />
          <path d="M4 9.5h16V21H4z" />
          <rect x="10" y="14" width="4" height="7" fill="var(--paper)" />
        <% :marketplace -> %>
          <path d="M4.5 8h15L18 21H6z" />
          <path d="M8.5 9V6.5a3.5 3.5 0 0 1 7 0V9" fill="none" stroke="currentColor" stroke-width="2" />
        <% :auction -> %>
          <path d="M13.6 3 21 10.4l-3.2 3.2L10.4 6.2z" />
          <path d="M10.8 11.2 3 19l2 2 7.8-7.8z" />
          <path d="M3 21.5h9v1.5H3z" />
        <% :chain -> %>
          <path d="M4 3h10l6 5v13H4z" />
          <rect x="7" y="11" width="10" height="2" fill="var(--paper)" />
          <rect x="7" y="15" width="7" height="2" fill="var(--paper)" />
          <circle cx="12" cy="7" r="2.2" fill="var(--paper)" />
        <% :league -> %>
          <path d="M3 4h18v4H3z" />
          <path d="M3 10h11v4H3z" />
          <path d="M3 16h8v4H3z" />
        <% :abroad -> %>
          <path d="M2 9h13v12H2z" />
          <path d="M2 9l2.5-4h8L15 9" />
          <path d="M15 15h7M19 11l4 4-4 4" />
        <% :local -> %>
          <path d="M12 2a7.5 7.5 0 0 1 7.5 7.5c0 5.5-7.5 12.5-7.5 12.5S4.5 15 4.5 9.5A7.5 7.5 0 0 1 12 2z" />
          <circle cx="12" cy="9.5" r="2.6" fill="var(--paper)" />
        <% :forum -> %>
          <path d="M2 4h13v9H7l-5 4z" />
          <path d="M9 15h13v6l-3-2H9z" />
        <% :desk -> %>
          <path d="M2 10h20v3H2z" />
          <path d="M4 13h3v8H4zM17 13h3v8h-3z" />
          <circle cx="12" cy="5.5" r="3.5" />
        <% :firm -> %>
          <path d="M6 2h12v16H6z" />
          <path d="M9 18h6l-1 4h-4z" />
          <rect x="8.5" y="5" width="7" height="2" fill="var(--paper)" />
          <rect x="8.5" y="9" width="7" height="5" fill="var(--paper)" />
          <rect x="8.5" y="16" width="5" height="1.6" fill="var(--paper)" />
        <% _ -> %>
          <circle cx="12" cy="9" r="6" />
          <path d="M5 19h14v2H5z" />
      <% end %>
    </svg>
    """
  end

  attr :kind, :map, required: true

  @doc """
  One product kind as the booster guide's "what is in each box": the photo on
  the left (the site's placeholder when there is none), the name and a short
  text on the right.
  """
  def kind(assigns) do
    ~H"""
    <div class="boosters-type article-kind">
      <div class="boosters-type-head">
        <div class="boosters-type-photo">
          <.product_image
            small_photo={@kind[:image]}
            photo={@kind[:photo] || @kind[:image]}
            page_photo={@kind[:page_photo]}
            blur={@kind[:placeholder]}
            kind={@kind[:kind]}
            sizes="(max-width: 36rem) 40vw, 12rem"
            alt=""
            class="boosters-type-image"
          />
          <p :if={@kind[:product]} class="article-kind-product">
            <a :if={@kind[:path]} href={@kind.path}>{@kind.product}</a>
            <span :if={!@kind[:path]}>{@kind.product}</span>
          </p>
        </div>
        <h3 class="article-kind-title">{@kind.name}</h3>
        <div class="boosters-type-body">
          <p :for={text <- @kind.text}>{inline(text)}</p>
          <p :if={@kind[:price]} class="article-kind-price">
            <strong>{inline(@kind.price)}</strong>
            <a :if={@kind[:path]} href={@kind.path}>{@kind.product}</a>
            <span :if={!@kind[:path]}>{@kind.product}</span>
            <span :if={@kind[:note]} class="shops-meta">{inline(@kind[:note])}</span>
          </p>
        </div>
      </div>
    </div>
    """
  end

  attr :drawing, :map, required: true

  @doc """
  A schematic drawing with numbered callouts: the drawing itself (a slab or a
  card with its checkpoints) carries only the numbers, and the legend beside
  it names each in order. The drawing's `description` is its text alternative
  for a screen reader; the legend is readable text, so the statements survive
  without the shapes.
  """
  # Kinds drawn before the legend followed their numbers keep the numbered
  # legend they have always printed.
  @numbered_without_marks [:booster]

  def diagram(assigns) do
    assigns = assign(assigns, numbered?: diagram_numbered?(assigns.drawing))

    ~H"""
    <figure
      class={["article-figure", "article-diagram", "article-diagram-#{@drawing.kind}"]}
      aria-label={@drawing.title}
    >
      <.drawing
        kind={@drawing.kind}
        description={@drawing.description}
        count={length(@drawing.callouts)}
        marks={Map.get(@drawing, :marks)}
        labels={Map.get(@drawing, :labels)}
        stamp={Map.get(@drawing, :stamp, false)}
      />
      <ol class={"article-legend" <> if(@numbered?, do: "", else: " article-legend-plain")}>
        <li :for={callout <- @drawing.callouts}>{inline(callout)}</li>
      </ol>
    </figure>
    """
  end

  # The legend is numbered only when the drawing carries the same numbers:
  # `drawing/1` puts a mark beside every point it can name. A kind with no
  # marks gets a plain list, so its legend does not point at nothing.
  defp diagram_numbered?(%{kind: kind, callouts: callouts} = drawing) do
    marks = Map.get(drawing, :marks) || drawing_marks(kind, length(callouts))
    Map.get(drawing, :numbered, marks != [] or kind in @numbered_without_marks)
  end

  attr :kind, :atom, required: true
  attr :description, :string, required: true
  attr :count, :integer, default: 0
  attr :marks, :list, default: nil
  attr :labels, :list, default: nil

  # The first-edition stamp in the picture's lower left, drawn only for a page
  # that names the edition among its checkpoints.
  attr :stamp, :boolean, default: false

  @doc """
  The drawing itself, without its legend: a diagram block puts numbered
  callouts beside it, and a home-page cover draws the same schematic with no
  marks at all.
  """
  def drawing(assigns) do
    points = assigns.marks || drawing_marks(assigns.kind, assigns.count)
    assigns = assign(assigns, marks: numbered(points))

    ~H"""
    <svg
      class="article-drawing"
      viewBox={drawing_view(@kind)}
      role="img"
      aria-label={@description}
      focusable="false"
    >
      <%= if @kind == :slab do %>
        <defs>
          <clipPath id="article-slab-well">
            <rect x="74" y="98" width="152" height="236" rx="2" />
          </clipPath>
        </defs>
        <rect class="article-slab-case" x="60" y="12" width="180" height="336" rx="10" />
        <rect class="article-slab-seam" x="66" y="18" width="168" height="324" rx="6" />
        <rect class="article-slab-label" x="74" y="28" width="152" height="58" />
        <rect class="article-card-face-name" x="82" y="38" width="76" height="8" />
        <rect class="article-card-face-rule" x="82" y="52" width="60" height="4" />
        <rect class="article-card-face-rule" x="82" y="61" width="48" height="4" />
        <text class="article-slab-cert" x="82" y="78">0000 0000</text>
        <rect class="article-slab-grade" x="188" y="36" width="30" height="42" />
        <text class="article-slab-grade-text" x="203" y="57">10</text>
        <rect class="article-slab-qr" x="166" y="60" width="16" height="16" />
        <rect class="article-slab-qr-module" x="167" y="61" width="4" height="4" />
        <rect class="article-slab-qr-module" x="173" y="61" width="4" height="4" />
        <rect class="article-slab-qr-module" x="179" y="61" width="4" height="4" />
        <rect class="article-slab-qr-module" x="167" y="67" width="4" height="4" />
        <rect class="article-slab-qr-module" x="173" y="67" width="4" height="4" />
        <rect class="article-slab-qr-module" x="179" y="67" width="4" height="4" />
        <rect class="article-slab-well" x="74" y="98" width="152" height="236" />
        <g transform="translate(85 125) scale(.62)">
          <.card_face id={@kind} />
        </g>
        <g clip-path="url(#article-slab-well)">
          <path class="article-slab-sheen" d="M84 320 L216 110" />
          <path class="article-slab-sheen-thin" d="M100 330 L222 136" />
        </g>
      <% else %>
        <%= cond do %>
          <% @kind == :card_pair -> %>
            <%!-- Oryginał --%>
            <rect class="article-card-pair-edge" x="34" y="26" width="104" height="140" rx="8" />
            <rect class="article-card-face-paper" x="40" y="32" width="92" height="128" rx="4" />
            <text class="article-card-pair-letter" x="46" y="54">é</text>
            <path class="article-card-pair-word" d="M64 46h12M80 46h9M93 46h7" />
            <rect class="article-card-face-window" x="48" y="58" width="76" height="44" />
            <path class="article-card-face-landscape" d="M52 96 C68 86 92 98 120 88" />
            <rect class="article-card-face-strip" x="48" y="108" width="76" height="6" />
            <circle class="article-card-face-energy" cx="54" cy="122" r="4.5" />
            <circle class="article-card-face-energy" cx="67" cy="122" r="4.5" />
            <rect class="article-card-face-rule" x="78" y="119" width="44" height="3" />
            <rect class="article-card-face-rule" x="48" y="132" width="60" height="3" />
            <rect class="article-card-face-rule" x="48" y="139" width="48" height="3" />
            <rect class="article-card-face-set" x="120" y="138" width="8" height="8" />
            <%!-- Podejrzana --%>
            <rect class="article-card-pair-edge-thick" x="162" y="26" width="104" height="140" rx="8" />
            <rect class="article-card-face-paper" x="170" y="34" width="88" height="124" rx="4" />
            <text class="article-card-pair-letter" x="176" y="54">e</text>
            <path class="article-card-pair-word" d="M194 46h12M210 46h9M223 46h7" />
            <rect class="article-card-face-window" x="178" y="58" width="76" height="44" />
            <path class="article-card-face-landscape" d="M182 96 C198 86 222 98 250 88" />
            <rect class="article-card-face-strip" x="178" y="108" width="76" height="6" />
            <circle class="article-card-pair-energy-large" cx="188" cy="124" r="11" />
            <circle class="article-card-face-energy" cx="210" cy="124" r="4.5" />
            <rect class="article-card-face-rule" x="226" y="120" width="28" height="3" />
            <rect class="article-card-face-rule" x="178" y="136" width="60" height="3" />
            <rect class="article-card-face-rule" x="178" y="143" width="48" height="3" />
          <% @kind == :card_pair_stacked -> %>
            <%!-- The same pair one above the other, labelled and wide enough to
            read the accent and the energy symbol on a phone. --%>
            <g class="article-card-pair-stacked">
              <g :if={@labels}>
                <text class="article-card-pair-label" x="150" y="20">{Enum.at(@labels, 0)}</text>
                <text class="article-card-pair-label" x="150" y="272">{Enum.at(@labels, 1)}</text>
              </g>
              <rect class="article-card-pair-edge" x="70" y="30" width="160" height="223" rx="8" />
              <rect class="article-card-face-paper" x="76" y="36" width="148" height="211" rx="4" />
              <text class="article-card-pair-letter" x="86" y="66">é</text>
              <path class="article-card-pair-word" d="M112 58h20M138 58h14M158 58h9" />
              <rect class="article-card-face-window" x="86" y="74" width="128" height="70" />
              <path class="article-card-face-landscape" d="M86 136 C114 118 156 142 214 122" />
              <rect class="article-card-face-strip" x="86" y="148" width="128" height="9" />
              <circle class="article-card-face-energy" cx="96" cy="172" r="7" />
              <circle class="article-card-face-energy" cx="114" cy="172" r="7" />
              <rect class="article-card-face-rule" x="132" y="166" width="72" height="5" />
              <rect class="article-card-face-rule" x="86" y="184" width="96" height="5" />
              <rect class="article-card-face-rule" x="86" y="194" width="76" height="5" />
              <rect class="article-card-face-set" x="200" y="190" width="12" height="12" />
              <rect class="article-card-pair-edge" x="70" y="280" width="160" height="223" rx="8" />
              <rect class="article-card-face-paper" x="78" y="288" width="144" height="207" rx="4" />
              <%!-- Podróbka: its printed border runs thicker along one stretch and
              thinner along the next, never one even band all round. The cream
              face already sits under it, so the band alone changes width. --%>
              <path
                class="article-card-pair-edge-fake"
                fill-rule="evenodd"
                d="M78 280H222A8 8 0 0 1 230 288V495A8 8 0 0 1 222 503H78A8 8 0 0 1 70 495V288A8 8 0 0 1 78 280Z M80 292L150 290L220 293L218 336L223 380L219 430L221 492L160 496L96 493L82 486L85 430L79 392L83 340Z"
              />
              <path
                class="article-card-pair-edge-line"
                d="M78 280H222A8 8 0 0 1 230 288V495A8 8 0 0 1 222 503H78A8 8 0 0 1 70 495V288A8 8 0 0 1 78 280Z"
              />
              <text class="article-card-pair-letter" x="88" y="316">e</text>
              <path class="article-card-pair-word" d="M114 308h20M140 308h14M160 308h9" />
              <rect class="article-card-face-window" x="88" y="324" width="128" height="70" />
              <path class="article-card-face-landscape" d="M88 386 C116 368 158 392 216 372" />
              <rect class="article-card-face-strip" x="88" y="398" width="128" height="9" />
              <circle class="article-card-pair-energy-large" cx="108" cy="428" r="16" />
              <circle class="article-card-face-energy" cx="138" cy="428" r="7" />
              <rect class="article-card-face-rule" x="160" y="421" width="40" height="5" />
              <rect class="article-card-face-rule" x="88" y="436" width="96" height="5" />
              <rect class="article-card-face-rule" x="88" y="446" width="76" height="5" />
              <rect class="article-card-face-set" x="200" y="440" width="12" height="12" />
            </g>
          <% @kind == :card_backs -> %>
            <%!-- Two card backs, the only place the border colour shows. --%>
            <rect class="article-back-band" x="68" y="16" width="76" height="108" rx="8" />
            <rect class="article-back-face" x="76" y="24" width="60" height="92" rx="4" />
            <rect
              class="article-back-band article-back-band-fake"
              x="156"
              y="16"
              width="76"
              height="108"
              rx="8"
            />
            <rect class="article-back-face" x="164" y="24" width="60" height="92" rx="4" />
          <% @kind == :card_backs_edition -> %>
            <%!-- The same back in both editions: the band is what changes. --%>
            <rect class="article-back-band" x="68" y="16" width="76" height="108" rx="8" />
            <rect class="article-back-face" x="76" y="24" width="60" height="92" rx="4" />
            <rect
              class="article-back-band article-back-band-japanese"
              x="156"
              y="16"
              width="76"
              height="108"
              rx="8"
            />
            <rect class="article-back-face" x="164" y="24" width="60" height="92" rx="4" />
          <% @kind == :card_wear -> %>
            <rect class="article-wear-panel" x="8" y="34" width="88" height="120" rx="6" />
            <rect class="article-wear-panel" x="106" y="34" width="88" height="120" rx="6" />
            <rect class="article-wear-panel" x="204" y="34" width="88" height="120" rx="6" />
            <%!-- Czysty róg i róg wybielony --%>
            <path class="article-wear-edge" d="M16 132 v-30 a8 8 0 0 1 8-8 h28" />
            <path class="article-wear-edge" d="M58 132 v-14" />
            <path class="article-wear-edge" d="M58 102 a8 8 0 0 1 8-8 h28" />
            <path class="article-wear-gap" d="M58 118 v-16 a8 8 0 0 1 8-8" />
            <%!-- Rysa --%>
            <g transform="translate(119 50) scale(.3)">
              <.card_face id={:card_wear_scratch} />
            </g>
            <path class="article-wear-defect" d="M132 72 l10 6 l-6 7 l12 5" />
            <%!-- Złamanie --%>
            <g transform="translate(217 50) scale(.3)">
              <.card_face id={:card_wear_crease} />
            </g>
            <path class="article-wear-defect" d="M244 54 C250 80 246 110 252 138" />
          <% @kind == :rarity_symbols -> %>
            <%!-- The rarity mark beside a card's number: circle, diamond, star. --%>
            <circle class="article-rarity-symbol" cx="62" cy="52" r="22" />
            <path class="article-rarity-symbol" d="M150 30 L172 52 L150 74 L128 52 Z" />
            <path
              class="article-rarity-symbol"
              d="M238 28 L244 46 L263 46 L247.5 57 L253 74 L238 64 L223 74 L228.5 57 L213 46 L232 46 Z"
            />
          <% @kind == :card_page -> %>
            <%!-- A card page: the shop offer as the big price, the trend under it. --%>
            <rect class="article-page-frame" x="24" y="6" width="252" height="198" rx="8" />
            <rect class="article-page-line" x="40" y="20" width="220" height="10" rx="3" />
            <rect class="article-page-price" x="40" y="44" width="92" height="26" rx="3" />
            <rect class="article-page-line" x="142" y="50" width="118" height="6" rx="2" />
            <rect class="article-page-line" x="142" y="61" width="88" height="6" rx="2" />
            <rect class="article-page-trend" x="40" y="84" width="150" height="10" rx="3" />
            <rect class="article-page-rule" x="40" y="108" width="220" height="2" />
            <rect class="article-page-line" x="40" y="122" width="132" height="6" rx="2" />
            <rect class="article-page-line" x="40" y="140" width="112" height="6" rx="2" />
            <rect class="article-page-line" x="40" y="158" width="124" height="6" rx="2" />
            <rect class="article-page-line" x="40" y="176" width="104" height="6" rx="2" />
            <rect class="article-page-value" x="232" y="120" width="28" height="8" rx="2" />
            <rect class="article-page-value" x="232" y="138" width="28" height="8" rx="2" />
            <rect class="article-page-value" x="232" y="156" width="28" height="8" rx="2" />
            <rect class="article-page-value" x="232" y="174" width="28" height="8" rx="2" />
          <% @kind == :parcel -> %>
            <%!-- A shipped parcel: tape, a label and a stamp, the delivery page's own subject. --%>
            <rect class="article-parcel-box" x="58" y="64" width="184" height="120" rx="6" />
            <path class="article-parcel-line" d="M58 104h184" />
            <rect class="article-parcel-tape" x="132" y="64" width="36" height="120" />
            <rect class="article-parcel-label" x="172" y="82" width="54" height="34" rx="3" />
            <path class="article-parcel-line" d="M182 92h34M182 100h24M182 108h30" />
            <rect class="article-parcel-stamp" x="74" y="118" width="42" height="34" />
            <circle class="article-parcel-stamp-mark" cx="87" cy="135" r="10" />
            <path class="article-parcel-line" d="M96 128v14M92 135h8" />
          <% @kind == :parcel_pair -> %>
            <%!-- Two envelopes side by side: the tracked one carries a barcode
            label, the untracked one an empty dashed outline where the label
            would be. The words under them say which is which, so the label
            never has to be guessed from the drawing. --%>
            <rect class="article-parcel-body" x="18" y="40" width="126" height="92" rx="4" />
            <path class="article-parcel-flap" d="M18 40 L81 88 L144 40" />
            <rect class="article-parcel-label" x="102" y="96" width="34" height="28" rx="2" />
            <path
              class="article-parcel-code"
              d="M106 102v16M110 102v16M114 102v16M118 102v16M124 102v16M128 102v16M132 102v16"
            />
            <rect class="article-parcel-body" x="156" y="40" width="126" height="92" rx="4" />
            <path class="article-parcel-flap" d="M156 40 L219 88 L282 40" />
            <rect class="article-parcel-label-empty" x="240" y="96" width="34" height="28" rx="2" />
            <text class="article-parcel-pair-label" x="81" y="166">{Enum.at(@labels, 0)}</text>
            <text class="article-parcel-pair-label" x="219" y="166">{Enum.at(@labels, 1)}</text>
          <% @kind == :sealed -> %>
            <%!-- Sealed products: a booster box with a pack leaning on it. --%>
            <rect class="article-sealed-box" x="52" y="78" width="140" height="106" rx="4" />
            <rect class="article-sealed-box-band" x="52" y="104" width="140" height="18" />
            <rect class="article-sealed-box-label" x="66" y="130" width="54" height="36" rx="2" />
            <rect class="article-sealed-pack" x="178" y="50" width="70" height="134" rx="4" />
            <rect class="article-sealed-pack-band" x="178" y="72" width="70" height="16" />
            <path class="article-sealed-pack-shine" d="M188 172l50-104" />
          <% @kind == :channels -> %>
            <%!-- Six places a Polish buyer can buy in, one tile each: the shop,
            the marketplace's bag, the chain's leaflet, the league's table, the
            marketplace's envelope and the parcel from another EU country. --%>
            <g :for={{x, y, index} <- channels_tiles()}>
              <rect class="article-channel-tile" x={x} y={y} width="88" height="86" rx="6" />
              <g transform={"translate(#{x + 24} #{y + 12})"} class="article-channel-icon">
                <%= case index do %>
                  <% 0 -> %>
                    <path d="M2 12h36" />
                    <path d="M6 12v18h28V12" />
                    <path d="M4 8h36l-3 5H7z" class="article-channel-fill" />
                    <path d="M16 30v-9h8v9" />
                  <% 1 -> %>
                    <path d="M6 12h28l-3 22H9z" class="article-channel-fill" />
                    <path d="M13 12v-4a7 7 0 0 1 14 0v4" />
                  <% 2 -> %>
                    <path d="M8 4h20l4 4v24H8z" />
                    <path d="M12 12h14M12 18h12M12 24h8" />
                    <circle cx="21" cy="28" r="3" class="article-channel-fill" />
                  <% 3 -> %>
                    <path d="M4 14h32M4 26h32" />
                    <rect x="8" y="4" width="10" height="7" rx="1" class="article-channel-fill" />
                    <rect x="24" y="16" width="10" height="7" rx="1" class="article-channel-fill" />
                  <% 4 -> %>
                    <path d="M4 10h32v20H4z" />
                    <path d="M4 10l16 12 16-12" />
                    <rect x="18" y="22" width="14" height="10" rx="1" class="article-channel-fill" />
                  <% _ -> %>
                    <path d="M4 14h24v16H4z" />
                    <path d="M4 14l4-6h16l4 6" />
                    <path d="M28 22h8M33 18l3 4-3 4" />
                    <path d="M12 30v-8h8v8" />
                <% end %>
              </g>
              <text class="article-drawing-label" x={x + 44} y={y + 74}>
                {Enum.at(@labels || [], index)}
              </text>
            </g>
          <% @kind == :shop_checks -> %>
            <%!-- The four checks before paying a shop nobody has bought from: the
            register entry, the delivery date, the payment method, the parcel
            that does not come. --%>
            <g :for={{x, index} <- Enum.with_index([4, 80, 156, 232])}>
              <rect class="article-check-panel" x={x} y="14" width="64" height="112" rx="6" />
              <g transform={"translate(#{x + 14} #{38})"} class="article-check-icon">
                <%= case index do %>
                  <% 0 -> %>
                    <rect x="2" y="2" width="32" height="42" rx="2" />
                    <path d="M8 12h20M8 20h20M8 28h12" />
                    <circle cx="26" cy="38" r="7" class="article-check-fill" />
                  <% 1 -> %>
                    <rect x="2" y="6" width="32" height="34" rx="3" />
                    <path d="M2 16h32M10 2v8M26 2v8" />
                    <path d="M9 25l5 5 11-11" class="article-check-stroke" />
                  <% 2 -> %>
                    <rect x="2" y="10" width="32" height="22" rx="3" />
                    <path d="M2 17h32" />
                    <rect x="6" y="22" width="12" height="4" rx="2" class="article-check-fill" />
                  <% _ -> %>
                    <path d="M4 18h22v18H4z" />
                    <path d="M4 18l4-5h14l4 5" />
                    <path d="M27 26h8M32 22l3 4-3 4" />
                    <path d="M12 24v8" class="article-check-stroke" />
                <% end %>
              </g>
              <circle class="article-check-number" cx={x + 12} cy="24" r="9" />
              <text class="article-check-number-text" x={x + 12} y="24">{index + 1}</text>
              <text class="article-drawing-label" x={x + 32} y="144">
                {Enum.at(@labels || [], index)}
              </text>
            </g>
          <% @kind == :sealed_pair -> %>
            <%!-- A sealed booster box beside an opened one: the foil and the shine
            on the left, the splayed flaps and the packs on the right, so a page
            about a return shows the difference it means. --%>
            <rect class="article-foil-wrap" x="10" y="36" width="126" height="106" rx="7" />
            <path class="article-foil-shine" d="M26 134l26-34" />
            <path class="article-foil-shine" d="M36 138l14-18" />
            <rect class="article-sealed-box" x="20" y="46" width="104" height="86" rx="3" />
            <rect class="article-sealed-box-band" x="20" y="68" width="104" height="14" />
            <rect class="article-sealed-box-label" x="31" y="90" width="44" height="30" rx="2" />
            <g transform="translate(162 54) scale(0.45)">
              <path class="article-open-flap" d="M52 82L34 34l22-4 18 46z" />
              <path class="article-open-flap" d="M248 82l18-48-22-4-18 46z" />
              <path class="article-open-flap" d="M96 78L80 26l24-6 14 52z" />
              <path class="article-open-flap" d="M204 78l16-52-24-6-14 52z" />
              <rect class="article-open-pack" x="78" y="52" width="38" height="62" rx="3" />
              <rect class="article-open-pack" x="126" y="44" width="38" height="70" rx="3" />
              <rect class="article-open-pack" x="174" y="56" width="38" height="58" rx="3" />
              <rect class="article-open-box" x="52" y="80" width="196" height="86" rx="4" />
              <path class="article-open-foil" d="M52 80q20 8 40 0t40 0 40 0 40 0 36 0" />
              <path
                class="article-open-tear"
                d="M60 96l10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8 8 8 10-8"
              />
            </g>
            <text class="article-drawing-label" x="72" y="158">{Enum.at(@labels || [], 0)}</text>
            <text class="article-drawing-label" x="228" y="158">{Enum.at(@labels || [], 1)}</text>
          <% @kind == :basket_sum -> %>
            <%!-- What one basket costs and what two baskets carry: a product plus
            a parcel equals the total, then the two deliveries that total holds. --%>
            <g>
              <rect class="article-basket-pack" x="16" y="16" width="48" height="44" rx="3" />
              <rect class="article-basket-band" x="16" y="30" width="48" height="9" />
              <text class="article-basket-sign" x="80" y="40">+</text>
              <rect class="article-basket-parcel" x="94" y="16" width="52" height="44" rx="3" />
              <path class="article-basket-line" d="M120 16v44" />
              <path class="article-basket-line" d="M94 30h52" />
              <text class="article-basket-sign" x="164" y="40">=</text>
              <path
                class="article-basket-receipt"
                d="M180 14h84v40l-8.4 6-8.4-6-8.4 6-8.4-6-8.4 6-8.4-6-8.4 6-8.4-6-8.4 6-8.4-6z"
              />
              <path class="article-basket-rule" d="M190 24h64M190 32h64M190 40h44" />
              <text class="article-drawing-label" x="40" y="80">{Enum.at(@labels || [], 0)}</text>
              <text class="article-drawing-label" x="120" y="80">{Enum.at(@labels || [], 1)}</text>
              <text class="article-drawing-label" x="222" y="80">{Enum.at(@labels || [], 2)}</text>
            </g>
            <g>
              <rect class="article-basket-parcel" x="16" y="102" width="52" height="44" rx="3" />
              <path class="article-basket-line" d="M42 102v44" />
              <path class="article-basket-line" d="M16 116h52" />
              <rect class="article-basket-parcel" x="82" y="102" width="52" height="44" rx="3" />
              <path class="article-basket-line" d="M108 102v44" />
              <path class="article-basket-line" d="M82 116h52" />
              <text class="article-basket-sign" x="154" y="126">→</text>
              <path
                class="article-basket-receipt"
                d="M176 102h100v38l-10 8-10-8-10 8-10-8-10 8-10-8-10 8-10-8-10 8-10-8z"
              />
              <path class="article-basket-rule" d="M186 112h80M186 122h80M186 132h56" />
              <text class="article-drawing-label" x="75" y="166">{Enum.at(@labels || [], 3)}</text>
              <text class="article-drawing-label" x="226" y="166">{Enum.at(@labels || [], 4)}</text>
            </g>
          <% @kind == :card_post -> %>
            <%!-- One card made ready for the post, three panels in the order the
            layers go on: the sleeve, the rigid holder between two boards, the
            padded envelope with the buyer's label. The card fills its panel, so
            the layer around it is the thing the eye compares. --%>
            <g :for={{x, index} <- Enum.with_index([6, 106, 206])}>
              <rect class="article-post-panel" x={x} y="14" width="88" height="130" rx="5" />
              <%= if index == 0 do %>
                <rect class="article-post-sleeve" x={x + 14} y="38" width="60" height="78" rx="4" />
                <rect class="article-post-card" x={x + 19} y="43" width="50" height="68" rx="2" />
                <rect class="article-post-name" x={x + 23} y="47" width="42" height="6" rx="3" />
                <rect class="article-post-window" x={x + 23} y="58" width="42" height="26" />
                <path
                  class="article-post-line"
                  d={"M#{x + 23} 92h38M#{x + 23} 100h28M#{x + 23} 106h34"}
                />
                <path class="article-post-shine" d={"M#{x + 24} 72 L#{x + 64} 46"} />
              <% end %>
              <%= if index == 1 do %>
                <rect class="article-post-board" x={x + 12} y="36" width="64" height="82" rx="3" />
                <rect class="article-post-holder" x={x + 17} y="41" width="54" height="72" rx="3" />
                <rect class="article-post-card" x={x + 22} y="46" width="44" height="62" rx="2" />
                <rect class="article-post-name" x={x + 26} y="50" width="36" height="6" rx="3" />
                <rect class="article-post-window" x={x + 26} y="61" width="36" height="24" />
                <path class="article-post-line" d={"M#{x + 26} 93h34M#{x + 26} 101h24"} />
                <rect class="article-post-tape" x={x + 40} y="30" width="10" height="20" rx="1.5" />
              <% end %>
              <%= if index == 2 do %>
                <rect class="article-post-envelope" x={x + 8} y="46" width="72" height="56" rx="3" />
                <path class="article-post-flap" d={"M#{x + 8} 46 L#{x + 44} 70 L#{x + 80} 46"} />
                <rect class="article-post-label" x={x + 40} y="72" width="34" height="20" rx="2" />
                <path class="article-post-line" d={"M#{x + 43} 78h26M#{x + 43} 85h16"} />
                <circle
                  :for={cx <- [x + 14, x + 26, x + 38, x + 50, x + 62, x + 74]}
                  class="article-post-bubble"
                  cx={cx}
                  cy="96"
                  r="2.2"
                />
              <% end %>
            </g>
          <% @kind == :centering -> %>
            <%!-- The two sides of one card with unequal margins, each under the
            ratio PSA and CGC allow at 10: 55/45 on the front, 75/25 on the
            reverse. The wide margin is a filled band, so the eye reads the
            inequality before the numbers. --%>
            <g>
              <rect class="article-centre-card" x="14" y="40" width="109" height="152" rx="5" />
              <rect class="article-centre-band" x="14" y="40" width="26" height="152" rx="4" />
              <rect class="article-centre-window" x="40" y="71" width="61" height="90" rx="2" />
              <rect class="article-centre-art" x="46" y="77" width="49" height="60" rx="2" />
              <rect class="article-centre-art" x="46" y="142" width="30" height="5" rx="2.5" />
              <path class="article-centre-tick" d="M14 30v8M40 30v8M14 34h26" />
              <path class="article-centre-tick" d="M101 30v8M123 30v8M101 34h22" />
              <text class="article-centre-measure" x="27" y="24">55</text>
              <text class="article-centre-measure" x="112" y="24">45</text>
              <text class="article-drawing-label" x="68" y="216">{Enum.at(@labels || [], 0)}</text>
            </g>
            <g>
              <rect class="article-centre-card" x="177" y="40" width="109" height="152" rx="5" />
              <rect class="article-centre-band" x="177" y="40" width="36" height="152" rx="4" />
              <rect class="article-centre-window" x="213" y="71" width="61" height="90" rx="2" />
              <rect class="article-centre-art" x="219" y="77" width="49" height="60" rx="2" />
              <rect class="article-centre-art" x="219" y="142" width="30" height="5" rx="2.5" />
              <path class="article-centre-tick" d="M177 30v8M213 30v8M177 34h36" />
              <path class="article-centre-tick" d="M274 30v8M286 30v8M274 34h12" />
              <text class="article-centre-measure" x="195" y="24">75</text>
              <text class="article-centre-measure" x="280" y="24">25</text>
              <text class="article-drawing-label" x="231" y="216">{Enum.at(@labels || [], 1)}</text>
            </g>
          <% @kind == :grade_scale -> %>
            <%!-- Each grade as one magnified corner, side by side: the sharp
            corner of a 10, one white dot on the corner of a 9, and the corner
            edge whitened on an 8. The wear is drawn paper-white, as a whitened
            edge reads on a card's dark border, and the corner is large enough
            to see on a phone. --%>
            <g :for={{x, index} <- Enum.with_index([12, 108, 204])}>
              <rect class="article-grade-card" x={x} y="30" width="84" height="118" rx="12" />
              <rect class="article-grade-window" x={x + 9} y="39" width="66" height="100" rx="7" />
              <rect class="article-grade-art" x={x + 15} y="47" width="54" height="60" rx="3" />
              <rect class="article-grade-art" x={x + 15} y="118" width="34" height="4" rx="2" />
              <rect class="article-grade-art" x={x + 15} y="127" width="24" height="4" rx="2" />
              <circle :if={index == 1} class="article-grade-chip" cx={x + 76} cy="38" r="6" />
              <%= if index == 2 do %>
                <path
                  class="article-grade-wear"
                  d={"M#{x + 84} 30 L#{x + 84} 62 L#{x + 52} 30 Z"}
                />
                <rect class="article-grade-wear" x={x + 77} y="38" width="7" height="44" rx="3" />
              <% end %>
              <text class="article-grade-number" x={x + 42} y="178">
                {Enum.at(@labels || [], index)}
              </text>
            </g>
          <% @kind == :cost_stack -> %>
            <%!-- The bill as a stack: the fee and the two legs in the ink ramp,
            the import charge outside the bracket, dashed, because only a slab
            coming back from outside the Union pays it. The bands show the
            positions, not what each one costs. --%>
            <text class="article-cost-heading" x="4" y="14">{Enum.at(@labels || [], 0)}</text>
            <rect class="article-cost-band-1" x="4" y="22" width="292" height="30" rx="3" />
            <text class="article-cost-paper" x="16" y="41">{Enum.at(@labels || [], 1)}</text>
            <rect class="article-cost-band-2" x="4" y="58" width="292" height="30" rx="3" />
            <text class="article-cost-ink" x="16" y="77">{Enum.at(@labels || [], 2)}</text>
            <rect class="article-cost-band-3" x="4" y="94" width="292" height="30" rx="3" />
            <text class="article-cost-ink" x="16" y="113">{Enum.at(@labels || [], 3)}</text>
            <text class="article-cost-heading" x="4" y="148">{Enum.at(@labels || [], 4)}</text>
            <rect class="article-cost-band-4" x="4" y="156" width="292" height="30" rx="3" />
            <text class="article-cost-ink" x="16" y="175">{Enum.at(@labels || [], 5)}</text>
          <% @kind == :condition_scale -> %>
            <%!-- Seven grades, one row each: the card's left edge whitens and the
            wear track beside it fills from M to PO, so the ladder reads at a
            glance without a card's artwork. --%>
            <g :for={{label, index} <- Enum.with_index(@labels || [])}>
              <g transform={"translate(6 #{8 + index * 40})"}>
                <rect class="article-scale-card" x="0" y="0" width="26" height="36" rx="2.5" />
                <rect
                  class="article-scale-edge"
                  x="0"
                  y="0"
                  width={2.5 + index * 3}
                  height="36"
                  rx="2.5"
                />
                <rect class="article-scale-frame" x="4.5" y="4.5" width="17" height="27" rx="1.5" />
              </g>
              <text class="article-scale-grade" x="44" y={33 + index * 40}>{label}</text>
              <rect
                class="article-scale-track"
                x="84"
                y={22 + index * 40}
                width="206"
                height="8"
                rx="4"
              />
              <rect
                class="article-scale-fill"
                x="84"
                y={22 + index * 40}
                width={16 + index * 31.6}
                height="8"
                rx="4"
              />
            </g>
          <% @kind == :photo_set -> %>
            <%!-- The five photographs to ask a seller for: the front, the back,
            one corner close up, the surface in raking light and the holo at an
            angle. --%>
            <g :for={{label, index} <- Enum.with_index(@labels || [])}>
              <rect
                class="article-photo-frame"
                x={4 + index * 60}
                y="6"
                width="52"
                height="94"
                rx="4"
              />
              <g transform={"translate(#{4 + index * 60 + 9} 24)"}>
                <%= case index do %>
                  <% 0 -> %>
                    <rect class="article-photo-card" x="0" y="0" width="34" height="48" rx="2" />
                    <path class="article-photo-line" d="M5 8h24M5 14h20M5 20h12" />
                  <% 1 -> %>
                    <rect class="article-photo-card" x="0" y="0" width="34" height="48" rx="2" />
                    <circle class="article-photo-line" cx="17" cy="22" r="10" />
                    <path class="article-photo-line" d="M8 33c5 6 13 6 18 0" />
                  <% 2 -> %>
                    <path class="article-photo-line" d="M2 30V10a6 6 0 0 1 6-6h16" />
                    <circle class="article-photo-ring" cx="24" cy="30" r="9" />
                    <path class="article-photo-line" d="M30 37l6 6" />
                  <% 3 -> %>
                    <rect class="article-photo-card" x="2" y="8" width="30" height="42" rx="2" />
                    <path class="article-photo-line" d="M5 2l-3 5M13 2l-3 5M21 2l-3 5" />
                    <path class="article-photo-line" d="M9 26h16" />
                  <% 4 -> %>
                    <rect class="article-photo-card" x="2" y="8" width="30" height="42" rx="2" />
                    <path
                      class="article-photo-star"
                      d="M17 16l2.5 7 7 2-7 2.5-2.5 7-2.5-7-7-2.5 7-2z"
                    />
                  <% _other -> %>
                    <rect class="article-photo-card" x="0" y="0" width="34" height="48" rx="2" />
                <% end %>
              </g>
              <text class="article-photo-label" x={30 + index * 60} y="120">{label}</text>
            </g>
          <% @kind == :buy_lanes -> %>
            <%!-- The same card in three worlds after paying: the platform that
            holds the money, the chat outside it, and the table where the card is
            in your hand before you pay. --%>
            <g :for={{label, index} <- Enum.with_index(@labels || [])}>
              <rect
                class={"article-lane article-lane-#{index + 1}"}
                x={4 + index * 100}
                y="6"
                width="92"
                height="98"
                rx="6"
              />
              <g transform={"translate(#{4 + index * 100 + 22} 16)"}>
                <%= case index do %>
                  <% 0 -> %>
                    <rect class="article-lane-parcel" x="0" y="12" width="48" height="28" rx="2" />
                    <path class="article-lane-line" d="M0 22h48M24 12v28" />
                    <rect class="article-lane-lock" x="16" y="0" width="16" height="12" rx="2" />
                    <path class="article-lane-line" d="M20 0v-3a4 4 0 0 1 8 0v3" />
                  <% 1 -> %>
                    <path class="article-lane-bubble" d="M2 4h44v24H16l-8 8v-8H2z" />
                    <path class="article-lane-line" d="M10 12h28M10 20h18" />
                  <% 2 -> %>
                    <rect class="article-lane-card" x="8" y="0" width="32" height="44" rx="2" />
                    <path class="article-lane-tick" d="M16 20l6 6 12-13" />
                  <% _other -> %>
                    <rect class="article-lane-parcel" x="0" y="12" width="48" height="28" rx="2" />
                <% end %>
              </g>
              <text class="article-lane-label" x={50 + index * 100} y="124">{label}</text>
            </g>
          <% true -> %>
            <g transform="translate(45 20)">
              <.card_face id={@kind} stamp={@stamp} />
            </g>
            <path class="article-card-edge-ticks" d="M246 272h10M246 288h10" />
        <% end %>
      <% end %>
      <.mark :for={mark <- @marks} mark={mark} />
    </svg>
    """
  end

  defp drawing_view(:slab), do: "0 0 300 360"
  defp drawing_view(:card_checkpoints), do: "0 0 300 333"
  defp drawing_view(:card_pair), do: "0 0 300 264"
  defp drawing_view(:card_pair_stacked), do: "0 0 300 540"
  defp drawing_view(:card_page), do: "0 0 300 210"
  defp drawing_view(:card_wear), do: "0 0 300 166"
  defp drawing_view(:card_backs), do: "0 0 300 140"
  defp drawing_view(:card_backs_edition), do: "0 0 300 140"
  defp drawing_view(:rarity_symbols), do: "0 0 300 104"
  defp drawing_view(:parcel), do: "0 0 300 220"
  defp drawing_view(:parcel_pair), do: "0 0 300 186"
  defp drawing_view(:sealed), do: "0 0 300 220"
  defp drawing_view(:channels), do: "0 0 300 232"
  defp drawing_view(:shop_checks), do: "0 0 300 154"
  defp drawing_view(:sealed_pair), do: "0 0 300 170"
  defp drawing_view(:basket_sum), do: "0 0 300 178"
  defp drawing_view(:card_post), do: "0 0 300 150"
  defp drawing_view(:condition_scale), do: "0 0 300 292"
  defp drawing_view(:photo_set), do: "0 0 300 132"
  defp drawing_view(:buy_lanes), do: "0 0 300 134"
  defp drawing_view(:centering), do: "0 0 300 226"
  defp drawing_view(:grade_scale), do: "0 0 300 198"
  defp drawing_view(:cost_stack), do: "0 0 300 196"

  # The six channel tiles of `:channels`, three a row: where each sits and the
  # icon it draws.
  defp channels_tiles do
    [
      {10, 26, 0},
      {105, 26, 1},
      {200, 26, 2},
      {10, 132, 3},
      {105, 132, 4},
      {200, 132, 5}
    ]
  end

  # The numbers stand outside the drawing, a leader line runs to the feature,
  # and a ring marks the exact point the callout names. A drawing keeps one
  # mark per callout and stops at its own points, so no mark points at nothing.
  defp drawing_marks(:slab, count) do
    [{24, 57, 78, 57}, {276, 200, 215, 200}, {276, 68, 174, 68}, {24, 280, 66, 280}]
    |> Enum.take(count)
  end

  # One mark per difference, twice: the name line, the border and the energy
  # symbols, each on the same spot of the genuine card and the counterfeit.
  defp drawing_marks(:card_pair_stacked, count) do
    [
      {20, 60, 88, 62},
      {20, 312, 92, 316},
      {280, 150, 230, 150},
      {280, 400, 230, 400},
      {20, 172, 96, 172},
      {20, 428, 96, 428}
    ]
    |> Enum.take(count)
  end

  # The pair drawn side by side keeps a mark per difference, once.
  defp drawing_marks(:card_pair, count) do
    [{18, 42, 52, 39}, {286, 96, 266, 96}, {150, 238, 188, 124}]
    |> Enum.take(count)
  end

  # A card page's two figures: the shop offer at the top and the trend below.
  defp drawing_marks(:card_page, count) do
    [{8, 57, 40, 57}, {8, 89, 40, 89}]
    |> Enum.take(count)
  end

  # The three kinds of wear, one per panel: the whitened corner, the surface
  # scratch and the crease.
  defp drawing_marks(:card_wear, count) do
    [{30, 14, 58, 110}, {150, 14, 148, 76}, {258, 14, 250, 96}]
    |> Enum.take(count)
  end

  # The back's border, official left and counterfeit right: the two colours the
  # drawing shows side by side.
  defp drawing_marks(:card_backs, count) do
    [{40, 70, 68, 70}, {240, 70, 232, 70}]
    |> Enum.take(count)
  end

  # The same band in both editions, official left and Japanese right.
  defp drawing_marks(:card_backs_edition, count) do
    [{40, 70, 68, 70}, {240, 70, 232, 70}]
    |> Enum.take(count)
  end

  defp drawing_marks(:card_checkpoints, count) do
    [
      {18, 160, 49.5, 160},
      {18, 42, 62, 42},
      {18, 190, 72, 190},
      {282, 75, 215, 75},
      {282, 280, 250.5, 280}
    ]
    |> Enum.take(count)
  end

  # The three rarity marks in a row, one callout each.
  defp drawing_marks(:rarity_symbols, count) do
    [{26, 52, 50, 52}, {112, 52, 138, 52}, {200, 52, 226, 52}]
    |> Enum.take(count)
  end

  # A booster box and a pack: the box, its label and the pack the box holds.
  defp drawing_marks(:sealed, count) do
    [{20, 58, 100, 92}, {20, 150, 95, 148}, {280, 44, 212, 70}]
    |> Enum.take(count)
  end

  # A parcel's side, label and tape: the three things the opening recording
  # shows before the box is cut open.
  defp drawing_marks(:parcel, count) do
    [{22, 130, 62, 130}, {276, 96, 199, 99}, {22, 58, 150, 74}]
    |> Enum.take(count)
  end

  # The three packing layers of one card, a number on each panel.
  defp drawing_marks(:card_post, count) do
    [{24, 27, 48, 74}, {124, 27, 148, 74}, {224, 27, 246, 84}]
    |> Enum.take(count)
  end

  # A drawing with no numbered callouts of its own, as a home-page cover is.
  defp drawing_marks(_kind, _count), do: []

  # A mark's leader starts at the square's edge and ends at the ring's outer
  # edge (r 4 plus the 2 px stroke), around the straight line to its target.
  defp numbered(points) do
    points
    |> Enum.with_index(1)
    |> Enum.map(fn {point, index} ->
      {n, x, y, tx, ty} = numbered_point(point, index)
      {ux, uy} = unit(x, y, tx, ty)

      %{
        n: n,
        x: x,
        y: y,
        tx: tx,
        ty: ty,
        lx1: x + ux * 11,
        ly1: y + uy * 11,
        lx2: tx - ux * 6,
        ly2: ty - uy * 6
      }
    end)
  end

  # A mark carries its own number when one difference is marked on both of two
  # drawings; otherwise it takes its place in the callout list.
  defp numbered_point({n, x, y, tx, ty}, _index), do: {n, x, y, tx, ty}
  defp numbered_point({x, y, tx, ty}, index), do: {index, x, y, tx, ty}

  defp unit(x, y, tx, ty) do
    dx = tx - x
    dy = ty - y
    length = :math.sqrt(dx * dx + dy * dy)
    {dx / length, dy / length}
  end

  attr :mark, :map, required: true

  defp mark(assigns) do
    ~H"""
    <g class="article-drawing-mark">
      <line
        class="article-drawing-leader"
        x1={@mark.lx1}
        y1={@mark.ly1}
        x2={@mark.lx2}
        y2={@mark.ly2}
      />
      <rect x={@mark.x - 11} y={@mark.y - 11} width="22" height="22" />
      <text x={@mark.x} y={@mark.y} text-anchor="middle" dominant-baseline="central">
        {@mark.n}
      </text>
      <circle class="article-drawing-ring" cx={@mark.tx} cy={@mark.ty} r="4" />
    </g>
    """
  end

  attr :id, :atom, required: true
  attr :stamp, :boolean, default: false

  # One generic card face, drawn once and reused by both drawings: a landscape
  # in the window, never a character or a real card's artwork, and no company's
  # name or logo. Its own coordinates are 210 x 293 (63:88), the slab scales it
  # down inside the case.
  defp card_face(assigns) do
    ~H"""
    <g class="article-card-face">
      <defs>
        <clipPath id={"article-card-window-#{@id}"}>
          <rect x="17" y="36" width="176" height="108" rx="2" />
        </clipPath>
      </defs>
      <rect class="article-card-face-border" x="0" y="0" width="210" height="293" rx="10" />
      <rect class="article-card-face-paper" x="9" y="9" width="192" height="275" rx="4" />
      <rect class="article-card-face-name" x="17" y="17" width="84" height="10" />
      <rect class="article-card-face-hp" x="150" y="19" width="24" height="7" />
      <circle class="article-card-face-type" cx="188" cy="22" r="7" />
      <rect class="article-card-face-window" x="17" y="36" width="176" height="108" />
      <g clip-path={"url(#article-card-window-#{@id})"}>
        <path class="article-card-face-landscape" d="M17 112 C60 98 100 120 193 104" />
        <circle class="article-card-face-landscape" cx="160" cy="64" r="12" />
        <path class="article-card-face-holo" d="M110 36 L160 86 M125 36 L175 86 M140 36 L190 86" />
      </g>
      <rect class="article-card-face-strip" x="17" y="149" width="176" height="7" />
      <circle class="article-card-face-energy" cx="27" cy="170" r="6" />
      <circle class="article-card-face-energy" cx="43" cy="170" r="6" />
      <rect class="article-card-face-name" x="57" y="166" width="72" height="8" />
      <rect class="article-card-face-name" x="171" y="165" width="22" height="10" />
      <rect class="article-card-face-rule" x="57" y="181" width="136" height="3" />
      <rect class="article-card-face-rule" x="57" y="188" width="110" height="3" />
      <circle class="article-card-face-energy" cx="27" cy="207" r="6" />
      <circle class="article-card-face-energy" cx="43" cy="207" r="6" />
      <circle class="article-card-face-energy" cx="59" cy="207" r="6" />
      <rect class="article-card-face-name" x="73" y="203" width="64" height="8" />
      <rect class="article-card-face-name" x="171" y="202" width="22" height="10" />
      <rect class="article-card-face-rule" x="73" y="218" width="120" height="3" />
      <rect class="article-card-face-rule" x="73" y="225" width="94" height="3" />
      <line class="article-card-face-divider" x1="17" y1="240" x2="193" y2="240" />
      <rect class="article-card-face-detail" x="17" y="250" width="30" height="4" />
      <circle class="article-card-face-detail-ring" cx="55" cy="250" r="4" />
      <rect class="article-card-face-detail" x="82" y="250" width="30" height="4" />
      <circle class="article-card-face-detail-ring" cx="120" cy="250" r="4" />
      <rect class="article-card-face-detail" x="147" y="250" width="30" height="4" />
      <circle class="article-card-face-detail-ring" cx="185" cy="250" r="4" />
      <rect class="article-card-face-rule" x="17" y="268" width="64" height="3" />
      <circle class="article-card-face-edition" cx="120" cy="270" r="4" />
      <%= if @stamp do %>
        <ellipse class="article-card-face-edition" cx="38" cy="128" rx="12" ry="8" />
        <text class="article-card-face-edition-text" x="38" y="131" text-anchor="middle">1</text>
      <% end %>
      <rect class="article-card-face-rule" x="140" y="268" width="32" height="3" />
      <rect class="article-card-face-set" x="180" y="265" width="9" height="9" />
    </g>
    """
  end

  attr :timeline, :map, required: true

  @doc """
  Paths through dated steps: each path's label and its steps, the date at the
  dot and one line of what happens then. Two paths stand side by side on a
  wide screen and one under the other on a phone.

  A step with a `state` gets that state's colour and icon, and `legend`
  names the colours above the paths, so the colour never carries a meaning
  alone.
  """
  def timeline(assigns) do
    if stateful?(assigns.timeline),
      do: timeline_stateful(assigns),
      else: timeline_plain(assigns)
  end

  # A timeline with no state and no legend renders exactly as it always did:
  # same tags, same order, no empty class and no extra whitespace.
  defp timeline_plain(assigns) do
    ~H"""
    <figure class="article-figure article-timeline" aria-label={inline(@timeline.title)}>
      <ol class="article-timeline-paths">
        <li :for={path <- @timeline.paths} class="article-timeline-path">
          <p class="article-timeline-label">{inline(path.label)}</p>
          <ol class="article-timeline-steps">
            <li :for={step <- path.steps}>
              <span class="article-timeline-when">{inline(step.when)}</span>
              <span class="article-timeline-text">{inline(step.text)}</span>
            </li>
          </ol>
        </li>
      </ol>
    </figure>
    """
  end

  attr :deadlines, :map, required: true

  @doc """
  One or more deadlines, each a path of exactly one step: the tile carries the
  date in the large condensed face of the step's colour, one line of text, and
  optionally a drawing of the thing the deadline is about. A one-step path in
  `:timeline` keeps drawing as a timeline, so this block is the way a page
  says it is naming deadlines rather than a calendar.
  """
  def deadlines(assigns) do
    ~H"""
    <figure class="article-figure article-deadlines" aria-label={inline(@deadlines.title)}>
      <ul class="article-deadline-list">
        <li
          :for={path <- @deadlines.paths}
          class={["article-deadline", "article-state-" <> state(Enum.at(path.steps, 0)[:state])]}
        >
          <.deadline_head :if={path[:drawing]} kind={path.drawing} />
          <span class="article-deadline-label">{inline(path.label)}</span>
          <strong class="article-deadline-figure">{inline(Enum.at(path.steps, 0).when)}</strong>
          <span class="article-deadline-text">{inline(Enum.at(path.steps, 0).text)}</span>
        </li>
      </ul>
    </figure>
    """
  end

  # An open hand: four fingers, a thumb and the palm, filled paper with an ink
  # line, so it reads as a hand at 60 px and never as a bag or a box.
  defp palm(assigns) do
    ~H"""
    <rect
      class="fh-paper fh-line"
      x="16"
      y="46"
      width="48"
      height="10"
      rx="5"
      transform="rotate(-14 40 51)"
    />
    <rect class="fh-paper fh-line" x="24" y="40" width="8" height="28" rx="4" />
    <rect class="fh-paper fh-line" x="34" y="32" width="8" height="34" rx="4" />
    <rect class="fh-paper fh-line" x="44" y="34" width="8" height="32" rx="4" />
    <rect class="fh-paper fh-line" x="54" y="40" width="8" height="26" rx="4" />
    <rect class="fh-paper fh-line" x="24" y="58" width="40" height="20" rx="8" />
    """
  end

  attr :kind, :atom, required: true

  # The head of a deadline tile: a filled drawing, never a company's mark. The
  # tracked parcel carries a white sticker with the barcode, the untracked one
  # only its stamp, so the two cards differ in the picture as well as in words.
  defp deadline_head(assigns) do
    ~H"""
    <svg class="article-deadline-head" viewBox="0 0 120 84" aria-hidden="true" focusable="false">
      <rect class="article-head-envelope" x="8" y="18" width="104" height="58" rx="3" />
      <path class="article-head-flap" d="M8 18 L60 52 L112 18" />
      <rect class="article-head-stamp" x="18" y="26" width="16" height="19" rx="1" />
      <path class="article-head-stamp-mark" d="M22 31h8M22 35h8M22 39h5" />
      <rect class="article-head-address" x="42" y="28" width="36" height="3" />
      <rect class="article-head-address" x="42" y="35" width="28" height="3" />
      <rect class="article-head-address" x="42" y="42" width="32" height="3" />
      <%= if @kind == :envelope_tracked do %>
        <rect class="article-head-sticker" x="82" y="42" width="26" height="26" rx="2" />
        <path
          class="article-head-code"
          d="M86 46v18M90 46v18M94 46v18M98 46v18M102 46v18M106 46v18"
        />
      <% end %>
    </svg>
    """
  end

  # With states, each step's dot and coloured date carry its state once; the
  # legend above the paths names every colour the steps use.
  defp timeline_stateful(assigns) do
    # A single path is one card, so its key sits inside it; two paths keep the
    # key above both, where it reads as the figure's.
    assigns = assign(assigns, legend_in_card?: one_path?(assigns.timeline))

    ~H"""
    <figure class="article-figure article-timeline" aria-label={inline(@timeline.title)}>
      <ul :if={@timeline[:legend] && !@legend_in_card?} class="article-timeline-legend">
        <li :for={entry <- @timeline.legend} class={"article-state-" <> state(entry.state)}>
          <span class="article-timeline-legend-mark" aria-hidden="true"></span>
          <span>{inline(entry.label)}</span>
        </li>
      </ul>
      <ol class="article-timeline-paths">
        <li :for={path <- @timeline.paths} class="article-timeline-path">
          <p class="article-timeline-label">{inline(path.label)}</p>
          <ul
            :if={@timeline[:legend] && @legend_in_card?}
            class="article-timeline-legend article-timeline-legend-in-card"
          >
            <li :for={entry <- @timeline.legend} class={"article-state-" <> state(entry.state)}>
              <span class="article-timeline-legend-mark" aria-hidden="true"></span>
              <span>{inline(entry.label)}</span>
            </li>
          </ul>
          <ol class="article-timeline-steps">
            <li :for={step <- path.steps} {step_attrs(step)}>
              <span class="article-timeline-when">{inline(step.when)}</span>
              <span class="article-timeline-text">{inline(step.text)}</span>
            </li>
          </ol>
        </li>
      </ol>
    </figure>
    """
  end

  defp one_path?(%{paths: [_only]}), do: true
  defp one_path?(_timeline), do: false

  defp step_attrs(%{state: step_state}), do: [class: state_class(step_state)]
  defp step_attrs(_step), do: []

  defp stateful?(%{legend: legend}) when is_list(legend), do: legend != []

  defp stateful?(%{paths: paths}),
    do: Enum.any?(paths, &Enum.any?(&1.steps, fn step -> step[:state] end))

  defp state(:hold), do: "hold"
  defp state(:act), do: "act"
  defp state(:back), do: "back"
  defp state(:pay), do: "pay"
  defp state(:receive), do: "receive"
  defp state(_other), do: "neutral"

  defp state_class(value), do: "article-timeline-step article-state-" <> state(value)

  attr :state, :atom, required: true

  @doc false
  # The small mark a state carries beside its colour: money leaving the buyer,
  # money waiting, a deadline the reader has to meet, money coming back.
  def state_icon(assigns) do
    ~H"""
    <svg
      class="article-state-icon"
      viewBox="0 0 24 24"
      aria-hidden="true"
      focusable="false"
      fill="none"
      stroke="currentColor"
      stroke-width="1.7"
      stroke-linecap="round"
      stroke-linejoin="round"
    >
      <%= case @state do %>
        <% :pay -> %>
          <rect x="2.5" y="7" width="12" height="10" rx="1.5" />
          <path d="M2.5 10.5h12" />
          <circle cx="18" cy="12" r="3.5" />
        <% :hold -> %>
          <path d="M7 3h10M7 21h10" />
          <path d="M8.5 3c0 4 7 5 7 9s-7 5-7 9M15.5 3c0 4-7 5-7 9s7 5 7 9" />
        <% :act -> %>
          <circle cx="12" cy="13" r="7.5" />
          <path d="M12 9.5V13l2.5 1.5M9 2h6" />
        <% :back -> %>
          <path d="M20 13H6.5" />
          <path d="M10.5 8.5 6 13l4.5 4.5" />
          <path d="M4 4.5h8.5" />
        <% :receive -> %>
          <rect x="2.5" y="8" width="11" height="11" rx="1.5" />
          <path d="M13.5 13.5H21M18 10.5l3 3-3 3" />
        <% _ -> %>
          <circle cx="12" cy="12" r="5" />
      <% end %>
    </svg>
    """
  end

  attr :compare, :map, required: true

  @doc """
  Two options in one column each, the first column naming the aspect; each
  cell repeats its option's name for the stacked phone layout, where the
  header row is hidden.
  """
  def compare(assigns) do
    ~H"""
    <div class="article-compare">
      <table>
        <thead>
          <tr>
            <td></td>
            <th :for={column <- @compare.columns} scope="col">{inline(column)}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={row <- @compare.rows}>
            <th scope="row">{inline(hd(row))}</th>
            <td :for={{cell, index} <- Enum.with_index(tl(row))}>
              <span class="article-compare-cell-label">{Enum.at(@compare.columns, index)}</span>
              <span class="article-compare-cell-text">{inline(cell)}</span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  attr :marks, :list, required: true

  @doc """
  A checklist whose items each carry a filled mark instead of a number: the
  marks name what to check, not an order. One item per line on a phone, two
  columns from 48rem.
  """
  def marks(assigns) do
    ~H"""
    <ul :if={@marks != []} class="article-marks">
      <li :for={mark <- @marks}>
        <span class="article-mark-icon" aria-hidden="true">
          <.mark_icon name={mark.icon} />
        </span>
        <strong class="article-mark-title">{inline(mark.title)}</strong>
        <span class="article-mark-text">{inline(mark.text)}</span>
      </li>
    </ul>
    """
  end

  attr :name, :atom, required: true

  @doc false
  # One filled mark for a checklist item: a price tag, a delivery van, a
  # basket, a calendar, a firm's document, a payment card or a parcel.
  def mark_icon(assigns) do
    ~H"""
    <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" focusable="false">
      <%= case @name do %>
        <% :price -> %>
          <path d="M2.5 2.5h8.2l10.8 10.8-8.2 8.2L2.5 10.7z" />
          <circle cx="7.4" cy="7.4" r="2.1" fill="var(--paper)" />
        <% :truck -> %>
          <path d="M1.5 5.5h12v10h-12z" />
          <path d="M13.5 9h3.8l4.2 4.2v2.3h-8z" />
          <circle cx="6" cy="18" r="2.3" />
          <circle cx="17.4" cy="18" r="2.3" />
        <% :basket -> %>
          <path d="M2.5 8h19l-2.2 12.5H4.7z" />
          <path
            d="M8 8V5.8a4 4 0 0 1 8 0V8"
            fill="none"
            stroke="currentColor"
            stroke-width="2.2"
          />
        <% :calendar -> %>
          <path d="M2.5 4.5h19v17h-19z" />
          <rect x="5" y="1.8" width="3" height="5" />
          <rect x="16" y="1.8" width="3" height="5" />
          <rect x="5" y="9" width="14" height="2.2" fill="var(--paper)" />
        <% :document -> %>
          <path d="M4.5 1.8h9l6 6v14.4h-15z" />
          <rect x="7.5" y="11" width="9" height="2.2" fill="var(--paper)" />
          <rect x="7.5" y="15" width="6.5" height="2.2" fill="var(--paper)" />
        <% :card -> %>
          <rect x="1.8" y="4.5" width="20.4" height="15" rx="2" />
          <rect x="1.8" y="8" width="20.4" height="3.2" fill="var(--paper)" />
          <rect x="4.8" y="14" width="6.4" height="2.2" fill="var(--paper)" />
        <% :parcel -> %>
          <path d="M2.5 7 12 2.6 21.5 7v10L12 21.4 2.5 17z" />
          <path
            d="M2.5 7 12 11.2 21.5 7M12 11.2v10.2"
            fill="none"
            stroke="var(--paper)"
            stroke-width="1.6"
          />
        <% _other -> %>
          <circle cx="12" cy="12" r="8" />
      <% end %>
    </svg>
    """
  end

  attr :rows, :list, required: true

  @doc """
  A scale as rows: each row carries its label, a track that fills towards the
  worn end and the definition on the same row. Text, not a drawing, so a screen
  reader reads every definition with its label.
  """
  def scale_rows(assigns) do
    ~H"""
    <ul :if={@rows != []} class="article-scale-rows">
      <li :for={row <- @rows}>
        <strong class="article-scale-rows-label">{inline(row.label)}</strong>
        <span class="article-scale-rows-track" aria-hidden="true">
          <span
            class="article-scale-rows-fill"
            style={"inline-size: #{round(row.level * 100 / 7)}%"}
          ></span>
        </span>
        <span class="article-scale-rows-text">{inline(row.text)}</span>
      </li>
    </ul>
    """
  end

  attr :basket, :map, required: true

  @doc """
  The basket as a sum: the product and its delivery, each with its number, and
  the total to pay under a rule. Every number comes from the page's read.
  """
  def basket(assigns) do
    ~H"""
    <figure class="article-figure article-basket">
      <ul class="article-basket-rows">
        <li :for={row <- @basket.rows} class={row[:dashed] && "article-basket-conditional"}>
          <span class="article-basket-label">{inline(row.label)}</span>
          <strong class="article-basket-value">{inline(row.value)}</strong>
          <span :if={row[:note]} class="article-basket-note">{inline(row.note)}</span>
        </li>
      </ul>
      <p class="article-basket-total">
        <span class="article-basket-label">{inline(@basket.total.label)}</span>
        <strong class="article-basket-value">{inline(@basket.total.value)}</strong>
      </p>
      <figcaption :if={@basket[:caption]} class="article-basket-caption">
        {inline(@basket.caption)}
      </figcaption>
    </figure>
    """
  end

  attr :steps, :list, required: true

  @doc """
  Numbered steps in a row on a wide screen, stacking on a phone.
  """
  def steps(assigns) do
    ~H"""
    <ol :if={@steps != []} class={["article-steps", "article-steps-#{min(length(@steps), 5)}"]}>
      <li :for={{step, number} <- Enum.with_index(@steps, 1)}>
        <span class="article-step-number" aria-hidden="true">{number}</span>
        <strong class="article-step-title">{inline(step.title)}</strong>
        <span class="article-step-text">{inline(step.text)}</span>
      </li>
    </ol>
    """
  end

  attr :photos, :map, required: true

  @doc """
  Photographs the page shows as they are, one or two in a row and full width on
  a phone: each item's `src`, its `alt` text, the caption's short lines and the
  credit the licence asks for. A photograph is never a drawing: it carries the
  picture itself, with the credit under it. An item with several files gives
  them as `srcset` and `sizes`; its own `width` and `height` keep the column
  from jumping before the picture arrives.
  """
  def photos(assigns) do
    ~H"""
    <figure :if={@photos.items != []} class={photos_class(@photos)} style={@photos[:style]}>
      <div class={["article-photos-row", length(@photos.items) > 1 && "article-photos-pair"]}>
        <img
          :for={item <- @photos.items}
          src={item.src}
          srcset={item[:srcset]}
          sizes={item[:sizes]}
          width={item[:width]}
          height={item[:height]}
          alt={item.alt}
          loading={item[:loading] || "lazy"}
          fetchpriority={item[:fetchpriority]}
          decoding="async"
        />
      </div>
      <figcaption>
        <ul class="article-photos-caption">
          <li :for={line <- @photos.caption}>{inline(line)}</li>
        </ul>
        <p :if={@photos[:credit]} class="article-photos-credit">{inline(@photos.credit)}</p>
      </figcaption>
    </figure>
    """
  end

  attr :flow, :map, required: true

  @doc """
  The money's path as coloured panels joined by arrows, one under the other on
  a phone: each panel's label, one line of what happens, and the colour its
  state means. A panel whose holder is a named company shows that company's own
  mark as its figure, on the panel's surface. The closing note sits under the
  panels.
  """
  def flow(assigns) do
    ~H"""
    <figure class="article-figure article-flow" aria-label={inline(@flow.title)}>
      <ol class={[
        "article-flow-steps",
        Enum.any?(@flow.steps, & &1[:brand]) && "article-flow-steps-brand"
      ]}>
        <li
          :for={step <- @flow.steps}
          class={["article-flow-step", "article-state-" <> state(step.state)]}
        >
          <.flow_head :if={step[:drawing]} kind={step[:drawing]} />
          <.brand_mark :if={step[:brand]} src={step.brand} size={:panel} />
          <span class="article-flow-head">
            <.state_icon :if={!step[:drawing]} state={step.state} />
            <span class="article-flow-label">{inline(step.label)}</span>
          </span>
          <span class="article-flow-text">{inline(step.text)}</span>
        </li>
      </ol>
      <figcaption :if={@flow[:note]} class="article-flow-note">{inline(@flow.note)}</figcaption>
    </figure>
    """
  end

  attr :kind, :atom, default: nil

  # The head of a flow panel: the buyer's hand with its banknote or the
  # seller's hand with the money in it. Filled shapes in the guide's inks, no
  # lettering, so the panel's own words stay the only text. A panel held by a
  # named company shows its mark instead; the state icon still names the state.
  defp flow_head(assigns) do
    ~H"""
    <svg
      class="article-flow-head-drawing"
      viewBox="0 0 96 84"
      aria-hidden="true"
      focusable="false"
    >
      <%= case @kind do %>
        <% :hand_pay -> %>
          <rect class="fh-ink" x="26" y="2" width="44" height="20" rx="2" />
          <rect class="fh-paper" x="30" y="5" width="36" height="14" rx="1" />
          <circle class="fh-ink" cx="48" cy="12" r="4" />
          <path class="fh-arrow" d="M48 26v10M42 31l6 6 6-6" />
          <.palm />
        <% :hand_receive -> %>
          <.palm />
          <rect
            class="fh-ink"
            x="28"
            y="40"
            width="40"
            height="17"
            rx="2"
            transform="rotate(-8 48 48)"
          />
          <rect
            class="fh-paper"
            x="33"
            y="43"
            width="30"
            height="11"
            rx="1"
            transform="rotate(-8 48 48)"
          />
          <circle class="fh-ink" cx="48" cy="48" r="3.5" />
      <% end %>
    </svg>
    """
  end

  attr :cases, :map, required: true

  @doc """
  Two or more cases in their own colour: a title, then each aspect as a short
  label over its one text. One row on a wide screen, stacked on a phone. A
  sentence that explains a row for every case goes in `explanation`, under
  the cards, so a row stays short enough to read on a phone.
  """
  def cases(assigns) do
    ~H"""
    <div class="article-cases">
      <section
        :for={one <- @cases.cases}
        class={["article-case", "article-tone-" <> tone(one.tone)]}
      >
        <h3 class="article-case-title">{inline(one.title)}</h3>
        <dl class="article-case-lines">
          <div :for={line <- one.lines}>
            <dt>{inline(line.label)}</dt>
            <dd>{inline(line.text)}</dd>
          </div>
        </dl>
      </section>
    </div>
    <p :if={@cases[:explanation]} class="article-cases-note">{inline(@cases.explanation)}</p>
    """
  end

  attr :spread, :map, required: true

  @doc """
  One bar split between its rows, with the same rows as a legend under it: the
  bar is decorative, the legend carries every label, figure and link as text.
  """
  def spread(assigns) do
    ~H"""
    <figure class="article-figure article-spread">
      <p :if={@spread[:total]} class="article-spread-total">{inline(@spread.total)}</p>
      <div class="article-spread-bar" aria-hidden="true">
        <span
          :for={row <- @spread.rows}
          class={["article-spread-segment", "article-tone-" <> tone(row.tone)]}
          style={"flex-grow: #{share(row.share)}"}
        ></span>
      </div>
      <ul class="article-spread-legend">
        <li :for={row <- @spread.rows}>
          <span
            class={["article-spread-swatch", "article-tone-" <> tone(row.tone)]}
            aria-hidden="true"
          ></span>
          <span class="article-spread-label">{inline(row.label)}</span>
          <strong class="article-spread-value">{inline(row.value)}</strong>
        </li>
      </ul>
      <figcaption :if={@spread[:note]} class="article-spread-note">{inline(@spread.note)}</figcaption>
    </figure>
    """
  end

  attr :tally, :map, required: true

  @doc """
  A count times a rate as one large line beside a drawn stack of cards, with
  the reason under it. `spoken` is the same sum as one sentence for a screen
  reader, in place of the signs.
  """
  def tally(assigns) do
    ~H"""
    <figure class="article-figure article-tally">
      <div class="article-tally-stack" aria-hidden="true">
        <svg class="article-tally-brick" viewBox="0 0 96 84" focusable="false">
          <rect class="article-brick-body" x="10" y="16" width="66" height="58" rx="3" />
          <path
            class="article-brick-edge"
            d="M10 24h66M10 32h66M10 40h66M10 48h66M10 56h66M10 64h66"
          />
          <rect class="article-brick-side" x="76" y="16" width="10" height="58" rx="2" />
          <rect class="article-brick-top" x="14" y="9" width="58" height="8" rx="2" />
        </svg>
        <span :if={@tally[:tag]} class="article-tally-tag">{inline(@tally.tag)}</span>
      </div>
      <p class="article-tally-line" aria-label={@tally[:spoken]}>
        <span class="article-tally-count">{inline(@tally.count)}</span>
        <span class="article-tally-op" aria-hidden="true">×</span>
        <span class="article-tally-rate">{inline(@tally.rate)}</span>
        <span class="article-tally-op" aria-hidden="true">=</span>
        <strong class="article-tally-total">{inline(@tally.total)}</strong>
      </p>
      <figcaption :if={@tally[:caption]} class="article-tally-caption">
        {inline(@tally.caption)}
      </figcaption>
    </figure>
    """
  end

  # A hero keeps its own class; every other photo figure renders exactly the
  # class it always did, so no page that already has photos changes.
  defp photos_class(%{class: class}), do: "article-photos " <> class
  defp photos_class(%{hero: true}), do: "article-photos article-photos-hero"
  defp photos_class(%{half: true}), do: "article-photos article-photos-half"
  defp photos_class(_photos), do: "article-photos"

  defp share(value) when is_number(value) and value >= 0, do: to_string(value)
  defp share(_none), do: "1"

  defp tone(:warn), do: "warn"
  defp tone(:right), do: "right"
  defp tone(:a), do: "a"
  defp tone(:b), do: "b"
  defp tone(:c), do: "c"
  defp tone(other), do: state(other)

  @doc false
  # A block's text with its inline markup as HTML, escaped. Only the article's
  # own prose and its formatted lines go through it: a name, a set or a
  # product that came from the catalogue is interpolated as plain text, so a
  # bracket in it cannot become a link inside a link.
  def inline(text) do
    text
    |> ArticleText.segments()
    |> Enum.map_join(&segment/1)
    |> raw()
  end

  defp segment({:text, text}), do: escape(text)
  defp segment({:bold, text}), do: "<strong>" <> escape(text) <> "</strong>"

  defp segment({:link, label, url}),
    do: ~s(<a href=") <> escape(url) <> ~s(">) <> escape(label) <> "</a>"

  defp escape(value), do: value |> html_escape() |> Phoenix.HTML.safe_to_string()

  @doc """
  Runs a page's article-side work under the region's language: the data,
  prose, labels and search metadata that the article shows are computed in
  `fun`, so their `gettext` calls are the article's language whatever the
  visitor chose. The chrome around the article stays in the visitor's
  language.

  An article's template renders inside `article_language/1` and is therefore
  covered; anything the LiveView computes earlier (`mount`, `handle_params`,
  the assigns a page derives before rendering) must run in this.
  """
  @spec article_locale(map(), (-> result)) :: result when result: term()
  def article_locale(%{language: language}, fun) do
    Gettext.with_locale(TcgCheapWeb.Gettext, language, fun)
  end

  attr :region, :map, required: true
  slot :inner_block, required: true

  @doc """
  An article's part of a page, rendered under the region's language whatever
  the visitor chose: its prose, kicker, prices and dates are the article's,
  while the chrome around it keeps the visitor's language.

  The slot renders inside `Gettext.with_locale/3`, so every `gettext` call in
  it is the article's language; HEEx renders slots lazily, so the wrapper is
  what makes the language rule true for the three pages whose prose is a
  template of `gettext` calls, not only for an article module.

  It walks LiveView's private render tree (the comment on
  `article_locale_rendered/2` names what it relies on), which a LiveView minor
  upgrade may change: after one, open an article page with another language
  chosen and use it once. An unknown shape raises with this module named, and
  a LiveComponent in the slot is refused, instead of rendering the visitor's
  language.
  """
  def article_language(assigns) do
    ~H"""
    {article_locale_rendered(@region.language, render_slot(@inner_block))}
    """
  end

  # The slot stays a structured render. Flattening it to a string (to_iodata)
  # would put the language right and drop the stream metadata and change
  # tracking of everything inside it, so every later diff would resend the
  # whole article and `reset: true` could no longer clear a stream. Wrapping
  # each rendered part's dynamic function in `with_locale/3` instead keeps the
  # tree the engine diffs, with the article's language set while its
  # expressions run, on the first render and on every later one.
  defp article_locale_rendered(language, %Phoenix.LiveView.Rendered{} = rendered) do
    %{rendered | dynamic: fn changed? -> localized(language, rendered.dynamic, [changed?]) end}
  end

  defp article_locale_rendered(language, %Phoenix.LiveView.Comprehension{} = comprehension) do
    entries = Enum.map(comprehension.entries, fn entry -> localized_entry(language, entry) end)

    %{comprehension | entries: entries}
  end

  # Every other part of a dynamic list is iodata (or nil) that HEEx already
  # evaluated inside a wrapped closure: a binary, a nested list or an integer.
  defp article_locale_rendered(_language, value)
       when is_binary(value) or is_list(value) or is_nil(value) or is_integer(value),
       do: value

  defp article_locale_rendered(_language, %Phoenix.LiveView.Component{}) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.article_language/1 cannot render a LiveComponent " <>
            "inside an article slot: a component renders outside the slot's dynamic closure, " <>
            "so the article's language cannot be set while it runs. Use a function component instead."
  end

  defp article_locale_rendered(_language, value) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.article_locale_rendered/2 met an unexpected render " <>
            "shape, #{inspect(value)}. LiveView's render tree changed; check this wrapper " <>
            "against the installed phoenix_live_view version."
  end

  # A comprehension entry's render function has its own arity; wrap it so the
  # language is set while it runs, not only while the outer slot rendered.
  defp localized_entry(language, {key, vars, render}) when is_function(render, 2) do
    {key, vars,
     fn vars_changed, track_changes? ->
       localized(language, render, [vars_changed, track_changes?])
     end}
  end

  defp localized_entry(_language, entry) do
    raise ArgumentError,
          "TcgCheapWeb.ArticleComponents.localized_entry/2 met an unexpected comprehension " <>
            "entry, #{inspect(entry)}. LiveView's render tree changed; check this wrapper " <>
            "against the installed phoenix_live_view version."
  end

  defp localized(language, render, args) do
    Gettext.with_locale(TcgCheapWeb.Gettext, language, fn ->
      apply(render, args)
      |> Enum.map(&article_locale_rendered(language, &1))
    end)
  end

  attr :notice, :map, required: true

  @doc """
  The notice of a page on a topic another region has in the chosen language
  (`TcgCheapWeb.Article.notice/3`): one sentence in the chosen language. It
  names the language the page is written in, then names the chosen language
  before the same page's title there, which is the link and carries its
  `lang` and `hreflang`.
  """
  def language_notice(assigns) do
    ~H"""
    <aside id="article-language" class="region-hint article-language">
      <p>
        {gettext("Ten artykuł jest %{article_language}. %{link_language}:",
          article_language: @notice.article_language,
          link_language: @notice.link_language
        )}
        <a
          id="article-language-link"
          href={@notice.path}
          hreflang={@notice.hreflang}
          lang={@notice.language}
        >{@notice.label}</a>
      </p>
    </aside>
    """
  end
end
