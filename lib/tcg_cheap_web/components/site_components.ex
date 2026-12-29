defmodule TcgCheapWeb.SiteComponents do
  @moduledoc "The public pages' chrome: the masthead with its region and language controls, the footer, the cookie notice and the report form."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards.Graded
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{Article, Format, Languages, Paths, Region, SEO}

  @doc """
  The guides the footer and the home page's Markdown link: every topic the
  region lists a page on. Poland's three keep the chrome's names; a region's
  own article is named as it is written, in its language, which the link states
  (the chrome around it stays the visitor's). A region that keeps its articles
  out of its menus shows only its own pages
  (`TcgCheapWeb.Article.listed_topics/1`). llms.txt asks for other `topics`.
  """
  @spec guides([atom()]) :: [%{path: String.t(), title: String.t(), lang: String.t() | false}]
  def guides(topics \\ Article.listed_topics(Region.current())) do
    region = Region.current()

    for topic <- topics,
        path = Paths.page_path(region, {:article, topic}) do
      own? = not Map.has_key?(region.pages, topic)
      %{path: path, title: guide_title(region, topic), lang: own? && region.language}
    end
  end

  defp guide_title(%{pages: pages}, topic) when is_map_key(pages, topic),
    do: built_in_title(topic)

  defp guide_title(region, topic) do
    module = Article.for_topic(region, topic) || raise "no article #{topic}"
    Article.link_title(module, region)
  end

  defp built_in_title(:booster_prices), do: gettext("Ile kosztuje booster Pokémon?")
  defp built_in_title(:expensive_cards), do: gettext("Najdroższe karty Pokémon")
  defp built_in_title(:card_value), do: gettext("Ile jest warta twoja karta?")

  @doc """
  The public masthead: the wordmark, linking to the region's guide, the
  region and language control and optional controls; under it, the region
  hint (`TcgCheapWeb.Locale`) when there is one.
  """
  attr :id, :string, default: "site-header"
  attr :region, Region, default: nil
  attr :locale, :string, default: nil
  attr :current_path, :string, default: "/"
  attr :region_hint, :string, default: nil
  slot :inner_block

  def site_header(assigns) do
    ~H"""
    <header id={@id} class="site-header">
      <.link id="site-wordmark" class="site-wordmark" navigate={Paths.home()}>
        <img src={~p"/images/tcg-cheap.webp"} alt="TCG Cheap" width="135" height="32" />
      </.link>
      <.locale_control
        :if={@region && @locale}
        region={@region}
        locale={@locale}
        current_path={@current_path}
      />
      {render_slot(@inner_block)}
    </header>
    <.region_hint
      :if={@region && @region_hint}
      region={@region}
      suggested={Region.fetch!(@region_hint)}
      current_path={@current_path}
    />
    """
  end

  attr :region, Region, required: true
  attr :locale, :string, required: true
  attr :current_path, :string, required: true

  # The region (which shops, prices and delivery) and the language (only the
  # text) are chosen apart, but moving to another region resets the language
  # to that region's own (`RegionController.switch/2`). Each option is a link,
  # so both work without JavaScript; preferences.js also keeps the chosen
  # language in localStorage and forgets it on a region link
  # (`data-language-reset`).
  # At most four languages show: the region's own (`Region`), with the chosen
  # one in the last place when it is not among them; the others wait behind
  # "more".
  defp locale_control(%{region: region, locale: locale} = assigns) do
    languages =
      if locale in region.languages,
        do: region.languages,
        else: Enum.take(region.languages, 3) ++ [locale]

    assigns =
      assign(assigns, languages: languages, more_languages: Region.languages() -- languages)

    ~H"""
    <details
      id="guide-locale"
      class="guide-locale"
      phx-mounted={JS.ignore_attributes(["open"])}
    >
      <summary
        id="guide-locale-summary"
        class="guide-locale-summary"
        aria-label={
          gettext("Kraj i język: %{region}, %{language}",
            region: @region.country.name(),
            language: Languages.get(@locale).name()
          )
        }
      >
        <img src={flag(@region.code)} alt="" width="21" height="14" />{String.upcase(@locale)}
      </summary>
      <div class="guide-locale-panel">
        <nav id="guide-region" aria-labelledby="guide-region-title">
          <h2 id="guide-region-title">{gettext("Kraj")}</h2>
          <p class="guide-note">{gettext("Sklepy, ceny i dostawa")}</p>
          <ul>
            <li :for={region <- Region.all()}>
              <a
                id={"region-#{region.code}"}
                href={~p"/region/#{region.code}?#{[path: @current_path]}"}
                rel="nofollow"
                aria-current={if(region.code == @region.code, do: "true")}
                data-language-reset={region.code != @region.code}
                data-track="region_changed"
                data-track-to={region.code}
              >
                <img src={flag(region.code)} alt="" width="21" height="14" />
                <span class="guide-locale-name">
                  {region.country.name()}
                  <span class="guide-locale-currency">
                    · {Format.currency_symbol(region.market.currency)}
                  </span>
                </span>
                <.fluent_icon
                  :if={region.code == @region.code}
                  name={:checkmark_circle}
                  class="guide-locale-check"
                />
              </a>
            </li>
          </ul>
        </nav>
        <nav id="guide-language" aria-labelledby="guide-language-title">
          <h2 id="guide-language-title">{gettext("Język strony")}</h2>
          <.language_links
            languages={@languages}
            locale={@locale}
            current_path={@current_path}
          />
          <details
            :if={@more_languages != []}
            id="guide-language-more"
            class="guide-language-more"
            phx-mounted={JS.ignore_attributes(["open"])}
          >
            <summary id="guide-language-more-summary">
              {gettext("Więcej języków")}<.fluent_icon
                name={:chevron_down}
                class="guide-language-more-chevron"
              />
            </summary>
            <.language_links
              languages={@more_languages}
              locale={@locale}
              current_path={@current_path}
            />
          </details>
        </nav>
      </div>
    </details>
    """
  end

  attr :languages, :list, required: true
  attr :locale, :string, required: true
  attr :current_path, :string, required: true

  defp language_links(assigns) do
    ~H"""
    <ul>
      <li :for={language <- @languages}>
        <a
          id={"language-#{language}"}
          href={~p"/lang/#{language}?#{[return_to: @current_path]}"}
          rel="nofollow"
          lang={language}
          hreflang={language}
          aria-current={if(language == @locale, do: "true")}
          data-language={language}
          data-track="language_changed"
          data-track-to={language}
        >
          <span class="guide-locale-name">{Languages.get(language).name()}</span>
          <.fluent_icon
            :if={language == @locale}
            name={:checkmark_circle}
            class="guide-locale-check"
          />
        </a>
      </li>
    </ul>
    """
  end

  attr :region, Region, required: true
  attr :suggested, Region, required: true
  attr :current_path, :string, required: true

  # In the suggested region's language: the visitor may not read this one.
  # Staying chooses the current region, which ends the hint.
  defp region_hint(assigns) do
    assigns =
      Gettext.with_locale(TcgCheapWeb.Gettext, assigns.suggested.language, fn ->
        assign(assigns,
          text: assigns.suggested.country.hint(),
          switch: assigns.suggested.country.hint_switch(),
          stay: gettext("Zostań tutaj"),
          country: assigns.suggested.country.name()
        )
      end)

    ~H"""
    <aside
      id="region-hint"
      class="region-hint"
      lang={@suggested.language}
      aria-label={@country}
    >
      <p>
        <img src={flag(@suggested.code)} alt="" width="21" height="14" />{@text}
      </p>
      <a
        id="region-hint-switch"
        class="region-hint-switch"
        href={~p"/region/#{@suggested.code}?#{[path: @current_path]}"}
        rel="nofollow"
        data-language-reset
        data-track="region_hint_followed"
        data-track-to={@suggested.code}
      >{@switch}</a>
      <a
        id="region-hint-stay"
        class="region-hint-stay"
        href={~p"/region/#{@region.code}?#{[path: @current_path]}"}
        rel="nofollow"
        data-track="region_hint_dismissed"
      >{@stay}</a>
    </aside>
    """
  end

  defp flag(code), do: ~p"/images/flags/#{code <> ".svg"}"

  attr :sets, :list, required: true, doc: "the newest sets (`TcgCheapWeb.SiteFooter`)"

  @doc """
  The public footer: the newest sets and the guide's own pages, so every page
  leads to them, then who built it.
  """
  def site_footer(assigns) do
    region = Region.current()
    # A region without a shop has no shops page to link to, and one whose shops
    # offer no slab has no graded page to open. The path is the cheap check and
    # comes first: reading the ranking is a database read on the first request.
    shops? = ShopDirectory.available?(region.market)
    graded_path = Paths.page_path(region, :graded_cards)
    graded? = graded_path && Graded.any?(region.market)

    assigns =
      assign(assigns,
        guides: guides(),
        shops?: shops?,
        graded?: graded?,
        graded_path: graded_path,
        poland?: Region.poland?(region)
      )

    ~H"""
    <footer id="site-footer" class="site-footer">
      <div class="site-footer-columns">
        <nav :if={@sets != []} id="site-footer-sets" aria-labelledby="site-footer-sets-title">
          <h2 id="site-footer-sets-title">{gettext("Najnowsze sety")}</h2>
          <ul class="site-footer-links site-footer-sets">
            <li :for={set <- @sets}>
              <.link navigate={SEO.Expansion.path(set.id, set.name)}>{set.name}</.link>
            </li>
          </ul>
        </nav>
        <nav id="site-footer-pages" aria-labelledby="site-footer-pages-title">
          <h2 id="site-footer-pages-title">{gettext("Ważne linki")}</h2>
          <ul class="site-footer-links site-footer-pages">
            <li :if={@shops?}>
              <.link navigate={Paths.page(:shops)}>{gettext("Sklepy i dostawa")}</.link>
            </li>
            <li><.link navigate={Paths.products()}>{gettext("Ceny produktów")}</.link></li>
            <li><.link navigate={Paths.cards()}>{gettext("Ceny kart")}</.link></li>
            <li><.link navigate={Paths.page(:deck_price)}>{gettext("Cena talii")}</.link></li>
            <li :if={@graded?}>
              <.link navigate={@graded_path}>{gettext("Gradowane karty")}</.link>
            </li>
            <%!-- The articles and the bot page are Polish only. --%>
            <li :for={guide <- @guides}>
              <.link navigate={guide.path} lang={guide.lang}>{guide.title}</.link>
            </li>
            <li :if={Paths.page(:bot)}>
              <.link navigate={Paths.page(:bot)}>{gettext("Dla sklepów: nasz bot")}</.link>
            </li>
          </ul>
        </nav>
      </div>
      <%!-- The profiles are in Polish, so only Poland's pages lead to them. --%>
      <div :if={@poland?} id="site-footer-social" class="site-footer-social">
        <a
          href={SEO.profiles().tiktok}
          rel="me"
          data-track="social_profile_opened"
          data-track-to="tiktok"
        ><img
          src={~p"/images/brands/tiktok-icon.svg"}
          alt={dgettext("poland", "TCG Cheap na TikToku")}
          width="44"
          height="44"
          loading="lazy"
        /></a>
        <a
          href={SEO.profiles().facebook}
          rel="me"
          data-track="social_profile_opened"
          data-track-to="facebook"
        ><img
          src={~p"/images/brands/facebook-icon.svg"}
          alt={dgettext("poland", "TCG Cheap na Facebooku")}
          width="44"
          height="44"
          loading="lazy"
        /></a>
      </div>
      <%!-- Visitors abroad buy from shops in another country: say once we are none of them. --%>
      <p :if={!@poland?} id="site-footer-about" class="site-footer-about">
        {gettext("Niezależna porównywarka cen, nie sklep.")}
      </p>
      <p>
        built with
        <svg class="site-footer-ball" viewBox="0 0 16 16" role="img" aria-label="Poké Ball">
          <circle cx="8" cy="8" r="7" fill="#fff" />
          <path d="M1 8a7 7 0 0 1 14 0z" fill="#d23c2a" />
          <circle cx="8" cy="8" r="7" fill="none" stroke="currentColor" stroke-width="1.2" />
          <path d="M1 8h14" stroke="currentColor" stroke-width="1.2" />
          <circle cx="8" cy="8" r="2.4" fill="#fff" stroke="currentColor" stroke-width="1" />
        </svg>
        by <a href="https://alergeek.ventures" title="Alergeek
          Ventures">Alergeek Ventures</a>
      </p>
    </footer>
    """
  end

  @doc "The cookie notice; analytics.js shows it until the visitor closes it or rejects cookies."
  def cookie_notice(assigns) do
    ~H"""
    <aside id="cookie-notice" class="cookie-notice" aria-label={gettext("Cookies")} hidden>
      <p>{gettext("Używamy cookies do statystyk odwiedzin i formularza zgłoszeń.")}</p>
      <div class="cookie-notice-actions">
        <button id="cookie-notice-reject" type="button">{gettext("Odrzuć")}</button>
        <button id="cookie-notice-accept" type="button">{gettext("Zamknij")}</button>
      </div>
    </aside>
    """
  end

  @doc """
  The report form. analytics.js shows it and sends each report as a new
  PostHog support ticket; rejecting cookies hides it.
  """
  def report_form(assigns) do
    ~H"""
    <div
      id="report"
      class="report"
      data-sending={gettext("Wysyłam…")}
      data-sent={gettext("Dzięki! Zgłoszenie dotarło.")}
      data-failed={gettext("Nie udało się wysłać. Spróbuj jeszcze raz.")}
      data-sent-without-photo={gettext("Zgłoszenie dotarło, ale zdjęcie nie.")}
      data-photos={~p"/report/photos"}
      hidden
    >
      <button id="report-toggle" type="button" popovertarget="report-panel">
        {gettext("Zgłoś problem")}
      </button>
      <form id="report-panel" popover aria-labelledby="report-title">
        <h2 id="report-title">{gettext("Zgłoś problem")}</h2>
        <p>{gettext("Zła cena, brakujący produkt albo coś nie działa? Napisz, sprawdzimy.")}</p>
        <label for="report-message">{gettext("Co się stało?")}</label>
        <textarea id="report-message" name="message" required autofocus></textarea>
        <label for="report-email">{gettext("E-mail, jeśli chcesz odpowiedź")}</label>
        <input id="report-email" name="email" type="email" autocomplete="email" />
        <%!-- The card scanner's camera photo, which analytics.js shows and sends. --%>
        <figure id="report-photo" class="report-photo" hidden>
          <img alt="" />
          <figcaption>{gettext("Dołączymy to zdjęcie z aparatu.")}</figcaption>
          <button id="report-photo-remove" type="button" aria-label={gettext("Nie dołączaj zdjęcia")}>
            <.fluent_icon name={:dismiss} class="report-photo-icon" />
          </button>
        </figure>
        <div class="report-actions">
          <p id="report-status" role="status"></p>
          <button
            id="report-cancel"
            type="button"
            popovertarget="report-panel"
            popovertargetaction="hide"
          >
            {gettext("Anuluj")}
          </button>
          <button id="report-submit" type="submit">{gettext("Wyślij")}</button>
        </div>
      </form>
    </div>
    """
  end
end
