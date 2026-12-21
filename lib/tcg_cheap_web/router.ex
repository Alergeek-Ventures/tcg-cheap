defmodule TcgCheapWeb.Router do
  use TcgCheapWeb, :router
  use AshAuthentication.Phoenix.Router

  import Backpex.Router
  import Oban.Web.Router
  import Phoenix.LiveDashboard.Router

  # sobelow_skip ["Config.CSP"]
  # CSP is generated per request by TcgCheapWeb.CSPNonce, which Sobelow cannot trace through the custom plug.
  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {TcgCheapWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers

    plug TcgCheapWeb.CSPNonce

    plug :load_from_session
  end

  # The report form's photo upload, called by analytics.js with the page's CSRF token.
  pipeline :report_photo do
    plug :accepts, ["json"]
    plug :fetch_session
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :admin do
    plug TcgCheapWeb.AdminAuth
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # The card scanner compiles its model with WebAssembly threads, which browsers
  # run only in a cross-origin isolated document: the opener policy separates it
  # from other documents, the embedder policy from other origins' resources.
  # `credentialless` still lets cross-origin card images load, just without
  # cookies.
  pipeline :cross_origin_isolated do
    plug :cross_origin_isolation
  end

  defp cross_origin_isolation(conn, _opts) do
    conn
    |> Plug.Conn.put_resp_header("cross-origin-opener-policy", "same-origin")
    |> Plug.Conn.put_resp_header("cross-origin-embedder-policy", "credentialless")
  end

  @mcp_instructions """
  TCG Cheap buying guide: a Cardmarket sealed Pokémon catalogue, offers from Polish shops matched
  to it automatically, and daily prices. Your job is keeping offer matching correct:
  1. shop_status: are fetches recent, and how much of each shop matches?
  2. list_unmatched_offers, then explain_match to see why a title does not match.
  3. If the product is in the catalogue (search_products), assign_offer; if the offer is not a
     catalogue product (accessory, bundle, other game), exclude_offer. When unsure, leave it:
     a wrong match poisons the price history.
  4. list_matched_offers: audit automatic matches; fix a wrong one with assign_offer or exclude_offer.
  5. list_held_offers: automatic matches far cheaper than other shops, held out of prices. Check
     the shop's page and photo for the edition, then assign_offer or exclude_offer.
  6. list_manual_decisions and clear_manual_decision: review or undo manual decisions.
  list_price_history shows the stored days a wrong match priced; fix the match first (that
  recomputes today's price at once), then remove_price_points the past days it wrote - each
  day's whole shop price.
  Daily English singles workflow: check shop_status singles counts, list_unmatched_card_offers
  (filter shop/reason/set), explain_card_match, then search_cards. assign_card_offer fixes an exact
  identity; exclude_card_offer rejects a non-card. Never assign non-English cards to English ones.
  list_matched_card_offers suspicious=true audits price and variant outliers; special patterned
  prints have no reference. list_card_decisions and clear_card_decision review and undo decisions.
  enqueue_card_sync copies the English sets needed by singles matching. Singles decisions never
  recompute sealed prices. enqueue_scanner_embeddings embeds new cards for the card scanner (also
  run daily): recognition happens in the visitor's browser, the server only embeds new cards.
  get_report_photo shows the picture of a card a visitor reported from the scanner.
  set_product_eans maintains verified barcodes for matching.
  set_product_contents records what a box holds (items, a fixed deck's cards, sources) for its page.
  set_product_photo replaces missing, tiny or wrong shop photos with a checked one.
  set_pull_rates records a set's estimated pull rates for its single booster's page, once
  enqueue_card_sync (also run daily) has copied the set's cards. record_unofficial_set_cards
  records a new set's published card list until TCGdex lists the set.
  set_expansion_logo records a checked logo for an expansion's tile in the public expansion filter.
  list_suggested_prices shows REBEL's suggested retail prices; decide_suggested_price assigns an
  unmatched one to its exact product (same number of units) or keeps it unmatched.
  Retail chains (Lidl, Rossmann, Żabka…) publish no feed: check their leaflets and deal posts,
  record_retail_deal each Pokémon TCG price with its days and source, list_retail_deals to avoid
  duplicates and remove_retail_deal a wrong one.
  Write tools recompute prices at once. enqueue_shop_fetch and enqueue_catalogue_import refresh
  the data in the background. Shops abroad need their currency's NBP rate from the last week:
  enqueue_exchange_rate_fetch gets one before such a shop's fetch.
  """

  # AI agents (see the tools of TcgCheap.Sealed and TcgCheap.Cards): a bearer
  # token, no session or cookies. The dev server listens on every interface,
  # so only its loopback requests go without one.
  pipeline :mcp do
    plug TcgCheapWeb.TokenAuth,
      token: :mcp,
      realm: "tcg_cheap_mcp",
      admit_loopback: Mix.env() == :dev
  end

  # Scripts (the nightly maintenance run): the REST API at /api/v1, generated
  # by AshJsonApi from the same actions as the MCP tools. Its own token, so
  # MCP_API_TOKEN and API_TOKEN can be revoked separately.
  pipeline :rest_api do
    plug TcgCheapWeb.TokenAuth,
      token: :api,
      realm: "tcg_cheap_api",
      admit_loopback: Mix.env() == :dev
  end

  # Poland's home page is the root (`TcgCheapWeb.Paths`).
  pipeline :chosen_region do
    plug TcgCheapWeb.ChosenRegion
  end

  scope "/", TcgCheapWeb do
    get "/#{TcgCheapWeb.Region.poland().code}", RegionController, :polish_home
    get "/media/tcgdex/:hash/:size", RemoteImageController, :show
    # The card scanner's model and index: content-addressed, immutable, no session or cookies.
    get "/scanner/index/:file", ScannerAssetController, :index
    get "/scanner/model/:file", ScannerAssetController, :model
    get "/img/*path", StoredImageController, :show
    get "/sitemap.xml", CrawlController, :sitemap

    for region <- TcgCheapWeb.Region.all() do
      get "/sitemap-#{region.code}.xml", CrawlController, :region_sitemap,
        assigns: %{sitemap_region: region.code}
    end

    get "/robots.txt", CrawlController, :robots
    get "/llms.txt", CrawlController, :llms

    get "/.well-known/http-message-signatures-directory",
        CrawlController,
        :signatures_directory
  end

  # Each region's routes come from its definition (`TcgCheap.Country.region/0`),
  # in its own path segments (`TcgCheapWeb.Paths`); its articles and bot page
  # only where it lists them.
  @regions TcgCheapWeb.Region.all()

  # Machine-readable pages (Markdown for AI agents, reached through
  # TcgCheapWeb.MarkdownNegotiation, and link-preview cards): no session,
  # cookies or HTML. Each in its region's default language.
  for region <- @regions do
    %{code: code, slugs: %{products: products, expansions: expansions, cards: cards}} = region

    pipeline :"default_language_#{code}" do
      plug TcgCheapWeb.Locale, {code, :default_language}
    end

    scope "/md/#{code}", TcgCheapWeb do
      pipe_through :"default_language_#{code}"

      get "/", MarkdownController, :home
      get "/#{products}", MarkdownController, :products
      get "/#{cards}", MarkdownController, :cards

      # The bot page and the scanner have no Markdown version.
      for {page, slug} <- region.pages,
          page not in [:bot, :scanner],
          do: get("/#{slug}", MarkdownController, page)

      get "/#{products}/:slug", MarkdownController, :product
      get "/#{expansions}/:slug", MarkdownController, :expansion
      get "/#{expansions}/:slug/#{cards}/:card_slug", MarkdownController, :single

      # The region's own articles, under their slugs in its language; the
      # paths above match first.
      get "/:slug", MarkdownController, :article
    end

    # Link-preview cards for crawlers: no session, cookies or HTML. A region's
    # other pages share its home page's card; the cards of sets and cards show
    # the card prices of the region's shops, so only where they sell singles.
    scope "/og/#{code}", TcgCheapWeb do
      pipe_through :"default_language_#{code}"

      get "/", SocialImageController, :home
      get "/#{products}/:slug", SocialImageController, :product

      # The graded and shops lists have no preview of their own, and the cards one
      # would price a list no crawler asked for; they keep the home page's card.
      for {page, slug} <- region.pages, page not in [:bot, :scanner, :graded_cards, :shops] do
        get "/#{slug}",
            SocialImageController,
            if(page == :booster_prices, do: :boosters, else: page)
      end

      if TcgCheapWeb.Region.singles?(region) do
        get "/#{cards}", SocialImageController, :cards
        get "/#{expansions}/:slug", SocialImageController, :expansion
        get "/#{expansions}/:slug/#{cards}/:card_slug", SocialImageController, :card
      end

      # Any other one-segment path is a region article, which shares the home
      # page's card (TcgCheapWeb.SEO.home_image/0); the paths above match first.
      get "/:slug", SocialImageController, :article
    end
  end

  scope "/", TcgCheapWeb do
    pipe_through :api

    get "/health", HealthController, :index, log: false
    get "/health/live", HealthController, :live, log: false
  end

  scope "/mcp" do
    pipe_through :mcp

    forward "/", AshAi.Mcp.Router,
      otp_app: :tcg_cheap,
      mcp_name: "TCG Cheap buying guide",
      instructions: @mcp_instructions,
      tools: [
        :list_unmatched_card_offers,
        :list_matched_card_offers,
        :list_card_decisions,
        :explain_card_match,
        :search_cards,
        :assign_card_offer,
        :exclude_card_offer,
        :clear_card_decision,
        :shop_status,
        :list_unmatched_offers,
        :list_matched_offers,
        :list_held_offers,
        :list_manual_decisions,
        :search_products,
        :get_product,
        :explain_match,
        :assign_offer,
        :exclude_offer,
        :clear_manual_decision,
        :list_price_history,
        :remove_price_points,
        :set_product_eans,
        :set_product_contents,
        :set_product_photo,
        :set_pull_rates,
        :record_unofficial_set_cards,
        :set_expansion_logo,
        :enqueue_shop_fetch,
        :enqueue_catalogue_import,
        :enqueue_card_sync,
        :enqueue_scanner_embeddings,
        :get_report_photo,
        :enqueue_exchange_rate_fetch,
        :list_suggested_prices,
        :decide_suggested_price,
        :enqueue_suggested_price_fetch,
        :list_retail_deals,
        :record_retail_deal,
        :remove_retail_deal
      ]
  end

  # The REST API for scripts, behind its own bearer token; the OpenAPI spec
  # it serves (/api/v1/open_api) is behind the same auth.
  scope "/api/v1" do
    pipe_through :rest_api

    forward "/", TcgCheapWeb.ApiRouter
  end

  scope "/", TcgCheapWeb do
    pipe_through :browser

    get "/trade", LegacyRedirectController, :home
    get "/cards/:tcgdex_id", LegacyRedirectController, :home
  end

  scope "/", TcgCheapWeb do
    pipe_through :browser

    get "/lang/:locale", LocaleController, :update
    get "/region/:code", RegionController, :switch
  end

  pipeline :single_canonical do
    plug TcgCheapWeb.SingleCanonical
  end

  pipeline :set_canonical do
    plug TcgCheapWeb.SetCanonical
  end

  pipeline :article_route do
    plug TcgCheapWeb.ArticleRoute
  end

  # A region's public pages share history and LiveView navigation. Crossing a
  # live_session boundary forces a full document reload, including on Safari:
  # switching regions reloads anyway.
  for region <- @regions do
    %{code: code, slugs: %{products: products, expansions: expansions, cards: cards}} = region

    pipeline :"region_#{code}" do
      plug TcgCheapWeb.Locale, code
    end

    # The card scanner is a tool of its own: its own session makes every visit
    # a full document load, so even a LiveView navigation arrives with the
    # cross-origin isolation headers the in-browser model needs. It is declared
    # before the guide's session: routes match in definition order, and the
    # guide's one-segment article route would shadow the scanner's slug.
    # The scanner is the camera and its sheet alone: no footer, no search bar.
    live_session :"scanner_#{code}",
      on_mount: [{TcgCheapWeb.Locale, code}],
      session: {TcgCheapWeb.Locale, :session, []} do
      scope "/#{code}", TcgCheapWeb do
        pipe_through [:browser, :"region_#{code}", :cross_origin_isolated]

        for {page, slug} <- region.pages, page == :scanner do
          live "/#{slug}", ScannerLive, :scanner
        end
      end
    end

    live_session :"guide_#{code}",
      on_mount: [{TcgCheapWeb.Locale, code}, TcgCheapWeb.SiteFooter, TcgCheapWeb.SiteSearch],
      session: {TcgCheapWeb.Locale, :session, []} do
      scope "/#{code}", TcgCheapWeb do
        pipe_through [:browser, :"region_#{code}"]

        live "/#{products}/:slug", ProductLive
        # The card list, the products list's equal; its expansion stays a filter.
        live "/#{cards}", BrowseLive, :cards

        for {page, slug} <- region.pages, page != :scanner do
          live "/#{slug}",
               Map.fetch!(
                 %{
                   booster_prices: BoosterPriceLive,
                   expensive_cards: ExpensiveCardsLive,
                   card_value: CardValueLive,
                   graded_cards: GradedCardsLive,
                   bot: BotLive,
                   shops: ShopsLive
                 },
                 page
               )
        end
      end

      if TcgCheapWeb.Region.poland?(region) do
        scope "/", TcgCheapWeb do
          pipe_through [:browser, :chosen_region, :"region_#{code}", :set_canonical]

          live "/", HomeLive
        end
      end

      scope "/#{code}", TcgCheapWeb do
        pipe_through [:browser, :"region_#{code}", :set_canonical]

        unless TcgCheapWeb.Region.poland?(region), do: live("/", HomeLive)
        live "/#{products}", BrowseLive, :index
        live "/#{expansions}/:slug", BrowseLive, :expansion
      end

      scope "/#{code}", TcgCheapWeb do
        pipe_through [:browser, :"region_#{code}", :single_canonical]

        live "/#{expansions}/:slug/#{cards}/:card_slug", SingleLive
      end

      # The region's articles last: any other one-segment path is a page above,
      # and a slug no article has is a 404 before the LiveView mounts
      # (TcgCheapWeb.ArticleRoute).
      scope "/#{code}", TcgCheapWeb do
        pipe_through [:browser, :"region_#{code}", :set_canonical, :article_route]

        live "/:slug", ArticleLive
      end
    end
  end

  scope "/report", TcgCheapWeb do
    pipe_through :report_photo

    post "/photos", ReportPhotoController, :create
    get "/photos/:token", ReportPhotoController, :check
  end

  scope "/admin", TcgCheapWeb do
    pipe_through [:browser, :admin]

    get "/report-photos/:id", ReportPhotoController, :show
  end

  scope "/admin", TcgCheapWeb do
    pipe_through :browser

    get "/sign-in", AdminSessionController, :new
    post "/sign-in", AdminSessionController, :create
    delete "/sign-out", AdminSessionController, :delete
  end

  scope "/admin", TcgCheapWeb.Admin do
    pipe_through [:browser, :admin]

    live_dashboard "/dashboard",
      metrics: {TcgCheapWeb.Telemetry, :metrics},
      ecto_repos: [TcgCheap.Repo],
      allow_destructive_actions: false,
      additional_pages: [live_logs: LiveDashboardLogger],
      request_logger: true,
      csp_nonce_assign_key: :csp_nonce,
      on_mount: [
        AshAuthentication.Phoenix.LiveSession,
        {TcgCheapWeb.AdminAuth, :require_admin},
        LiveDashboardLogger.Hooks
      ]

    oban_dashboard("/oban",
      oban_name: Oban,
      resolver: TcgCheapWeb.ObanResolver,
      csp_nonce_assign_key: :csp_nonce,
      on_mount: [
        AshAuthentication.Phoenix.LiveSession,
        {TcgCheapWeb.AdminAuth, :require_admin}
      ]
    )

    backpex_routes()

    ash_authentication_live_session :admin_review,
      on_mount: [{TcgCheapWeb.AdminAuth, :require_admin}, Backpex.InitAssigns] do
      live "/buying-guide", BuyingGuideLive
    end
  end
end
