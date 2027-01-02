defmodule TcgCheapWeb.SingleLive do
  @moduledoc """
  A single English card, its delivered reference and the current offers of
  the region's shops, in its currency. A region where no shop sells singles
  (`Region.singles?/1`) shows the card's Cardmarket trend instead.
  """
  use TcgCheapWeb, :live_view
  use Gettext, backend: TcgCheapWeb.Gettext
  import TcgCheapWeb.ListingComponents
  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.PriceAlert, only: [price_alert: 1]
  import TcgCheapWeb.PriceChart
  import TcgCheapWeb.SiteComponents
  import TcgCheapWeb.VerdictComponents

  alias TcgCheap.Cards
  alias TcgCheap.Cards.{Expensive, History}
  alias TcgCheap.Sealed.{Market, SetPage}

  alias TcgCheapWeb.{
    Analytics,
    CardText,
    Format,
    Paths,
    PriceAlert,
    Region,
    RegionText,
    SEO,
    VisitorLocation
  }

  defmodule NotFound do
    @moduledoc false
    defexception message: "card not found", plug_status: 404
  end

  @impl true
  def mount(%{"slug" => set, "card_slug" => slug}, _session, socket) do
    case Cards.Guide.find(set, slug) do
      {:ok, card, name, path} ->
        region = socket.assigns.region
        market = region.market
        shops? = Region.singles?(region)
        page = Cards.Guide.page(card, name, Paths.localize(path), market)
        seo = SEO.Single.metadata(page)
        groups = Enum.group_by(page.offers, &group/1)
        primary = Cards.Guide.primary(page)
        badge = card_badge(page)

        # The euro's rate in the region's currency, behind its Cardmarket
        # prices and their rate note.
        euro_rate = page.rate
        stamped = Cards.Guide.stamped_prices(page)

        {:ok,
         socket
         |> assign(
           primary: primary,
           # The lowest price of any printing, as the page's description gives it.
           lowest: Cards.Guide.cheapest_answer(page),
           # It is another printing's than the verdict's: the page says which print
           # the verdict is about, and does not call its price the cheapest.
           lower_print?: Cards.Guide.lower_print?(page),
           page: page,
           shops?: shops?,
           # The badge its preview draws too.
           badge: badge,
           no_price?: no_price?(primary, badge),
           # The answer's print, unless the badge itself names it, and the
           # condition its shop states.
           print: answer_print(page, primary),
           # The verdict is about one printing; a cheaper other one is named.
           cheaper_line: cheaper_printing_line(page),
           # A card with a shop at home, or none in stock, keeps the delivery in
           # its offers' prices; the others are priced without (`Guide.for_card/2`).
           with_delivery?: !page.abroad_only?,
           euro_rate: euro_rate,
           # Without a shop to buy from the Cardmarket trend is the answer.
           trend:
             if(!shops? or (page.abroad_only? and !primary.cheapest),
               do: regional_trend(page.price, primary.variant, euro_rate, market)
             ),
           ordinary_trend: Cards.Guide.ordinary_trend(page),
           stamped: stamped,
           # Beside a stamped version's price, the ordinary one says it is one.
           # A reverse holo's is named by its print already.
           ordinary?: stamped != [] and primary.variant == :normal,
           selling_path: Paths.page_path(region, {:article, :where_to_sell}),
           booster:
             SetPage.booster(
               card.tcgdex_set.cardmarket_expansion_id,
               name,
               DateTime.utc_now(),
               market
             ),
           versions:
             if(primary.cheapest || !shops?,
               do: [],
               else: Cards.Guide.in_stock_versions(card, market)
             ),
           history: History.of(card, primary.variant, euro_rate, market),
           seo: seo,
           page_title: seo.page_title,
           # An old card's trend mixes conditions and graded copies; the page
           # says so beside it.
           old_card?: Expensive.old_card?(card),
           counts: Map.new(groups, fn {k, v} -> {k, length(v)} end)
         )
         |> VisitorLocation.assign_location()
         |> PriceAlert.assign_price_alert(page)
         |> stream(:raw, Map.get(groups, :raw, []))
         |> stream(:unavailable, Map.get(groups, :unavailable, []))
         |> stream(:graded, Map.get(groups, :graded, []))
         |> stream(:graded_out, Map.get(groups, :graded_out, []))
         |> track_view(page, primary)}

      :error ->
        raise NotFound
    end
  end

  @impl true
  def handle_params(_params, uri, socket) do
    # Live navigation does not run the HTTP canonical plug.
    if URI.parse(uri).path == socket.assigns.page.path do
      {:noreply, socket}
    else
      {:noreply, push_navigate(socket, to: socket.assigns.page.path)}
    end
  end

  defp answer_print(page, %{cheapest: offer} = primary) do
    print =
      cond do
        Cards.Guide.misread_unknown?(page, primary) -> nil
        offer -> print_label(offer, page.card)
        true -> card_variant_label(primary.variant)
      end

    case Enum.reject([print, offer && condition_label(offer.condition)], &is_nil/1) do
      [] -> nil
      terms -> join_terms(terms)
    end
  end

  # Said once: not where the badge already does. A patterned print has a
  # sentence of its own.
  defp no_price?(%{reference: nil, variant: variant}, badge) when variant != :special,
    do: badge.label != single_verdict_label(:unknown)

  defp no_price?(_primary, _badge), do: false

  # Once per visit to the page: a reconnect mounts it again.
  defp track_view(socket, page, primary) do
    if connected?(socket) and get_connect_params(socket)["_mounts"] == 0,
      do: Analytics.track(socket, "card_viewed", viewed_properties(page, primary)),
      else: socket
  end

  defp viewed_properties(%{card: card} = page, primary) do
    %{
      card: card.id,
      card_name: card.name,
      card_number: card.number,
      rarity: card.rarity,
      expansion_name: page.expansion_name,
      variant: primary.variant,
      verdict: primary.verdict,
      cheapest_price: primary.cheapest && Decimal.to_float(primary.cheapest.price),
      cheapest_shop: primary.cheapest && primary.cheapest.shop,
      offer_count: length(page.offers),
      in_stock_count: Enum.count(page.offers, & &1.in_stock)
    }
  end

  # What a Cardmarket trend is of, beside it.
  defp trend_basis(print),
    do:
      gettext(
        "trend na Cardmarket, bez dostawy · wersja: %{print} · wszystkie języki i stany kart",
        print: card_variant_label(print)
      )

  # The variant's Cardmarket trend in the region's currency, without delivery.
  defp regional_trend(price, variant, euro_rate, market) do
    trend = if variant == :reverse, do: price && price.trend_holo, else: price && price.trend
    Market.in_market(trend, euro_rate, market)
  end

  # Where no singles shop is at home, prices are the shops' without delivery.
  # A card older than the Sword & Shield era: its trend mixes copies in
  # different condition and graded ones, as the most expensive cards page says.
  # This page shows the card's own trend, so its sentence carries the caveat
  # alone, without the ranking's claim about which cards get today's prices.
  defp old_card_note(assigns) do
    ~H"""
    <p id="single-old-card" class="guide-note">
      {CardText.old_card_note()}
    </p>
    """
  end

  # The prices of the card's stamped versions, under its own.
  attr :versions, :list, required: true
  attr :card, :any, required: true

  defp stamped_prices(assigns) do
    ~H"""
    <div :if={@versions != []} id="single-stamped" class="verdict-stamped">
      <p :for={version <- @versions} class="verdict-cardmarket">
        <.cardmarket_price
          price={version.price}
          href={cardmarket_url(version.cardmarket_id)}
          placement="single_stamped"
          cardmarket_id={version.cardmarket_id}
          card={@card}
        /><span>{CardText.stamp_label(version.stamp)} · {gettext("trend na Cardmarket, bez dostawy")}</span>
      </p>
      <p class="guide-note">{CardText.stamp_note()}</p>
    </div>
    """
  end

  defp ordinary_caption(caption, true), do: gettext("zwykła karta") <> " · " <> caption
  defp ordinary_caption(caption, false), do: caption

  # Whoever prices one card of a deck can price the rest of it at once.
  defp deck_link(assigns) do
    ~H"""
    <.link id="single-deck" class="verdict-more-link" navigate={Paths.page(:deck_price)}>{gettext(
      "Policz całą talię"
    )}</.link>
    """
  end

  defp card_method(true), do: RegionText.card_method()

  defp card_method(false),
    do:
      gettext(
        "Cena sklepu to cena karty bez dostawy, którą sklep podaje kupującym z tego kraju. Dostawę podajemy przy każdej ofercie, bo kupuje się zwykle wiele kart w jednej paczce. Porównujemy ją z ceną na Cardmarket bez wysyłki: dobra cena jest co najmniej 5% niższa, normalna – najwyżej 10% wyższa, wyższa – drogo."
      )

  defp group(%{grading: grade, in_stock: false}) when is_binary(grade), do: :graded_out
  defp group(%{grading: grade}) when is_binary(grade), do: :graded
  defp group(%{in_stock: true}), do: :raw
  defp group(_), do: :unavailable

  defp reference_line(price, variant, market) do
    trend = if variant == :reverse, do: price && price.trend_holo, else: price && price.trend
    delivered = Cards.Reference.delivered_eur(trend, market)

    if delivered do
      shipping = Cards.Reference.shipping_eur(trend, market)

      source = shipping_source(Cards.Reference.shipping_method(trend, market))

      gettext("Trend Cardmarket %{trend} + wysyłka %{shipping} (%{source})",
        trend: Format.eur(trend),
        shipping: Format.eur(shipping),
        source: source
      )
    end
  end

  defp shipping_source(:letter), do: gettext("list")
  defp shipping_source(:tracked_letter), do: gettext("list śledzony")
  defp shipping_source(:insured_letter), do: gettext("list ubezpieczony")
  defp shipping_source(:tracked_parcel), do: gettext("paczka śledzona")
  defp shipping_source(:insured_parcel), do: gettext("paczka ubezpieczona")

  defp shipping_source(:insured_courier_estimate),
    do: gettext("szacunek: paczka kurierska z pełnym ubezpieczeniem")

  @impl true
  def handle_event("location-" <> _ = event, params, socket) do
    socket = VisitorLocation.handle_event(event, params, socket)
    groups = Enum.group_by(socket.assigns.page.offers, &group/1)

    socket =
      Enum.reduce([:raw, :unavailable, :graded, :graded_out], socket, fn key, acc ->
        stream(acc, key, Map.get(groups, key, []), reset: true)
      end)

    {:noreply, socket}
  end

  def handle_event("alert-" <> _ = event, params, socket),
    do: {:noreply, PriceAlert.handle_event(event, params, socket)}

  defp condition(:mint), do: "Mint"
  defp condition(:near_mint), do: "Near Mint"
  defp condition(:excellent), do: "Excellent"
  defp condition(:good), do: "Good"
  defp condition(:light_played), do: "Light Played"
  defp condition(:played), do: "Played"
  defp condition(:poor), do: "Poor"

  defp offer_tags(offer, page) do
    [
      case offer.variant do
        :normal -> foil_tag(offer, page.offers)
        :reverse -> "reverse holo"
        :special -> print_label(offer, page.card)
      end,
      offer.variant != :special && first_edition?(offer) && gettext("pierwsze wydanie"),
      offer.condition && condition(offer.condition),
      offer.grading
    ]
    |> Enum.filter(& &1)
  end

  defp foil_tag(offer, offers) do
    cond do
      Cards.Guide.holo_beside_plain?(offer, offers) -> "holo"
      Cards.Guide.non_holo?(offer) -> gettext("bez holo")
      true -> nil
    end
  end

  defp history_series(history) do
    [
      %{
        key: "cardmarket",
        label: gettext("Trend Cardmarket"),
        class: "cardmarket",
        points: history.points
      }
    ]
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <SEO.sync seo={@seo} />
      <div class="guide-world" lang={@locale}>
        <.site_header
          region={@region}
          locale={@locale}
          current_path={@current_path}
          region_hint={@region_hint}
        >
          <VisitorLocation.location_control
            :if={VisitorLocation.pickup?()}
            location={@location}
            ready={@location_ready?}
            form={@town_form}
            matches={@town_matches}
            error={@location_error}
          />
        </.site_header>
        <main
          id="single-page"
          class="guide-main product-page single-page"
          data-guide-url={@current_path}
        >
          <.link
            id="single-back"
            data-guide-back
            navigate={
              SEO.Expansion.path(@page.card.tcgdex_set.cardmarket_expansion_id, @page.expansion_name)
            }
            class="guide-back"
          ><.fluent_icon name={:arrow_left} />{gettext("Wróć")}</.link>
          <div class="product-top">
            <div class="product-image product-hero-image single-image">
              <img
                :if={@page.image}
                src={Cards.Image.detail_url(@page.image)}
                alt={@page.card.name}
                width="300"
                height="420"
              />
              <svg
                :if={!@page.image}
                class="single-image-fallback"
                viewBox="0 0 100 140"
                aria-hidden="true"
              ><rect x="10" y="5" width="80" height="130" rx="4" /><rect
                x="20"
                y="22"
                width="60"
                height="50"
              /><path d="M20 90h60M20 103h45M20 116h30" /></svg>
            </div>
            <section class="product-identity single-identity" aria-labelledby="single-name">
              <h1 id="single-name">{@page.card.name}</h1>
              <.lowest_price
                :if={@lowest}
                id="single-lowest-price"
                offer={@lowest.cheapest}
                card?
                print={print_note(@lowest.cheapest, @page.card)}
                trend={Cards.Guide.answer_trend(@page, @lowest)}
              />
              <p class="product-facts">
                {if(@page.card.rarity,
                  do: Cards.Rarities.label(@page.card.rarity),
                  else: gettext("Rzadkość nieznana")
                )} ·&nbsp;{Cards.Guide.printed_number(@page.card)} ·&nbsp;<.link navigate={
                  SEO.Expansion.path(
                    @page.card.tcgdex_set.cardmarket_expansion_id,
                    @page.expansion_name
                  )
                }>{@page.expansion_name}</.link>
              </p>
            </section>
            <.verdict_panel :if={!@shops?} id="single-verdict" status={@badge.status}>
              <:header>
                <span class={["verdict-badge", "verdict-badge-large", "verdict-#{@badge.status}"]}>
                  {@badge.label}<.verdict_icon status={@badge.status} />
                </span>
              </:header>
              <p :if={@print && @primary.variant != :normal} class="guide-note">
                {@print}
              </p>
              <p :if={@trend} class="verdict-cardmarket">
                <.cardmarket_price
                  price={@trend}
                  href={cardmarket_url(@page.card.cardmarket_id)}
                  placement="single_trend"
                  cardmarket_id={@page.card.cardmarket_id}
                  card={@page.card.id}
                /><span>{ordinary_caption(
                  gettext("trend na Cardmarket, bez dostawy · wszystkie języki i stany kart"),
                  @ordinary?
                )}</span>
              </p>
              <p :if={@trend && !euro_region?()} id="single-rate" class="guide-note">
                {euro_rate_note(@euro_rate)}
              </p>
              <p :if={!@trend} id="single-empty" class="guide-note">
                {ordinary_caption(gettext("Brak ceny Cardmarket"), @ordinary?)}
              </p>
              <.stamped_prices versions={@stamped} card={@page.card.id} />
              <.old_card_note :if={@old_card? && (@trend || @stamped != [])} />
              <div class="verdict-more"><.deck_link /></div>
            </.verdict_panel>
            <.verdict_panel
              :if={@shops?}
              id="single-verdict"
              status={@badge.status}
            >
              <:header>
                <span class={[
                  "verdict-badge",
                  "verdict-badge-large",
                  "verdict-#{@badge.status}"
                ]}>
                  {@badge.label}<.verdict_icon
                    :if={@primary.cheapest || @with_delivery?}
                    status={@badge.status}
                  />
                </span>
              </:header>
              <p
                :if={
                  @print &&
                    (@primary.variant != :normal || @lower_print? ||
                       (@primary.cheapest && @primary.cheapest.condition))
                }
                class="guide-note"
              >
                {@print}
              </p>
              <.verdict_now
                :if={@primary.cheapest}
                offer={@primary.cheapest}
                prefix="single"
                delivery={card_delivery_line(@primary.cheapest)}
                cheapest?={!@lower_print?}
                card?
              />
              <p :if={@cheaper_line} id="single-cheaper-printing" class="verdict-reason">
                <a href="#single-offers">{@cheaper_line}</a>
              </p>
              <%!-- No shop delivers it: the Cardmarket trend is the answer, or one calm sentence. --%>
              <div :if={!@primary.cheapest && !@with_delivery? && @trend} id="single-trend">
                <p class="verdict-price">{Format.price(@trend)}</p>
                <p class="verdict-shop">
                  <a
                    href={cardmarket_url(@page.card.cardmarket_id)}
                    target="_blank"
                    rel="noopener nofollow"
                    data-track="cardmarket_link_clicked"
                    data-track-placement="single_trend"
                    data-track-cardmarket-id={@page.card.cardmarket_id}
                    data-track-card={@page.card.id}
                  >{ordinary_caption(gettext("trend na Cardmarket, bez dostawy"), @ordinary?)}</a>
                </p>
              </div>
              <p
                :if={@no_price?}
                id="single-no-price"
                class="guide-note"
              >
                {ordinary_caption(gettext("Brak ceny Cardmarket"), @ordinary?)}
              </p>
              <%!-- Beside the compared price, the card's own: what an owner of one asks for. --%>
              <div
                :if={@primary.reference_with_delivery?}
                class="verdict-cardmarket verdict-cardmarket-pair"
              >
                <p>
                  <.cardmarket_price
                    id="single-card-trend"
                    price={@primary.trend}
                    href={cardmarket_url(@page.card.cardmarket_id)}
                    placement="single_reference"
                    cardmarket_id={@page.card.cardmarket_id}
                    card={@page.card.id}
                  />
                  <span>{gettext("bez dostawy")}</span>
                </p>
                <p>
                  <strong>{Format.limit_price(@primary.reference)}</strong>
                  <span>{gettext("z dostawą")}</span>
                </p>
                <span>{ordinary_caption(
                  gettext("trend na Cardmarket · wszystkie języki i stany kart"),
                  @ordinary?
                )}</span>
              </div>
              <p
                :if={
                  @primary.reference && !@primary.reference_with_delivery? &&
                    (@primary.cheapest || @with_delivery?)
                }
                class="verdict-cardmarket"
              >
                <.cardmarket_price
                  price={@primary.reference}
                  href={cardmarket_url(@page.card.cardmarket_id)}
                  placement="single_reference"
                  cardmarket_id={@page.card.cardmarket_id}
                  card={@page.card.id}
                /><span>{ordinary_caption(
                  gettext("trend na Cardmarket, bez dostawy · wszystkie języki i stany kart"),
                  @ordinary?
                )}</span>
              </p>
              <p :if={@ordinary_trend} id="single-ordinary-trend" class="verdict-cardmarket">
                <.cardmarket_price
                  price={@ordinary_trend}
                  href={cardmarket_url(@page.card.cardmarket_id)}
                  placement="single_ordinary_trend"
                  cardmarket_id={@page.card.cardmarket_id}
                  card={@page.card.id}
                /><span>{trend_basis(:normal)}</span>
              </p>
              <.stamped_prices versions={@stamped} card={@page.card.id} />
              <.old_card_note :if={
                @old_card? &&
                  (@primary.reference || @trend || @ordinary_trend || @stamped != [] ||
                     @history.points != [])
              } />
              <%!-- Without a price there is nothing the method would explain. --%>
              <div class="verdict-more">
                <.verdict_method
                  :if={
                    @primary.cheapest || @primary.reference || @trend || @primary.variant == :special
                  }
                  id="single-method"
                >
                  <%!-- It explains the cheapest offer's comparison, so not without one. --%>
                  <p :if={@primary.cheapest && @primary.verdict != :unknown}>
                    {card_method(@with_delivery?)}
                  </p>
                  <p>
                    {gettext(
                      "Cardmarket podaje jedną cenę dla wszystkich języków i stanów, więc karta angielska w stanie NM bywa droższa."
                    )}
                  </p>
                  <p :if={@primary.reference_with_delivery?}>
                    {reference_line(@page.price, @primary.variant, @region.market)} = {Format.limit_price(
                      @primary.reference
                    )}.
                  </p>
                  <p :if={@primary.verdict == :pennies}>
                    {gettext(
                      "Najtańsza oferta nie przekracza %{price}, a na Cardmarket wysyłka kosztuje więcej niż sama karta, więc to normalna cena.",
                      price: Format.limit_price(@page.pennies_max)
                    )}
                  </p>
                  <p :if={@primary.variant == :special && @stamped == []}>
                    {gettext(
                      "Cardmarket nie podaje osobnej ceny specjalnych wersji, więc ich nie oceniamy."
                    )}
                  </p>
                  <p :if={@primary.variant == :special && @stamped != []}>
                    {gettext(
                      "Ofert specjalnych wersji nie porównujemy z cenami na Cardmarket, więc ich nie oceniamy."
                    )}
                  </p>
                  <p :if={"firstEdition" in @page.card.variants}>
                    {gettext(
                      "Cardmarket nie rozdziela edycji. Nie wystawiamy werdyktu dla pierwszej edycji."
                    )}
                  </p>
                  <p :if={@primary.cheapest}>
                    {gettext("Porównujemy karty bez oceny. Sprawdź wariant i stan w sklepie.")}
                  </p>
                  <p :if={@euro_rate && !euro_region?()}>
                    {euro_rate_note(@euro_rate)}
                  </p>
                </.verdict_method>
                <.deck_link />
                <.link
                  :if={@selling_path}
                  id="single-selling"
                  class="verdict-more-link"
                  navigate={@selling_path}
                >{gettext("Gdzie sprzedać karty")}</.link>
              </div>
              <.price_alert waits_for={@waits_for} state={@alert} />
            </.verdict_panel>
          </div>
          <section
            :if={@shops? && @page.offers != []}
            id="single-offers"
            class="product-section"
            aria-labelledby="single-offers-title"
          >
            <.offers_heading id="single-offers-title" count={@counts[:raw] || 0} />
            <ul
              id="single-raw-offers"
              class="offer-list ph-no-capture"
              phx-update="stream"
              data-track-positions
            >
              <.offer
                :for={{id, offer} <- @streams.raw}
                id={id}
                offer={offer}
                compared={@page.compared[offer.id]}
                tags={offer_tags(offer, @page)}
                delivery_beside?={!@with_delivery?}
                location={@location}
                today={Date.utc_today()}
              />
            </ul>
            <.offers_disclosure
              :if={@counts[:unavailable]}
              id="single-unavailable"
              label={
                gettext("Bez towaru: %{offers}",
                  offers: Format.offers(@counts.unavailable)
                )
              }
            >
              <ul id="single-unavailable-offers" class="offer-list ph-no-capture" phx-update="stream">
                <.offer
                  :for={{id, offer} <- @streams.unavailable}
                  id={id}
                  offer={offer}
                  compared={@page.compared[offer.id]}
                  tags={offer_tags(offer, @page)}
                  delivery_beside?={!@with_delivery?}
                  location={@location}
                  today={Date.utc_today()}
                />
              </ul>
            </.offers_disclosure>
            <.offers_disclosure
              :if={@counts[:graded] || @counts[:graded_out]}
              id="single-graded"
              label={
                gettext("Karty z oceną (PSA, CGC): %{count}",
                  count: (@counts[:graded] || 0) + (@counts[:graded_out] || 0)
                )
              }
            >
              <ul id="single-graded-offers" class="offer-list ph-no-capture" phx-update="stream">
                <.offer
                  :for={{id, offer} <- @streams.graded}
                  id={id}
                  offer={offer}
                  compared={@page.compared[offer.id]}
                  tags={offer_tags(offer, @page)}
                  delivery_beside?={!@with_delivery?}
                  location={@location}
                  today={Date.utc_today()}
                />
              </ul>
              <ul id="single-graded-out-offers" class="offer-list ph-no-capture" phx-update="stream">
                <.offer
                  :for={{id, offer} <- @streams.graded_out}
                  id={id}
                  offer={offer}
                  compared={@page.compared[offer.id]}
                  tags={offer_tags(offer, @page)}
                  delivery_beside?={!@with_delivery?}
                  location={@location}
                  today={Date.utc_today()}
                />
              </ul>
            </.offers_disclosure>
            <.offer_disclaimer id="single-disclaimer" />
          </section>
          <section
            id="single-history"
            class="product-section"
            aria-labelledby="single-history-title"
          >
            <div class="product-section-heading">
              <h2 id="single-history-title">{gettext("Historia ceny Cardmarket")}</h2>
              <p>
                {@primary.variant |> History.print() |> trend_basis()}
              </p>
            </div>
            <p :if={@euro_rate == nil} id="single-history-rate" class="guide-note">
              {gettext(
                "Nie mamy teraz kursu NBP, więc nie przeliczymy historii tej karty na walutę tego kraju."
              )}
            </p>
            <p
              :if={@euro_rate != nil && @history.points == []}
              id="single-history-empty"
              class="guide-note"
            >
              {gettext("Nie mamy jeszcze zapisanej historii ceny tej karty.")}
            </p>
            <p
              :if={
                @euro_rate != nil && @history.points != [] &&
                  length(@history.points) < min_days()
              }
              id="single-history-start"
              class="guide-note"
            >
              {@history.points |> Enum.map(&elem(&1, 0)) |> few_days_note()}
            </p>
            <div
              :if={@euro_rate != nil && length(@history.points) >= min_days()}
              id="single-history-chart"
            >
              <.price_chart
                id="single-history-price-chart"
                series={history_series(@history)}
                from={@history.first}
                to={@history.last}
                scale={:magnitude}
              />
              <p id="single-history-range" class="guide-note">
                {gettext(
                  "Ceny z %{days} (od %{first} do %{last}): najniżej %{low}, najwyżej %{high}.",
                  days: Format.days(length(@history.points)),
                  first: Format.date(@history.first),
                  last: Format.date(@history.last),
                  low: Format.limit_price(@history.low),
                  high: Format.limit_price(@history.high)
                )}
              </p>
            </div>
            <p :if={@history.points != [] && !euro_region?()} class="guide-note">
              {euro_rate_note(@euro_rate)}
            </p>
          </section>
          <section
            :if={@versions != []}
            id="single-versions"
            class="product-section"
            aria-labelledby="single-versions-title"
          >
            <div class="product-section-heading">
              <h2 id="single-versions-title">
                {gettext("Inne karty %{name} na stanie", name: @page.card.name)}
              </h2>
            </div>
            <ul class="guide-products">
              <.card_row
                :for={row <- @versions}
                id={"single-version-#{row.card.id}"}
                row={row}
                placement="other_versions"
                rarity?
                offer?
              />
            </ul>
          </section>
          <section
            :if={@booster}
            id="single-booster"
            class="product-section"
            aria-labelledby="single-booster-title"
          >
            <div class="product-section-heading">
              <h2 id="single-booster-title">{gettext("Booster z tego rozszerzenia")}</h2>
            </div>
            <ul class="guide-products">
              <li class="guide-product"><.product_row summary={@booster} /></li>
            </ul>
          </section>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end
end
