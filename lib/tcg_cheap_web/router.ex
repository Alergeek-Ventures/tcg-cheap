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
  TCG Cheap buying guide: a Cardmarket sealed Pokémon catalogue and English singles, shop offers
  matched to them automatically, and daily prices. Your job is keeping offer matching correct;
  each tool's description has its own rules.
  - Sealed: shop_status, then list_unmatched_offers and explain_match. assign_offer the catalogue
    product (search_products); exclude_offer what is not one (accessory, bundle, other game).
    Audit list_matched_offers and list_held_offers.
  - Singles: shop_status, then list_unmatched_card_offers, explain_card_match and search_cards.
    assign_card_offer the exact card, never an English one to a non-English offer;
    exclude_card_offer a non-card. Audit list_matched_card_offers with suspicious=true.
  - When unsure, leave the offer: a wrong match poisons the price history. Fix a wrong match
    first, then remove_price_points the past days it wrote (list_price_history).
  - Retail chains (Lidl, Rossmann, Żabka…) publish no feed: check their leaflets and deal posts
    and record_retail_deal each Pokémon TCG price not yet in list_retail_deals.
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

      # The graded, shops and deck pages have no preview of their own, and the cards one
      # would price a list no crawler asked for; they keep the home page's card.
      for {page, slug} <- region.pages,
          page not in [:bot, :scanner, :graded_cards, :shops, :deck_price] do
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
                   deck_price: DeckLive,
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
