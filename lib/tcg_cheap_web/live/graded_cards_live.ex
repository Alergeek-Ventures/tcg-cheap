defmodule TcgCheapWeb.GradedCardsLive do
  @moduledoc """
  The graded cards list: the priciest in-stock slabs the guide reads, each
  with its grade, shop and price, beside the cheapest ungraded offer of the
  same print and that card's Cardmarket trend. Asking prices side by side,
  with no verdict on what grading adds.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ListingComponents
  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.SiteComponents

  alias TcgCheap.Cards
  alias TcgCheapWeb.{Format, Paths, SEO, SiteSearch}

  defmodule NotFound do
    @moduledoc false
    defexception message: "no graded card in this region", plug_status: 404
  end

  @impl true
  def mount(_params, _session, socket) do
    result = Cards.Graded.graded(socket.assigns.region.market)

    # A region whose shops have no slab has no page to read: the route answers
    # 404 rather than a page saying there is nothing to list.
    if result.graded == 0, do: raise(NotFound)

    seo = SEO.GradedCards.metadata(result)

    {:ok,
     assign(socket,
       seo: seo,
       page_title: seo.page_title,
       result: result,
       slabs: result.slabs
     )}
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
        />
        <main id="graded-cards" class="guide-main graded-page" data-guide-url={@current_path}>
          <SiteSearch.search_bar form={@site_search} />
          <.link
            id="graded-back"
            data-guide-back
            navigate={Paths.cards()}
            class="guide-back"
          ><.fluent_icon name={:arrow_left} />{gettext("Wróć")}</.link>

          <section id="graded-intro" aria-labelledby="graded-title">
            <h1 id="graded-title">{gettext("Gradowane karty Pokémon w sklepach")}</h1>
            <p class="graded-lead">
              {gettext(
                "Gradowana karta jest zamknięta w etui firmy gradingowej, która wystawia ocenę stanu. Obok ceny takiej karty pokazujemy najtańszą ofertę tej samej karty bez gradingu i jej trend na Cardmarket. To ceny z ofert sklepów, nie wycena."
              )}
            </p>
            <p id="graded-count" class="graded-count">
              {gettext(
                "Dziś: %{graded} z oceną w %{graded_shops}; %{raw} bez oceny w %{raw_shops}. Liczymy tylko angielskie karty.",
                graded: Format.offers(@result.graded),
                graded_shops: Format.in_shops(@result.graded_shops),
                raw: Format.offers(@result.raw),
                raw_shops: Format.in_shops(@result.raw_shops)
              )}
            </p>
            <p id="graded-prices-note" class="guide-note graded-prices-note">
              {gettext(
                "Ceny sklepów są bez dostawy, chyba że przy sklepie jest napisane „z wysyłką”. Trend Cardmarket jest bez wysyłki."
              )}
            </p>
          </section>

          <section id="graded-list-section" aria-labelledby="graded-list-title">
            <div class="product-section-heading">
              <h2 id="graded-list-title">{gettext("Najdroższe oferty z oceną")}</h2>
              <p :if={@result.graded > length(@slabs)} id="graded-cut">
                {gettext("Pokazujemy %{shown} z %{graded}.",
                  shown: Format.number(length(@slabs)),
                  graded: Format.offers_of(@result.graded)
                )}
              </p>
            </div>
            <ul id="graded-list" class="guide-products" data-track-positions>
              <li
                :for={{slab, index} <- Enum.with_index(@slabs)}
                id={"graded-#{index}"}
                class="guide-product graded-card"
              >
                <div class="graded-card-top">
                  <div class="guide-product-image guide-card-image">
                    <img
                      :if={slab.image}
                      src={slab.image}
                      alt=""
                      loading="lazy"
                      width="88"
                      height="88"
                    />
                    <span :if={!slab.image} class="guide-card-placeholder" aria-hidden="true"></span>
                  </div>
                  <div class="guide-product-copy">
                    <h3 class="guide-product-name">
                      <.link
                        :if={slab.path}
                        navigate={Paths.localize(slab.path)}
                        class="guide-product-target"
                        data-track="card_clicked"
                        data-track-placement="graded_cards"
                        data-track-card={slab.card_id}
                        data-track-card-name={slab.card.name}
                      >{slab.card.name}</.link>
                      <span :if={!slab.path}>{slab.card.name}</span>
                    </h3>
                    <p class="guide-product-meta">
                      {slab.card.number}<span :if={slab.expansion_name}> · {slab.expansion_name}</span>
                    </p>
                    <p class="graded-card-grade">{slab.grading}</p>
                  </div>
                </div>
                <div class="graded-card-prices">
                  <div class="graded-card-offer">
                    <span class="graded-card-label">
                      {gettext("gradowana")}<span :if={card_offer_note(slab)}> · {card_offer_note(
                        slab
                      )}</span>
                    </span>
                    <strong class="graded-card-price">{Format.shop_price(slab.price)}</strong>
                    <span class="guide-product-shop">{card_row_name(slab)}</span>
                    <a
                      href={offer_url(slab)}
                      target="_blank"
                      rel="noopener nofollow"
                      class="offer-link"
                      aria-label={
                        gettext("Do sklepu: %{shop}, %{card}",
                          shop: slab.shop_name,
                          card: slab.card.name
                        )
                      }
                      data-track="shop_link_clicked"
                      data-track-placement="graded_cards"
                      data-track-shop={slab.shop}
                      data-track-price={slab.price}
                      data-track-card={slab.card_id}
                    >{gettext("Do sklepu")}</a>
                  </div>
                  <div :if={slab.raw} class="graded-card-raw">
                    <span class="graded-card-label">
                      {gettext("bez gradingu")}<span :if={raw_note(slab)}> · {raw_note(slab)}</span>
                    </span>
                    <strong class="graded-card-price">{Format.shop_price(slab.raw.price)}</strong>
                    <span class="guide-product-shop">{card_row_name(slab.raw)}</span>
                  </div>
                  <div :if={is_nil(slab.raw) and slab.cardmarket} class="graded-card-raw">
                    <span class="graded-card-label">{gettext("bez gradingu")}</span>
                    <span class="guide-note">{gettext("Brak oferty bez gradingu.")}</span>
                  </div>
                  <p
                    :if={is_nil(slab.raw) and is_nil(slab.cardmarket)}
                    id={"graded-#{index}-none"}
                    class="guide-note graded-card-none"
                  >
                    {gettext("Bez porównania: brak oferty bez gradingu i ceny Cardmarket.")}
                  </p>
                </div>
                <p :if={slab.raw || slab.cardmarket} class="graded-card-trend">
                  <img src={~p"/images/cardmarket.png"} alt="" width="16" height="16" />
                  <span :if={slab.cardmarket}>
                    <strong title={gettext("Cena na Cardmarket (bez wysyłki)")}>{Format.price(
                      slab.cardmarket
                    )}</strong>
                    {gettext("trend Cardmarket, bez wysyłki")}
                  </span>
                  <span :if={!slab.cardmarket}>{gettext("Brak ceny Cardmarket")}</span>
                </p>
              </li>
            </ul>
          </section>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end

  # The ungraded offer's print and condition, which its price is for.
  defp raw_note(raw), do: card_offer_note(raw)
end
