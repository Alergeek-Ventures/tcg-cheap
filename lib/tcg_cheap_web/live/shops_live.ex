defmodule TcgCheapWeb.ShopsLive do
  @moduledoc """
  "Sklepy i dostawa": where the region buys, read from its shops' latest
  fetches (`TcgCheap.Sealed.ShopDirectory`). The shops at home with what each
  publishes, has in stock and charges for delivery; the shops abroad that
  deliver there with their delivery; and the recent sets only this page says
  what became of.

  The page states its basis: prices and stock are read once a day, delivery
  terms are recorded by hand. A shop never read, one whose last read is old,
  one with offers but none matched and one with offers but no stock each say
  their own thing; a singles-only shop has no sealed line. The shops with
  stock come first as a table, the rest wait in a collapsed table, and the
  shops abroad follow their delivery price, those the guide cannot price
  after them.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.SiteComponents

  alias TcgCheap.Sealed.{Catalogue, SetStock, ShopDirectory}

  alias TcgCheapWeb.{
    Format,
    Paths,
    RegionText,
    SEO,
    ShopsText,
    SiteSearch,
    VisitorLocation
  }

  defmodule NotFound do
    @moduledoc false
    defexception message: "shops page not found", plug_status: 404
  end

  @impl true
  def mount(_params, _session, socket) do
    if ShopDirectory.available?(socket.assigns.region.market) do
      directory = ShopDirectory.directory(socket.assigns.region.market)
      stock = SetStock.stock(socket.assigns.region.market)
      seo = SEO.Shops.metadata(directory)

      {with_stock, rest} = Enum.split_with(directory.shops, &ShopsText.has_stock?/1)
      rest_groups = rest_groups(rest)
      {abroad, abroad_unknown} = Enum.split_with(directory.abroad, &(&1.delivery != nil))

      {:ok,
       socket
       |> assign(
         directory: directory,
         stock: stock,
         seo: seo,
         page_title: seo.page_title,
         with_stock: Enum.sort_by(with_stock, &stock_order/1),
         rest_count: length(rest),
         rest_groups: rest_groups,
         abroad: abroad,
         abroad_unknown: abroad_unknown,
         # The sets table has room for an abroad price only where one can be
         # compared; the note beside it follows the same rule.
         abroad_prices?: RegionText.delivers_abroad?(:sealed)
       )
       |> VisitorLocation.assign_location()}
    else
      raise NotFound
    end
  end

  # The shops with most stock first, then by name.
  defp stock_order(shop), do: {-(shop.sealed.in_stock + shop.singles.in_stock), shop.name}

  # The shops without stock today, by why they are in that group: never
  # checked first, then an old check, matched offers with nothing in stock, and
  # finally no matched offers. Each group names its count.
  defp rest_groups(rest) do
    order = %{never: 0, stale: 1, no_offers: 2, no_stock: 3}

    rest
    |> Enum.group_by(&ShopsText.rest_state/1)
    |> Enum.sort_by(fn {state, _shops} -> Map.fetch!(order, state) end)
    |> Enum.map(fn {state, shops} -> {state, Enum.sort_by(shops, & &1.name)} end)
  end

  @impl true
  def handle_event("location-" <> _ = event, params, socket),
    do: {:noreply, VisitorLocation.handle_event(event, params, socket)}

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
            location={@location}
            ready={@location_ready?}
            form={@town_form}
            matches={@town_matches}
            error={@location_error}
          />
        </.site_header>
        <main id="shops" class="guide-main expensive-cards">
          <SiteSearch.search_bar form={@site_search} />
          <article class="expensive-article">
            <header class="expensive-intro expensive-column">
              <h1 id="shops-title">{RegionText.shops_title()}</h1>
              <p id="shops-answer" class="expensive-lead">
                {ShopsText.answer(@directory)}
              </p>
              <p id="shops-basis" class="shops-note">{ShopsText.basis()}</p>
              <p id="shops-products" class="shops-note">
                {gettext("Ceny wszystkich produktów z tych sklepów są w jednej liście:")}
                <.link navigate={Paths.products()}>{gettext("Ceny produktów")}</.link>.
              </p>
            </header>

            <section
              id="sety"
              class="expensive-section expensive-column"
              aria-labelledby="sety-title"
            >
              <h2 id="sety-title">{gettext("Sety w sklepach")}</h2>
              <p class="shops-note">{ShopsText.set_stock_note()}</p>
              <div class="article-table">
                <table id="sets-stock" class="shops-table sets-table">
                  <caption class="sr-only">{gettext("Sety w sklepach")}</caption>
                  <thead>
                    <tr>
                      <th scope="col">{gettext("Set")}</th>
                      <th scope="col">{RegionText.shops_domestic_column()}</th>
                      <th :if={@abroad_prices?} scope="col">
                        {ShopsText.set_abroad_column()}
                      </th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr :for={set <- @stock.sets} id={"set-#{set.id}"}>
                      <th scope="row">
                        <.link
                          class="shops-name"
                          navigate={Paths.expansion(Catalogue.slug(set.name, set.id))}
                        >{set.name}</.link>
                        <span
                          :if={set.unreleased? && (set.domestic || set.abroad)}
                          class="shops-meta"
                        >
                          {ShopsText.set_release(set)}
                        </span>
                      </th>
                      <td
                        :if={set.domestic || set.abroad}
                        data-label={RegionText.shops_domestic_short()}
                      >
                        <.set_offer :if={set.domestic} offer={set.domestic} />
                        <span :if={!set.domestic} class="shops-meta">
                          {ShopsText.set_absent()}
                        </span>
                      </td>
                      <td
                        :if={@abroad_prices? && (set.domestic || set.abroad)}
                        data-label={ShopsText.set_abroad_short()}
                      >
                        <.set_offer :if={set.abroad} offer={set.abroad} abroad />
                        <span :if={!set.abroad} class="shops-meta">
                          {ShopsText.set_absent()}
                        </span>
                      </td>
                      <td
                        :if={!set.domestic and !set.abroad}
                        colspan={if @abroad_prices?, do: "2", else: "1"}
                        class="set-none"
                      >
                        {ShopsText.set_no_offer(set)}
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>

            <section
              id="sklepy-w-kraju"
              class="expensive-section expensive-column"
              aria-labelledby="sklepy-w-kraju-title"
            >
              <h2 id="sklepy-w-kraju-title">{RegionText.shops_domestic_title()}</h2>
              <p :if={@with_stock == []} class="shops-note">
                {RegionText.shops_none_in_stock()}
              </p>
              <.shops_table
                :if={@with_stock != []}
                id="shops-domestic"
                caption={RegionText.shops_domestic_title()}
                shops={@with_stock}
              />
              <details
                :if={@rest_groups != []}
                id="sklepy-bez-towaru"
                class="shops-more"
              >
                <summary id="sklepy-bez-towaru-summary">
                  <span>{ShopsText.rest_title(@rest_count)}</span>
                  <.fluent_icon name={:chevron_down} class="guide-pop-chevron" />
                </summary>
                <div :for={{state, shops} <- @rest_groups} class="shops-rest-group">
                  <h3 id={"sklepy-rest-#{state}-title"}>
                    {ShopsText.rest_group(state, length(shops))}
                  </h3>
                  <.shops_table
                    id={"shops-rest-#{state}"}
                    caption={ShopsText.rest_group(state, length(shops))}
                    shops={shops}
                  />
                </div>
              </details>
            </section>

            <section
              :if={@directory.abroad != []}
              id="sklepy-z-zagranicy"
              class="expensive-section expensive-column"
              aria-labelledby="sklepy-z-zagranicy-title"
            >
              <h2 id="sklepy-z-zagranicy-title">{RegionText.shops_abroad_title()}</h2>
              <p :if={@abroad != []} class="shops-note">
                {RegionText.shops_abroad_note()}
              </p>
              <.shops_table
                :if={@abroad != []}
                id="shops-abroad"
                caption={RegionText.shops_abroad_title()}
                shops={@abroad}
                abroad
              />
              <details
                :if={@abroad_unknown != []}
                id="sklepy-bez-ceny-dostawy"
                class="shops-more"
              >
                <summary id="sklepy-bez-ceny-dostawy-summary">
                  <span>{gettext("Dostawa nieznana (%{count})",
                    count: Format.number(length(@abroad_unknown))
                  )}</span>
                  <.fluent_icon name={:chevron_down} class="guide-pop-chevron" />
                </summary>
                <.shops_table
                  id="shops-abroad-unknown"
                  caption={
                    gettext("Dostawa nieznana (%{count})",
                      count: Format.number(length(@abroad_unknown))
                    )
                  }
                  shops={@abroad_unknown}
                  abroad
                />
              </details>
            </section>
          </article>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end

  attr :id, :string, required: true
  attr :caption, :string, required: true
  attr :shops, :list, required: true
  attr :abroad, :boolean, default: false

  defp shops_table(assigns) do
    assigns =
      assign(assigns,
        sealed?: ShopsText.sealed_column?(assigns.shops),
        singles?: ShopsText.singles_column?(assigns.shops)
      )

    ~H"""
    <div class="article-table shops-scroll">
      <table id={@id} class="shops-table">
        <caption class="sr-only">{@caption}</caption>
        <thead>
          <tr>
            <th scope="col">{gettext("Sklep")}</th>
            <th :if={@abroad} scope="col">{gettext("Skąd")}</th>
            <th :if={@sealed?} scope="col">{gettext("Sealed")}</th>
            <th :if={@singles?} scope="col">{gettext("Karty")}</th>
            <th scope="col">{gettext("Dostawa")}</th>
          </tr>
        </thead>
        <tbody>
          <tr :for={shop <- @shops} id={"shop-#{shop.key}"}>
            <th scope="row">
              <.link
                class="shops-name"
                href={shop.url}
                target="_blank"
                rel="noopener nofollow"
                data-track="shop_link_clicked"
                data-track-placement="shops"
                data-track-shop={shop.key}
                aria-label={
                  gettext("%{shop}: przejdź do sklepu (otwiera się w nowej karcie)",
                    shop: shop.name
                  )
                }
              >{shop.name}</.link>
              <span :if={ShopsText.label(shop)} class="shops-tag">{ShopsText.label(shop)}</span>
              <span :if={shop[:pickup_city]} class="shops-meta">{ShopsText.pickup(shop)}</span>
            </th>
            <td :if={@abroad}>{ShopsText.origin(shop)}</td>
            <td :if={@sealed?}>{ShopsText.stock_cell(shop)}</td>
            <td :if={@singles?}>{ShopsText.singles_cell(shop)}</td>
            <td>
              {ShopsText.delivery_cell(shop)}
              <span :if={note = ShopsText.import_note(shop.key)} class="shops-meta">{note}</span>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  attr :offer, :map, required: true
  attr :abroad, :boolean, default: false

  # One set's cheapest booster offer on a basis: its price, which abroad has
  # delivery in it, whether it is a pre-order, the shop, and abroad where that
  # shop ships from.
  defp set_offer(assigns) do
    ~H"""
    <span class="set-offer">
      <strong>{Format.price(@offer.price)}</strong>
      <span :if={@abroad} class="set-basis">{ShopsText.set_delivered()}</span>
      <span :if={@offer.preorder?} class="set-preorder-label">
        {ShopsText.preorder_label()}
      </span>
      <span class="shops-meta">
        {if(@abroad, do: ShopsText.set_shop(@offer), else: @offer.shop_name)}
      </span>
    </span>
    """
  end
end
