defmodule TcgCheapWeb.BrowseLive.Banners do
  @moduledoc "The banners that open the buying guide's lists: a set page's top and the whole guide's numbers for sealed products and singles."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.BrowseLive.ChaseBanners
  import TcgCheapWeb.OfferComponents, only: [cards_delivery_note: 2, delivery_tile: 1]

  alias TcgCheapWeb.{Format, Paths, Region, RegionText, SEO}

  attr :name, :string, required: true
  attr :logo_url, :string, default: nil
  attr :close, :string, required: true

  # The set's logo carries its name, so the name is only visible without one;
  # with a logo it stays in the heading's text for screen readers and search.
  defp set_title(assigns) do
    ~H"""
    <div class="set-title">
      <h1 id="guide-title">
        <img :if={@logo_url} src={@logo_url} alt="" class="set-logo" />
        <span :if={@logo_url} class="sr-only">{@name}</span>
        <%= if !@logo_url do %>
          {@name}
        <% end %>
      </h1>
      <.link
        id="set-close"
        patch={@close}
        class="set-close"
        aria-label={gettext("Zamknij set i wyczyść filtry")}
      >
        <.fluent_icon name={:dismiss} />
      </.link>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :page, :map, required: true
  attr :close, :string, required: true
  attr :cards_href, :string, default: "#product-cards"
  attr :singles?, :boolean, default: false

  attr :shops?, :boolean,
    required: true,
    doc: "shops sell singles in the region (`Region.singles?/1`), so cards have their prices"

  # A set page's top: the set's most valuable card, what pulling it from packs
  # costs on average against buying it, and the next three cards the same way;
  # a set without card prices shows its single booster instead, or its cheapest
  # pre-order while the set is not out and the booster cannot be ordered.
  def set_intro(assigns) do
    set = assigns.page.set

    assigns =
      assign(assigns,
        logo_url: set && set.logo_url,
        # The cards' prices are the region's shops' and Cardmarket's in its currency.
        top_cards: if(set && assigns.shops?, do: set.top_cards, else: []),
        card_count: if(set, do: set.card_count, else: 0)
      )

    ~H"""
    <section id="set-intro" class="guide-intro set-intro" aria-labelledby="guide-title">
      <.set_title name={@name} logo_url={@logo_url} close={@close} />
      <%= cond do %>
        <% @singles? and @shops? -> %>
          <.set_singles
            singles={@page.set && @page.set.singles}
            top={List.first(@top_cards)}
            cards_href={@cards_href}
          />
        <% @top_cards != [] -> %>
          <.set_chase
            top={hd(@top_cards)}
            next={tl(@top_cards)}
            pulled?={!@page.set.promo?}
            borrowed?={@page.set.pull_rates != nil && @page.set.pull_rates.borrowed_from != nil}
            booster={@page.booster}
            count={@card_count}
            cards_href={@cards_href}
          />
        <% @page.preorder || @page.booster -> %>
          <.set_booster
            booster={@page.preorder || @page.booster}
            releases_on={@page.releases_on}
            set={@page.set}
            cardmarket={@page.cardmarket}
            count={@card_count}
            cards_href={@cards_href}
          />
        <% true -> %>
          <%= if @card_count > 0 do %>
            <div id="set-chase" class="set-chase set-chase-empty">
              <.chase_foot count={@card_count} priced?={false} href={@cards_href} />
            </div>
          <% else %>
            <p id="guide-promise">{Enum.join(SEO.Expansion.answer(@name, @page), " ")}</p>
          <% end %>
      <% end %>
    </section>
    """
  end

  attr :filters, :map, required: true

  # The list without an expansion opens with our title and promise where a set
  # page has its logo, then the search: the home page carries today's deals and
  # numbers, so the list itself starts with what it lists.
  def site_intro(assigns) do
    ~H"""
    <section id="set-intro" class="guide-intro set-intro" aria-labelledby="guide-title">
      <div class="set-title site-title">
        <div class="site-title-text">
          <%!-- The card list's own question, as the products list asks its own. --%>
          <h1 id="guide-title">
            {if(@filters.mode == :cards,
              do: gettext("Ile kosztuje ta karta?"),
              else: gettext("Czy to dobra cena?")
            )}
          </h1>
          <p id="guide-promise">
            {cond do
              @filters.mode != :cards ->
                RegionText.products_promise()

              # The all-cards scope lists cards no shop has, so its promise
              # stays neutral; the shops scope keeps the shops' own sentence.
              Map.get(@filters, :shops_only) ->
                RegionText.cards_answer()

              true ->
                gettext("Angielskie karty Pokémon TCG z ceną z Cardmarket.")
            end}
            <.link
              :if={@filters.mode == :cards}
              id="guide-deck"
              navigate={Paths.page(:deck_price)}
            >{gettext("Policz całą talię")}</.link>
          </p>
        </div>
      </div>
    </section>
    """
  end

  attr :singles, :map, default: nil
  attr :top, :map, default: nil
  attr :cards_href, :string, required: true

  # The singles banner: the set's best deal in the region's shops against its
  # Cardmarket trend, then what the set's singles market looks like in numbers.
  # An expansion without a card set (sealed products only) has no banner.
  def set_singles(%{singles: nil} = assigns), do: ~H""

  def set_singles(assigns) do
    assigns =
      assigns
      |> assign(singles_banner(assigns.singles))
      |> assign(:facts, singles_facts(assigns.singles, assigns.top))
      |> assign(:deal_text, assigns.singles.deal && singles_deal(assigns.singles.deal))

    ~H"""
    <div
      id="set-chase"
      class={["set-chase", !@singles.deal && "set-chase-empty"]}
      data-track-context
      data-track-placement="banner"
      data-track-card={@singles.deal && @singles.deal.card.id}
      data-track-card-name={@singles.deal && @singles.deal.card.name}
    >
      <%= if deal = @singles.deal do %>
        <.link
          class="set-chase-art"
          navigate={@deal_text.path}
          data-track="card_clicked"
          tabindex="-1"
          aria-hidden="true"
        >
          <.chase_art top={deal} hero?={true} />
        </.link>
        <div class="set-chase-head">
          <p class="set-chase-kicker">
            {@deal_text.kicker}
          </p>
          <h2 class="set-chase-name">
            <.link
              navigate={@deal_text.path}
              data-track="card_clicked"
            >{@deal_text.name}</.link>
          </h2>
          <p class="set-chase-meta">
            {@deal_text.identity}
          </p>
        </div>
        <div class="set-chase-pair">
          <p id="set-chase-pull" class="set-chase-side set-chase-pull">
            <span class="set-chase-label">{@deal_text.trend_label}</span>
            <strong>{@deal_text.trend}</strong>
            <span class="set-chase-detail">{@deal_text.trend_note}</span>
          </p>
          <.link
            id="set-chase-buy"
            class="set-chase-side set-chase-buy"
            navigate={@deal_text.path}
            data-track="card_clicked"
          >
            <span class="set-chase-label">{@deal_text.buy_label}</span>
            <strong>{@deal_text.price}</strong>
            <span class="set-chase-detail">{@deal_text.source}</span>
          </.link>
        </div>
      <% end %>
      <ul
        id="set-singles-facts"
        class="set-chase-facts set-chase-facts-fill"
      >
        <%= for fact <- @facts do %>
          <li {fact.attrs}>
            <strong>{fact.value}</strong>
            <span>{fact.label}</span>
          </li>
        <% end %>
      </ul>
      <p class="set-chase-foot">
        <span>{@foot}</span>
        <a href={@cards_href}>{gettext("Zobacz karty")}</a>
      </p>
    </div>
    """
  end

  @doc """
  A set's singles banner as the page states it: whether its cards are all
  priced without delivery and one shop sells them (`bare?`), that shop's
  delivery in a figure of its own when so (`delivery_tile`), and the line
  under the figures on delivery.
  """
  @spec singles_banner(map()) :: %{
          bare?: boolean(),
          delivery_tile: {String.t(), String.t()} | nil,
          foot: String.t()
        }
  def singles_banner(singles) do
    # Where no singles shop is at home, or every in-stock card of the set is
    # priced without delivery and one shop sells them all (`bare?`), the set
    # states that shop's delivery in a figure of its own in place of a count
    # of zero cards cheaper than Cardmarket; without the figure the foot
    # carries the delivery. A count of zero is never shown.
    bare? = !Region.own_singles?(Region.current()) or singles.bare?
    tile = set_delivery_tile(singles, bare?)

    %{
      bare?: bare?,
      delivery_tile: tile,
      foot:
        if(tile, do: nil, else: cards_delivery_note(singles.shops, bare?)) ||
          RegionText.singles_prices_note(bare?)
    }
  end

  @doc "The set's cards in stock of all, as its banner states them."
  @spec cards_in_stock_label(map()) :: String.t()
  def cards_in_stock_label(singles),
    do: gettext("z %{cards} na stanie w sklepach", cards: Format.cards_of(singles.total))

  @doc "What the set's price covers, as its banner states it."
  @spec set_price_label() :: String.t()
  def set_price_label, do: gettext("cały set na Cardmarket")

  @doc "The set's most valuable card, as its banner states it."
  @spec top_card_label(map()) :: String.t()
  def top_card_label(top), do: gettext("najcenniejsza: %{card}", card: top.card.name)

  @doc "How many of the set's cards undercut Cardmarket."
  @spec cheaper_label() :: String.t()
  def cheaper_label, do: gettext("taniej niż na Cardmarket")

  @doc """
  The banner's figures in the page's order, each with its value, its label
  and the attributes its list item takes on the page: how many of the set's
  cards are in stock, what the whole set costs, its most valuable card, the
  delivery of the one shop that sells them all, and how many cards undercut
  Cardmarket.
  """
  @spec singles_facts(map(), map() | nil) :: [
          %{attrs: map(), value: String.t(), label: String.t()}
        ]
  def singles_facts(singles, top) do
    %{delivery_tile: tile} = singles_banner(singles)

    [
      %{
        attrs: %{},
        value: Format.number(singles.in_stock),
        label: cards_in_stock_label(singles)
      },
      singles.set_price &&
        %{
          attrs: %{class: extra_class(tile)},
          value: Format.about(singles.set_price),
          label: set_price_label()
        },
      top && %{attrs: %{}, value: Format.price(top.price), label: top_card_label(top)},
      tile && delivery_fact(tile),
      singles.cheaper > 0 &&
        %{
          attrs: %{class: extra_class(singles.set_price)},
          value: Format.number(singles.cheaper),
          label: cheaper_label()
        }
    ]
    |> Enum.filter(&is_map/1)
  end

  @doc """
  The set's best deal, as its banner states it: the kicker, the card's name
  and identity, its Cardmarket trend with the delivery note, and the price
  the shop sells it for.
  """
  @spec singles_deal(map()) :: %{
          kicker: String.t(),
          name: String.t(),
          path: String.t(),
          identity: String.t(),
          trend_label: String.t(),
          trend: String.t(),
          trend_note: String.t(),
          buy_label: String.t(),
          price: String.t(),
          source: String.t()
        }
  def singles_deal(deal) do
    %{
      kicker: gettext("Najlepsza okazja w secie"),
      name: deal.card.name,
      path: Paths.localize(deal.path),
      identity: chase_identity(deal.card),
      trend_label: gettext("Na Cardmarket"),
      trend: Format.price(deal.trend),
      trend_note: RegionText.cardmarket_card_delivery(deal.abroad_only?),
      buy_label: gettext("Kupisz ją za"),
      price: Format.price(deal.price),
      source: chase_source({:shop, deal})
    }
  end

  defp delivery_fact({value, label}),
    do: %{attrs: %{id: "set-singles-delivery"}, value: value, label: label}

  defp extra_class(nil), do: ""
  defp extra_class(_present), do: "set-chase-fact-extra"

  defp set_delivery_tile(singles, true) do
    case singles do
      %{cheaper: 0, shops: [shop]} -> delivery_tile(shop)
      _mixed_or_other -> nil
    end
  end

  defp set_delivery_tile(_singles, false), do: nil
end
