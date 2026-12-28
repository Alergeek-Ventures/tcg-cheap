defmodule TcgCheapWeb.BrowseLive do
  @moduledoc """
  The buying guide: the Cardmarket sealed catalogue with the cheapest Polish
  price and a verdict, searchable (`?q=`), filterable in a side panel by kind
  (`?rodzaj=`), language edition (`?wersja=`, English unless `wszystkie`
  or an expansion is chosen) and expansion, orderable by the price it shows
  (`?sort=asc|desc`, a noindex variant of the plain list) and paged with
  "Pokaż więcej".

  A chosen expansion's list is its set page (`/rozszerzenia/<name>-<id>`, the
  Cardmarket expansion id; `?rozszerzenie=<id>` leads there): the answer for
  the set on top, its products, and the set's pull rates and cards.

  The card list (`/karty`) is the same list of English single cards, with the
  expansion as a filter (`?rozszerzenie=<id>`).
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.BrowseLive.Banners
  import TcgCheapWeb.BrowseLive.Filters
  import TcgCheapWeb.ListingComponents
  import TcgCheapWeb.SetComponents
  import TcgCheapWeb.SiteComponents

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Bands

  alias TcgCheap.Sealed.{
    Catalogue,
    Expansions,
    Market,
    ProductFacets,
    ProductList,
    SetPage,
    Shops
  }

  alias TcgCheapWeb.{
    Analytics,
    Format,
    Paths,
    Region,
    RegionText,
    SEO,
    SiteSearch,
    VisitorLocation
  }

  @max_query_length 100
  # The most rows a returning visitor gets back at once: ten pages. The count
  # comes from the browser, so it is bounded here; further rows load on request.
  @max_restored_rows 300

  defmodule NotFound do
    @moduledoc false
    defexception message: "expansion not found", plug_status: 404
  end

  @impl true
  def mount(_params, _session, socket) do
    list_prices_note = RegionText.list_prices_note()

    {:ok,
     socket
     |> VisitorLocation.assign_location()
     |> assign(
       all_expansions?: false,
       set_page: nil,
       set_cards: nil,
       set_card_count: nil,
       # The rarity groups the visitor opened or closed, by set and search
       # (`keep_rarity_choices/1`).
       rarity_choices: %{},
       # The sections a returning visitor left open, until the set page reads them.
       restored_open: nil,
       cards_set_banner?: false,
       # A reconnect mounts the page again; its view was already counted.
       remount?: connected?(socket) and get_connect_params(socket)["_mounts"] != 0,
       list_restore: if(connected?(socket), do: get_connect_params(socket)["_guide_list"]),
       # The note names a shop abroad's delivery only where the market has
       # such a shop, so elsewhere a row keeps its own "with delivery"
       # qualifier. The note and the flag are read once here, not per row.
       list_prices_note: list_prices_note,
       delivery_noted?: list_prices_note != nil and Region.abroad?(socket.assigns.region, :sealed)
     )
     |> stream_configure(:products, dom_id: &"product-#{&1.product.slug}")
     |> stream_configure(:cards, dom_id: &"card-#{&1.card.id}")
     |> stream(:products, [])
     |> stream(:cards, [])}
  end

  @impl true
  def handle_params(params, uri, socket) do
    filters = parse_filters(socket.assigns.live_action, params, socket.assigns.region.market)

    previous = socket.assigns[:filters]
    socket = socket |> list(filters) |> restore_list(uri)
    expansion = chosen_expansion(socket.assigns)
    socket = update(socket, :filters, &Map.put(&1, :expansion_name, expansion && expansion.name))

    # An expansion's list lives at its set page, under its current name.
    at_set_page? = expansion && params["slug"] == Catalogue.slug(expansion.name, expansion.id)

    case {socket.assigns.live_action, expansion, at_set_page?} do
      {:cards, expansion, _at_set_page?} ->
        market = singles_market(socket.assigns.region, expansion)

        seo =
          params
          |> SEO.Cards.metadata(market, socket.assigns.result_count)
          |> filtered_cards_seo(socket.assigns)

        # A chosen expansion's cards open with the same banner as its set page.
        page = expansion && set_page(socket, expansion)

        {:noreply,
         socket
         |> assign(
           set_page: page,
           cards_set_banner?: cards_set_banner?(page, socket.assigns.region),
           seo: seo,
           page_title: seo.page_title
         )
         |> track_changes(previous)}

      {:expansion, nil, _at_set_page?} ->
        raise NotFound

      # The patch lands on the set page with the same expansion, so its view counts here.
      {_action, %{} = expansion, false} ->
        {:noreply,
         socket
         |> track_set_view(expansion, previous)
         |> push_patch(to: list_path(socket.assigns.filters, []), replace: true)}

      {:expansion, expansion, true} ->
        {:noreply,
         socket
         |> assign_set_page(expansion, params)
         |> track_set_view(expansion, previous)
         |> track_changes(previous)}

      {:index, nil, _at_set_page?} ->
        seo = SEO.Products.metadata(params)

        {:noreply,
         socket
         |> assign(
           set_page: nil,
           seo: seo,
           page_title: seo.page_title
         )
         |> track_changes(previous)}
    end
  end

  defp parse_filters(action, params, market) do
    mode = if action == :cards, do: :cards, else: :products
    expansion = expansion_param(action, params)

    %{
      mode: mode,
      query: params |> query_param() |> String.trim() |> String.slice(0, @max_query_length),
      kind: if(mode == :products, do: kind_param(params["rodzaj"])),
      expansion: expansion,
      edition: if(mode == :products, do: edition_param(params["wersja"], expansion)),
      sort: sort_param(params["sort"]),
      band: if(mode == :cards, do: Bands.parse(params["cena"], market)),
      # Only a region with singles shops has the scope to choose; elsewhere
      # the list is the whole catalogue whatever the address asks.
      shops_only: mode == :cards and Shops.singles?(market) and params["dostepne"] == "1"
    }
  end

  # The list's order: the price each row shows, or the list's own order.
  defp sort_param("asc"), do: :asc
  defp sort_param("desc"), do: :desc
  defp sort_param(_param), do: nil

  defp chosen_expansion(%{filters: %{expansion: id}, facets: facets}),
    do: id && (Enum.find(facets.expansions, &(&1.id == id)) || catalogue_expansion(id))

  defp catalogue_expansion(id) do
    if name = Map.get(Expansions.names([id]), id),
      do: %{id: id, name: name, count: 0, logo_url: nil}
  end

  # A filtered list states its own count in its own scope, as its Markdown
  # twin does; a region without singles shops keeps the page's own
  # description.
  defp filtered_cards_seo(seo, assigns) do
    %{filters: filters, region: region} = assigns

    if Region.singles?(region) and
         (filters.query != "" or filters.band != nil or filters.expansion != nil or
            filters.shops_only) do
      %{
        seo
        | description: SEO.Cards.filtered_description(assigns.result_count, filters.shops_only)
      }
    else
      seo
    end
  end

  # Without a chosen expansion, the card list's search metadata and link
  # preview tell the region's singles, where shops sell them.
  defp singles_market(region, nil),
    do: if(Region.singles?(region), do: Cards.SinglesBanner.market(region.market))

  defp singles_market(_region, _expansion), do: nil

  # The set's booster, pull rates and cards change only with the expansion.
  defp set_page(%{assigns: %{set_page: %{id: id} = page}}, %{id: id}), do: page

  defp set_page(socket, %{id: id, name: name}),
    do:
      id
      |> SetPage.read(name, DateTime.utc_now(), socket.assigns.region.market)
      |> Map.put(:id, id)

  # A search on a set page narrows its cards by the same words as the card
  # list, so the count says what it found in both lists.
  defp assign_set_page(socket, expansion, params) do
    set_page = set_page(socket, expansion)
    set_cards = search_set_page(set_page, expansion, socket.assigns.filters.query)
    seo = SEO.Expansion.metadata(params, expansion, set_page)

    socket
    |> assign(
      set_page: set_page,
      set_cards: set_cards || set_page.set,
      set_card_count: set_cards && Cards.SetCards.card_count(set_cards.rarities),
      seo: seo,
      page_title: seo.page_title
    )
    |> keep_rarity_choices()
  end

  # The choices outlive a visit to the card list, which is the same LiveView.
  # Those of the whole set also outlive a search in it; another search or set
  # starts afresh.
  defp keep_rarity_choices(%{assigns: assigns} = socket) do
    {expansion, _query} = key = rarity_choices_key(assigns)
    kept = Map.take(assigns.rarity_choices, [{expansion, ""}, key])

    # A set without cards and pull rates has no groups to restore.
    choices =
      case assigns do
        %{restored_open: open, set_cards: %{rarities: rarities}} when is_list(open) ->
          Map.put(kept, key, restored_choices(rarities, open))

        _nothing_to_restore ->
          kept
      end

    assign(socket, rarity_choices: choices, restored_open: nil)
  end

  defp rarity_choices_key(%{filters: %{expansion: expansion, query: query}}),
    do: {expansion, query}

  # The page's saved list names its open sections by their element ids.
  defp restored_choices(rarities, open),
    do:
      for(
        {group, index} <- Enum.with_index(rarities),
        into: %{},
        do: {group.rarity, "set-cards-#{index}" in open}
      )

  # The chosen set's banner above the card list states the prices without
  # delivery exactly where it renders: a region whose shops sell singles, on a
  # set with card prices. The markdown page reads the same banner.
  defp cards_set_banner?(%{set: %{singles: %{}}}, region), do: Region.singles?(region)

  defp cards_set_banner?(_page, _region), do: false

  defp search_set_page(_set_page, _expansion, ""), do: nil

  defp search_set_page(set_page, expansion, query),
    do: SetPage.search(set_page.set, expansion.id, query)

  defp query_param(%{"q" => query}) when is_binary(query), do: query
  defp query_param(_params), do: ""

  # The set page's slug ends in the Cardmarket id; the list's `rozszerzenie`
  # is that id and leads to the set page.
  defp expansion_param(:expansion, %{"slug" => slug}), do: ok_or_nil(Paths.expansion_id(slug))

  defp expansion_param(_action, %{"rozszerzenie" => id}) when is_binary(id),
    do: ok_or_nil(Paths.expansion_id_param(id))

  defp expansion_param(_action, _params), do: nil

  defp ok_or_nil({:ok, id}), do: id
  defp ok_or_nil(:error), do: nil

  defp sealed_filters(filters),
    do: Map.take(filters, [:query, :kind, :edition, :expansion, :sort])

  # The cards the same words find when products find none, often a Pokémon's
  # name typed into the products list. A chosen kind means a product was meant.
  defp card_matches(%{kind: nil, query: query, expansion: expansion}, region) when query != "",
    do: Cards.Guide.count(query, expansion, region.market)

  defp card_matches(_filters, _region), do: 0

  # Without a search, an expansion, a price band or an order of its own, every
  # visitor of the region sees the same list, in the scope the address chose.
  defp card_list(%{query: "", expansion: nil, band: nil, sort: nil} = filters, market),
    do: Cards.Guide.discovery(market, filters.shops_only)

  defp card_list(filters, market) do
    %{
      available: Cards.Guide.browse(filters, 0, market),
      expansions: Cards.Guide.expansion_facets(filters, market)
    }
  end

  # A price band compares the trend converted at the market's rate; without a
  # rate the list is empty for that reason, not because nothing is that cheap.
  defp rate_missing?(%{band: nil}, _market), do: false

  defp rate_missing?(_filters, market),
    do: is_nil(Market.cardmarket_rate(market, Date.utc_today()))

  # The missing-price filter's empty state speaks for from the cards the
  # list's scope found; a search that finds nothing makes its claim false.
  defp cards_found?(%{band: :missing} = filters, groups, market),
    do: groups.total > 0 or found_cards(filters, market) > 0

  defp cards_found?(_filters, _groups, _market), do: true

  # How many cards the scope found. Without a search or an expansion, the
  # cached discovery of that scope already counts them.
  defp found_cards(%{query: "", expansion: nil} = filters, market),
    do: Cards.Guide.discovery(market, filters.shops_only).bands.total || 0

  defp found_cards(filters, market),
    do: Cards.Guide.count(filters.query, filters.expansion, market, filters.shops_only)

  # Whether the same search (or set, or the whole list) finds cards outside
  # the shops scope: counted once, only when that scope came up empty, so
  # the empty state can offer the wider list instead of claiming no card.
  defp cards_elsewhere?(filters, market, count) do
    filters.shops_only && count == 0 &&
      Cards.Guide.count(filters.query, filters.expansion, market, false) > 0
  end

  # The bands state the cards of the list's scope for the market, not for the
  # chosen band or order: a list narrowed only by those states the discovered
  # counts, as the default list does, rather than counting the same cards again.
  defp band_counts(%{query: "", expansion: nil} = filters, market),
    do: Cards.Guide.discovery(market, filters.shops_only).bands

  defp band_counts(filters, market), do: Cards.Guide.band_counts(filters, market)

  defp list(socket, %{mode: :cards} = filters) do
    market = socket.assigns.region.market

    %{available: {rows, more?, count}, expansions: expansions} =
      list = card_list(filters, market)

    groups = %{total: count}

    # The bands and the cards without a Cardmarket price add up to the counter,
    # which counts the list's scope whatever the list leads with (the
    # default list's counts are cached).
    bands = Map.get(list, :bands) || band_counts(filters, market)

    socket
    |> assign(
      filters: filters,
      facets: %{expansions: expansions, editions: [], kinds: []},
      card_bands: Bands.all(market),
      card_band_counts: bands,
      graded_any: Cards.Graded.any?(market),
      rate_missing?: rate_missing?(filters, market),
      card_matches: 0,
      other_edition_count: 0,
      form: to_form(%{"q" => filters.query}),
      result_count: count,
      cards_stock: if(filters.shops_only, do: :in, else: :all),
      cards_main_count: count,
      cards_found?: cards_found?(filters, groups, market),
      cards_elsewhere?: cards_elsewhere?(filters, market, count),
      loaded: length(rows),
      more?: more?,
      priority_product_id: nil,
      # The chosen set's banner above the list states the prices without
      # delivery, exactly as the markdown page's banner does: it renders for a
      # region whose shops sell singles, on a set with card prices.
      cards_set_banner?:
        Region.singles?(socket.assigns.region) and
          match?(%{set: %{singles: %{}}}, socket.assigns.set_page)
    )
    |> stream(:products, [], reset: true)
    |> stream(:cards, rows, reset: true)
  end

  defp list(socket, filters) do
    {summaries, more?, count} =
      ProductList.browse(
        sealed_filters(filters),
        0,
        DateTime.utc_now(),
        socket.assigns.region.market
      )

    facets = ProductFacets.read(sealed_filters(filters), socket.assigns.region.market)
    first_summary = List.first(summaries)

    socket
    |> assign(:filters, filters)
    |> assign(:facets, facets)
    |> assign(:form, to_form(%{"q" => filters.query}))
    |> assign(:cards_elsewhere?, false)
    |> assign(:cards_set_banner?, false)
    |> assign(:graded_any, false)
    |> assign(:rate_missing?, false)
    |> assign(:set_cards, nil)
    |> assign(:set_card_count, nil)
    |> assign(:result_count, count)
    |> assign(:other_edition_count, ProductFacets.other_edition_count(filters, facets.editions))
    |> assign(
      :card_matches,
      if(count == 0, do: card_matches(filters, socket.assigns.region), else: 0)
    )
    |> assign(:loaded, length(summaries))
    |> assign(:more?, more?)
    |> assign(:priority_product_id, first_summary && first_summary.product.id)
    |> stream(:cards, [], reset: true)
    |> stream(:products, summaries, reset: true)
  end

  # Per-history-entry presentation state complements the URL's query/filters.
  # Restore only on a fresh mount of that exact URL, before LiveView restores
  # scroll. Refetch the rows so prices stay current.
  defp restore_list(
         %{assigns: %{list_restore: %{"url" => url, "open" => open} = saved}} = socket,
         uri
       )
       when is_binary(url) and is_list(open) do
    parsed = URI.parse(uri)
    path = parsed.path <> if(parsed.query in [nil, ""], do: "", else: "?" <> parsed.query)
    socket = assign(socket, :list_restore, nil)

    if path == url do
      socket
      |> assign(:restored_open, if(socket.assigns.live_action == :expansion, do: open))
      |> restore_rows(saved["loaded"], :loaded, :more?, &load_more/1)
    else
      socket
    end
  end

  defp restore_list(socket, _uri), do: socket

  defp restore_rows(socket, count, loaded, more?, load) when is_integer(count) and count > 0 do
    limit = min(count, @max_restored_rows)

    if socket.assigns[more?] && socket.assigns[loaded] < limit,
      do: restore_rows(load.(socket), count, loaded, more?, load),
      else: socket
  end

  defp restore_rows(socket, _count, _loaded, _more?, _load), do: socket

  # Once per set page visit: on arrival, or when another set is chosen.
  defp track_set_view(%{assigns: %{remount?: true}} = socket, _expansion, nil), do: socket

  defp track_set_view(socket, %{id: id}, %{expansion: id}), do: socket

  defp track_set_view(socket, expansion, _previous),
    do:
      Analytics.track(socket, "expansion_viewed", %{
        expansion: expansion.id,
        expansion_name: expansion.name
      })

  # Only changes made on the page: the first render arrives with its pageview,
  # whose URL already holds the query and filters.
  defp track_changes(socket, nil), do: socket

  # Switching between products and cards also resets the other list's filters.
  defp track_changes(%{assigns: %{filters: %{mode: mode}}} = socket, %{mode: previous})
       when mode != previous,
       do: Analytics.track(socket, "mode_changed", list_properties(socket))

  defp track_changes(%{assigns: %{filters: filters}} = socket, previous) do
    changed =
      Enum.filter(
        [:kind, :edition, :expansion, :band, :shops_only],
        &(Map.get(previous, &1) != Map.get(filters, &1))
      )

    socket
    |> track_search(previous.query, filters.query)
    |> track_filters(changed)
  end

  defp track_search(socket, query, query), do: socket

  defp track_search(socket, _previous, ""),
    do: Analytics.track(socket, "search_cleared", list_properties(socket))

  defp track_search(socket, _previous, _query),
    do: Analytics.track(socket, "search_performed", list_properties(socket))

  defp track_filters(socket, []), do: socket

  # Cleared means no filter is left, however many were removed.
  defp track_filters(%{assigns: %{filters: filters}} = socket, changed) do
    if filtered?(filters) do
      Enum.reduce(changed, socket, fn filter, socket ->
        properties =
          Map.merge(list_properties(socket), %{
            filter: event_filter(filter),
            value: analytics_value(filter, filters[filter])
          })

        Analytics.track(socket, "filter_changed", properties)
      end)
    else
      Analytics.track(socket, "filters_cleared", list_properties(socket))
    end
  end

  # Events carry the band as the address does ("1-2", "brak"), never a
  # Decimal tuple the JSON encoder cannot write.
  defp analytics_value(:band, nil), do: nil
  defp analytics_value(:band, band), do: Bands.value(band)
  defp analytics_value(_filter, value), do: value

  # Events name the edition filter `region`.
  defp event_filter(:edition), do: :region
  defp event_filter(:band), do: :price_band
  defp event_filter(:shops_only), do: :shops_only
  defp event_filter(filter), do: filter

  defp list_properties(%{assigns: assigns}) do
    %{filters: filters, facets: facets} = assigns

    %{
      mode: filters.mode,
      query: filters.query,
      kind: filters.kind,
      # Events name the edition `region`, as they always have.
      region: filters.edition,
      expansion: filters.expansion,
      expansion_name:
        Enum.find_value(facets.expansions, &(&1.id == filters.expansion && &1.name)),
      shops_only: filters.shops_only,
      result_count: assigns.result_count
    }
  end

  @impl true
  def handle_event("search", %{"q" => query}, socket) when is_binary(query) do
    query = query |> String.trim() |> String.slice(0, @max_query_length)

    {:noreply,
     push_patch(socket, to: list_path(socket.assigns.filters, query: query), replace: true)}
  end

  def handle_event("search", _params, socket), do: {:noreply, socket}

  def handle_event("more", _params, %{assigns: %{more?: true}} = socket) do
    socket = load_more(socket)

    case socket.assigns do
      %{filters: %{mode: :products}, loaded: loaded} ->
        properties = Map.put(list_properties(socket), :loaded, loaded)
        {:noreply, Analytics.track(socket, "more_products_loaded", properties)}

      %{filters: %{mode: :cards}, loaded: loaded, cards_stock: stock} ->
        {:noreply, track_more_cards(socket, stock, loaded)}
    end
  end

  def handle_event("more", _params, socket), do: {:noreply, socket}

  def handle_event("all-expansions", _params, socket),
    do: {:noreply, assign(socket, :all_expansions?, true)}

  def handle_event(
        "rarity-toggled",
        %{"open" => open?} = params,
        %{assigns: %{set_cards: %{rarities: rarities}} = assigns} = socket
      )
      when is_boolean(open?) do
    rarity = params["rarity"]

    if Enum.any?(rarities, &(&1.rarity == rarity)) do
      choice = [Access.key(rarity_choices_key(assigns), %{}), rarity]
      {:noreply, update(socket, :rarity_choices, &put_in(&1, choice, open?))}
    else
      {:noreply, socket}
    end
  end

  # No set is open any more: the visitor left its page meanwhile.
  def handle_event("rarity-toggled", _params, socket), do: {:noreply, socket}

  def handle_event("location-" <> _ = event, params, socket) do
    {:noreply, VisitorLocation.handle_event(event, params, socket)}
  end

  defp track_more_cards(socket, stock, loaded) do
    properties = Map.merge(list_properties(socket), %{stock: stock, loaded: loaded})
    Analytics.track(socket, "more_cards_loaded", properties)
  end

  defp load_more(%{assigns: %{filters: %{mode: :cards} = filters}} = socket) do
    {rows, more?, _count} =
      Cards.Guide.browse(filters, socket.assigns.loaded, socket.assigns.region.market)

    socket
    |> assign(
      loaded: socket.assigns.loaded + length(rows),
      more?: more?
    )
    |> stream(:cards, rows)
  end

  defp load_more(%{assigns: %{filters: filters, loaded: loaded}} = socket) do
    {rows, more?, _count} =
      ProductList.browse(
        sealed_filters(filters),
        loaded,
        DateTime.utc_now(),
        socket.assigns.region.market
      )

    socket
    |> assign(loaded: loaded + length(rows), more?: more?)
    |> stream(:products, rows)
  end

  # The search field's label: on a set page it filters that set's products and cards.
  defp search_label(:cards, _set_page), do: gettext("Szukaj karty")
  defp search_label(:products, nil), do: gettext("Szukaj produktu")
  defp search_label(:products, _set_page), do: gettext("Szukaj w tym secie")

  defp search_placeholder(:cards, _set_page), do: gettext("np. Pikachu")
  defp search_placeholder(:products, nil), do: gettext("np. ETB")
  defp search_placeholder(:products, _set_page), do: gettext("Szukaj w tym secie")

  # Whether the products list is searched or filtered: a set without products
  # has nothing to say "nothing found" about.
  defp narrowed?(%{query: query, kind: kind, expansion: expansion} = filters),
    do: query != "" or kind != nil or edition_value(filters) != nil or is_nil(expansion)

  defp result_label(count, :products),
    do: Format.products(count)

  # The line above a card list, in the page's words: its prices are the
  # Cardmarket trend, with "without delivery" stated exactly once: by the
  # set's banner above when it renders, else by this line itself. The markdown
  # page states it the same way.
  defp cards_prices_note(true),
    do: gettext("Cena to trend na Cardmarket w walucie tego kraju.")

  defp cards_prices_note(false),
    do: gettext("Cena to trend na Cardmarket, bez wysyłki, w walucie tego kraju.")

  # A card filter menu's closed label: the chosen band, or every price.
  defp band_choice(%{band: nil}), do: gettext("Wszystkie ceny")
  defp band_choice(%{band: band}), do: Format.band_label(band)

  # The order menu's closed label: the chosen price order, or the list's own.
  defp order_choice(%{sort: :asc}), do: gettext("Od najtańszej")
  defp order_choice(%{sort: :desc}), do: gettext("Od najdroższej")
  defp order_choice(%{mode: :cards, query: ""}), do: gettext("Od najdroższej")
  defp order_choice(%{mode: :cards}), do: gettext("Trafność")
  defp order_choice(_filters), do: gettext("Domyślnie")

  # The chip that clears the order: the list's own order, or a search's relevance.
  defp order_default_label(%{mode: :cards, query: ""}), do: gettext("Od najdroższej")
  defp order_default_label(%{mode: :cards}), do: gettext("Trafność")
  defp order_default_label(_filters), do: gettext("Domyślnie")

  defp order_default?(%{sort: nil}), do: true
  defp order_default?(%{mode: :cards, sort: :desc, query: ""}), do: true
  defp order_default?(_filters), do: false

  attr :id, :string, required: true
  attr :label, :string, required: true
  attr :chosen, :integer, default: 0
  slot :inner_block, required: true

  # A card filter as one of the site's menus (`guide-pop`): its summary names
  # the choice, so it stays readable closed, and a badge counts a choice off
  # the default. The panel holds the chips.
  defp card_menu(assigns) do
    ~H"""
    <details
      id={@id}
      class="guide-pop guide-card-menu"
      name="guide-pop"
      phx-mounted={JS.ignore_attributes(["open"])}
    >
      <summary data-track="filters_panel_opened">
        {@label}
        <.fluent_icon name={:chevron_down} class="guide-pop-chevron" />
        <span :if={@chosen > 0} class="guide-chosen">
          {@chosen}<span class="sr-only">{ngettext(" filtr", " filtry", @chosen)}</span>
        </span>
      </summary>
      <div class="guide-panel guide-filter">
        {render_slot(@inner_block)}
      </div>
    </details>
    """
  end

  attr :filters, :map, required: true

  # The list's order as the same menu: its summary names the order and a badge
  # counts a choice off the default, which for cards is the list's own order or
  # a search's relevance. The links are noindex variants of the plain list, so
  # they are nofollowed too.
  defp order_menu(assigns) do
    ~H"""
    <details
      id="guide-order-menu"
      class="guide-pop guide-order-menu"
      name="guide-pop"
      phx-mounted={JS.ignore_attributes(["open"])}
    >
      <summary id="guide-order-summary">
        <.fluent_icon name={:sort} class="guide-order-icon" />
        {order_choice(@filters)}
        <.fluent_icon name={:chevron_down} class="guide-pop-chevron" />
      </summary>
      <div class="guide-panel guide-filter">
        <nav id="guide-order" aria-labelledby="guide-order-title">
          <h2 id="guide-order-title">{gettext("Kolejność")}</h2>
          <ul>
            <li>
              <.link
                id="order-default"
                patch={list_path(@filters, sort: nil)}
                rel="nofollow"
                phx-click={close_menus()}
                aria-current={if(order_default?(@filters), do: "true")}
              >{order_default_label(@filters)}</.link>
            </li>
            <li>
              <.link
                id="order-asc"
                patch={list_path(@filters, sort: :asc)}
                rel="nofollow"
                phx-click={close_menus()}
                aria-current={if(@filters.sort == :asc, do: "true")}
              >{gettext("Od najtańszej")}</.link>
            </li>
            <li :if={@filters.mode == :products or @filters.query != ""}>
              <.link
                id="order-desc"
                patch={list_path(@filters, sort: :desc)}
                rel="nofollow"
                phx-click={close_menus()}
                aria-current={if(@filters.sort == :desc, do: "true")}
              >{gettext("Od najdroższej")}</.link>
            </li>
          </ul>
        </nav>
      </div>
    </details>
    """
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
        <main id="guide-main" class="guide-main" data-guide-url={@current_path}>
          <%= cond do %>
            <% @set_page && @filters.mode == :cards -> %>
              <.set_intro
                name={@filters.expansion_name}
                page={@set_page}
                close={list_path(@filters, expansion: nil, expansion_name: nil)}
                cards_href="#guide-results-title"
                singles?={true}
                shops?={Region.singles?(@region)}
              />
            <% @set_page -> %>
              <.set_intro
                name={@filters.expansion_name}
                page={@set_page}
                close={Paths.products()}
                shops?={Region.singles?(@region)}
              />
            <% true -> %>
              <.site_intro filters={@filters} />
          <% end %>
          <section
            id="guide-search"
            class="guide-search"
            aria-labelledby="guide-search-title"
            phx-hook="Stuck"
            phx-mounted={JS.ignore_attributes(["data-stuck"])}
          >
            <h2 id="guide-search-title" class="sr-only">
              {search_label(@filters.mode, @set_page)}
            </h2>
            <.form
              for={@form}
              id="guide-search-form"
              action={base_path(@filters)}
              method="get"
              phx-change="search"
              phx-submit="search"
            >
              <label for="guide-search-query" class="guide-search-label">
                {search_label(@filters.mode, @set_page)}
              </label>
              <div class="guide-search-field">
                <.fluent_icon name={:search} class="guide-search-icon" />
                <.input
                  field={@form[:q]}
                  type="text"
                  id="guide-search-query"
                  class="guide-search-input"
                  maxlength="100"
                  autocomplete="off"
                  phx-debounce="300"
                  placeholder={search_placeholder(@filters.mode, @set_page)}
                />
                <.link
                  :if={Paths.scanner()}
                  id="guide-search-camera"
                  class="scanner-camera"
                  href={Paths.scanner()}
                  title={gettext("Skanuj kartę aparatem")}
                >
                  <.fluent_icon name={:camera} class="scanner-camera-icon" />
                  <span class="sr-only">{gettext("Skanuj kartę aparatem")}</span>
                </.link>
              </div>
              <input
                :if={@filters.mode == :cards and @filters.expansion}
                type="hidden"
                name="rozszerzenie"
                value={@filters.expansion}
              />
              <input
                :if={@filters.mode == :cards and @filters.shops_only}
                type="hidden"
                name="dostepne"
                value="1"
              />
              <input :if={@filters.kind} type="hidden" name="rodzaj" value={@filters.kind} />
              <input
                :if={edition_value(@filters)}
                type="hidden"
                name="wersja"
                value={edition_value(@filters)}
              />
              <input
                :if={@filters.band}
                type="hidden"
                name="cena"
                value={Bands.value(@filters.band)}
              />
              <input
                :if={@filters.sort}
                type="hidden"
                name="sort"
                value={Atom.to_string(@filters.sort)}
              />
            </.form>
            <nav id="guide-mode" class="guide-mode" aria-label={gettext("Szukaj w katalogu")}>
              <%!-- The home page's search across both, as its search bar's first choice. --%>
              <.link
                id="mode-all"
                navigate={Paths.home(SiteSearch.query_params(@filters.query))}
              >{gettext("Wszystko")}</.link>
              <%= if @filters.mode == :products do %>
                <.kind_menu filters={@filters} facets={@facets} />
              <% else %>
                <.link
                  id="mode-products"
                  patch={
                    list_path(@filters,
                      mode: :products,
                      kind: nil,
                      edition: default_edition(@filters.expansion)
                    )
                  }
                >{gettext("Produkty")}</.link>
              <% end %>
              <.link
                id="mode-cards"
                patch={list_path(@filters, mode: :cards, kind: nil, edition: nil)}
                aria-current={if(@filters.mode == :cards, do: "true")}
              >{gettext("Karty")}</.link>
            </nav>
          </section>

          <div class="guide-browse">
            <.set_column filters={@filters} facets={@facets} all_expansions?={@all_expansions?} />
            <section class="guide-results" aria-labelledby="guide-results-title">
              <div class="guide-results-heading">
                <h2 id="guide-results-title" tabindex="-1">
                  {gettext("Wyniki")}
                </h2>
                <.order_menu :if={@filters.mode == :products} filters={@filters} />
                <p id="guide-result-count" aria-live="polite">
                  {cond do
                    @filters.mode == :cards ->
                      card_count_label(@result_count, @cards_stock, @cards_main_count)

                    @set_card_count ->
                      gettext("%{products} i %{cards}",
                        products: result_label(@result_count, :products),
                        cards: Format.cards(@set_card_count)
                      )

                    true ->
                      result_label(@result_count, @filters.mode)
                  end}
                </p>
              </div>
              <div :if={@filters.mode == :cards} id="guide-card-filters" class="guide-card-filters">
                <.card_menu
                  id="guide-band-menu"
                  label={band_choice(@filters)}
                  chosen={if(@filters.band, do: 1, else: 0)}
                >
                  <nav
                    :if={@card_bands != []}
                    id="guide-card-bands"
                    aria-labelledby="guide-card-bands-title"
                  >
                    <h2 id="guide-card-bands-title">{gettext("Cena na Cardmarket")}</h2>
                    <ul>
                      <li>
                        <.link
                          id="band-all"
                          patch={list_path(@filters, band: nil)}
                          rel="nofollow"
                          phx-click={close_menus()}
                          aria-current={if(is_nil(@filters.band), do: "true")}
                        >
                          {gettext("Wszystkie ceny")}<span
                            :if={!is_nil(@card_band_counts.total)}
                            class="guide-filter-count"
                          >{Format.number(@card_band_counts.total)}</span>
                        </.link>
                      </li>
                      <li :for={{band, count} <- @card_band_counts.bands}>
                        <.link
                          id={"band-#{Bands.value(band)}"}
                          patch={list_path(@filters, band: band)}
                          rel="nofollow"
                          phx-click={close_menus()}
                          aria-current={if(@filters.band == band, do: "true")}
                        >
                          {Format.band_label(band)}<span
                            :if={!is_nil(count)}
                            class="guide-filter-count"
                          >{Format.number(count)}</span>
                        </.link>
                      </li>
                      <li>
                        <.link
                          id="band-brak"
                          patch={list_path(@filters, band: :missing)}
                          rel="nofollow"
                          phx-click={close_menus()}
                          aria-current={if(@filters.band == :missing, do: "true")}
                        >
                          {Format.band_label(:missing)}<span
                            :if={!is_nil(@card_band_counts.missing)}
                            class="guide-filter-count"
                          >{Format.number(@card_band_counts.missing)}</span>
                        </.link>
                      </li>
                    </ul>
                  </nav>
                  <p class="guide-note">
                    {if(@filters.shops_only,
                      do:
                        gettext(
                          "Przedziały liczą karty na stanie w sklepach. Karty bez ceny Cardmarket są poza przedziałami."
                        ),
                      else:
                        gettext(
                          "Przedziały liczą wszystkie karty. Karty bez ceny Cardmarket są poza przedziałami."
                        )
                    )}
                  </p>
                </.card_menu>
                <.link
                  :if={Region.singles?(@region)}
                  id="guide-shops-only"
                  class="guide-shops-toggle"
                  patch={list_path(@filters, shops_only: not @filters.shops_only)}
                  rel="nofollow"
                  aria-current={if(@filters.shops_only, do: "true")}
                >
                  {gettext("Tylko w sklepach")}
                </.link>
                <.order_menu filters={@filters} />
              </div>
              <p
                :if={@filters.mode == :cards && @cards_main_count > 0}
                id="guide-cards-prices-note"
                class="guide-note guide-prices-note"
              >
                {cards_prices_note(@cards_set_banner?)}
              </p>
              <p
                :if={
                  @filters.mode == :products && @other_edition_count > 0 &&
                    (@result_count > 0 or (@set_card_count || 0) > 0)
                }
                id="guide-other-editions"
                class="guide-note guide-other-editions"
              >
                {Format.other_edition_products(@other_edition_count)} –
                <.link patch={list_path(@filters, edition: nil)}>{gettext("pokaż")}</.link>
              </p>
              <p
                :if={@filters.mode == :products && @list_prices_note}
                id="guide-prices-note"
                class="guide-note guide-prices-note"
              >
                {@list_prices_note}
              </p>
              <p
                :if={@filters.mode == :products && @filters.sort}
                id="guide-sort-note"
                class="guide-note guide-sort-note"
              >
                {gettext("Kolejność według ceny z ofert sklepów, które sprawdzamy.")}
              </p>
              <ul
                id="guide-products"
                class="guide-products"
                phx-update="stream"
                data-track-positions
              >
                <%!-- Stays in the render (a stream container keeps what no longer renders); only:block shows it where nothing is found. --%>
                <li
                  id="guide-products-empty"
                  class={[
                    "guide-empty hidden",
                    (@filters.mode == :cards or
                       (narrowed?(@filters) and @result_count == 0 and (@set_card_count || 0) == 0)) &&
                      "only:block"
                  ]}
                >
                  <%= cond do %>
                    <% @filters.mode == :cards && @filters.band && @rate_missing? -> %>
                      {gettext(
                        "Nie mamy teraz kursu NBP, więc nie zawęzimy listy do tego przedziału cenowego."
                      )}
                    <% @filters.mode == :cards && @filters.band == :missing && @cards_found? -> %>
                      {gettext("Wszystkie karty na tej liście mają cenę Cardmarket.")}
                    <% @filters.mode == :cards && @filters.band && @filters.band != :missing && !@filters.shops_only -> %>
                      {gettext("Nie mamy w tym przedziale cenowym żadnej karty.")}
                    <% @filters.mode == :cards && @filters.band && @filters.band != :missing -> %>
                      {gettext("Nie mamy w tym przedziale cenowym karty w sklepach.")}
                    <% @filters.mode == :cards && @filters.shops_only && @cards_elsewhere? -> %>
                      {gettext("Nie ma teraz takiej karty w sklepach.")}
                      <.link
                        id="guide-empty-all-cards"
                        patch={list_path(@filters, shops_only: false)}
                      >{gettext("Pokaż wszystkie karty")}</.link>
                    <% @filters.mode == :cards -> %>
                      {gettext("Nie znaleźliśmy takiej karty. Wpisz angielską nazwę, np. Pikachu.")}
                    <% true -> %>
                      {gettext("Nic nie znaleźliśmy.")}
                      <p
                        :if={@other_edition_count > 0 and @result_count == 0}
                        id="guide-empty-other-editions"
                        class="guide-empty-other-editions"
                      >
                        {Format.other_edition_products(@other_edition_count)} –
                        <.link patch={list_path(@filters, edition: nil)}>{gettext("pokaż")}</.link>
                      </p>
                      <.link
                        :if={@card_matches > 0}
                        id="guide-empty-cards"
                        patch={list_path(@filters, mode: :cards, kind: nil, edition: nil)}
                      >{gettext("Pokaż pasujące karty: %{count}", count: @card_matches)}</.link>
                  <% end %>
                  <.link
                    :if={not (@filters.mode == :cards && @filters.shops_only && @cards_elsewhere?)}
                    id="guide-empty-reset"
                    patch={
                      if(@filters.mode == :cards or is_nil(@set_page),
                        do:
                          list_path(@filters,
                            query: "",
                            expansion: nil,
                            expansion_name: nil,
                            kind: nil,
                            edition: default_edition(nil),
                            band: nil,
                            sort: nil,
                            shops_only: false
                          ),
                        else: list_path(@filters, query: "")
                      )
                    }
                  >{cond do
                    @filters.mode == :cards -> gettext("Pokaż wszystkie karty")
                    @set_page -> gettext("Wyczyść wyszukiwanie")
                    true -> gettext("Pokaż wszystkie produkty")
                  end}</.link>
                </li>
                <li :for={{dom_id, summary} <- @streams.products} id={dom_id} class="guide-product">
                  <.product_row
                    summary={summary}
                    priority={summary.product.id == @priority_product_id}
                    delivery_noted?={@delivery_noted?}
                    cardmarket?
                  />
                </li>
                <.card_row
                  :for={{dom_id, row} <- @streams.cards}
                  id={dom_id}
                  row={row}
                />
              </ul>
              <div :if={@more?} class="guide-more">
                <button
                  id="guide-more"
                  type="button"
                  phx-click="more"
                  phx-disable-with={gettext("Wczytuję…")}
                >
                  {gettext("Pokaż więcej")}
                </button>
                <p>
                  {gettext("Pokazano %{loaded} z %{count}.",
                    loaded: Format.number(@loaded),
                    count:
                      Format.number(
                        if(@filters.mode == :cards, do: @cards_main_count, else: @result_count)
                      )
                  )}
                </p>
              </div>
              <div
                :if={@filters.mode == :products && @set_cards}
                id="set-content"
                class="guide-set"
              >
                <.pull_rates
                  :if={!@set_cards.promo?}
                  pull_rates={@set_cards.pull_rates}
                  standard_pack_size={@set_cards.standard_pack_size}
                />
                <.set_cards
                  rarities={@set_cards.rarities}
                  cards_source_url={@set_cards.cards_source_url}
                  priced_on={@set_cards.priced_on}
                  logo_url={@set_cards.logo_url}
                  pulled?={!@set_cards.promo?}
                  choices={Map.get(@rarity_choices, {@filters.expansion, @filters.query}, %{})}
                  query={@filters.query}
                  total={@set_page.set.card_count}
                />
              </div>
            </section>
          </div>
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end
end
