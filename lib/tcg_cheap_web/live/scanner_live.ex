defmodule TcgCheapWeb.ScannerLive do
  @moduledoc """
  "Skanuj kartę aparatem": point the camera at a Pokémon card and the guide
  names it and shows its price, the Cardmarket trend in the region's currency
  (`TcgCheap.Cards.Guide.price/1`); the card's page compares the shops with it.

  The recognition runs in the visitor's browser, in a worker of its own
  (`assets/js/hooks/card_scanner.js`, `priv/static/scanner/worker.js`, the
  files of `TcgCheapWeb.ScannerAssets`): the page sends the camera's frames
  nowhere, the worker compares their embedding with the catalogue's (only a
  report the visitor sends carries the guide frame's picture,
  `TcgCheap.Storage.ReportPhoto`). It names
  a card, or the printings of the same picture, and the page loads their rows
  through `TcgCheap.Cards.Guide.scanner_rows/2`, as the card list's own. A
  box's barcode in the picture names its product instead, shown as the
  product list's row (`TcgCheap.Sealed.ProductList.by_barcode/3`); a code the
  guide does not know gets the product search and a report.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ListingComponents

  alias TcgCheap.Cards.Guide
  alias TcgCheap.Cards.Tcgdex
  alias TcgCheap.Sealed.{Ean, ProductList}
  alias TcgCheapWeb.{Paths, ScannerAssets, SEO}

  # The hook names a card and the printings of the same picture: a handful.
  # A request may carry more, never fewer than one.
  @max_ids 20
  @max_id_length 60
  # The card languages the scanner's model tells apart, English being the one
  # the catalogue prices.
  @card_languages ~w(en fr de es it pt ja ko zh-Hans zh-Hant th id)
  # The states the hook sets on the element that say something on the camera
  # (idle's button speaks for itself), and while scanning, the hints on what
  # the camera sees.
  @states ~w(loading starting found denied unsupported error)
  @hints ~w(none align glare hold dark dark-torch)

  @impl true
  def mount(_params, _session, socket) do
    seo = SEO.Scanner.metadata()

    {:ok,
     assign(socket,
       seo: seo,
       page_title: seo.page_title,
       assets: ScannerAssets.urls(),
       states: @states,
       hints: @hints,
       results: []
     )}
  end

  # The browser's recogniser named a card: its best match first, then the
  # printings of the same picture. Scores only order the ids there.
  @impl true
  def handle_event("scanned", %{"ids" => ids}, socket) do
    case card_ids(ids) do
      {:ok, ids} -> {:reply, %{"ok" => true}, add_scan(socket, ids)}
      :error -> {:reply, %{"ok" => false}, socket}
    end
  end

  # The browser read a box's barcode: its product, or a note that the guide
  # does not know the code. Like a card, it replaces the sheet's last scan.
  @impl true
  def handle_event("barcode", %{"code" => code}, socket)
      when is_binary(code) and byte_size(code) <= 32 do
    case Ean.normalize(code) do
      nil ->
        {:reply, %{"ok" => false}, socket}

      ean ->
        product = ProductList.by_barcode(ean, DateTime.utc_now(), socket.assigns.region.market)
        {:reply, %{"ok" => true}, assign(socket, results: [%{barcode: ean, product: product}])}
    end
  end

  # The language model read the card's own language, which the row says when
  # it is not English: the guide's prices are English printings'.
  @impl true
  def handle_event(
        "language",
        %{"id" => id, "language" => language, "confidence" => confidence},
        socket
      ) do
    if valid_id?(id) and language in @card_languages and valid_confidence?(confidence) do
      {:noreply, note_language(socket, id, language)}
    else
      {:noreply, socket}
    end
  end

  # The page's index was empty or gone (a deploy fills and rebuilds it): the
  # files the scanner should load now.
  @impl true
  def handle_event("urls", _params, socket) do
    assets = ScannerAssets.urls()
    {:reply, %{"urls" => assets}, assign(socket, assets: assets)}
  end

  @impl true
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <SEO.sync seo={@seo} />
      <div class="guide-world" lang={@locale}>
        <%!-- The whole screen is the camera, as in a scanning app, with the scanned
             cards in a sheet under it; the title stays for screen readers and
             search engines. --%>
        <main id="scanner" class="scanner-page" data-guide-url={@current_path}>
          <h1 id="scanner-title" class="sr-only">{gettext("Skanuj kartę aparatem")}</h1>

          <%!-- The camera, the guide frame and the download's progress: the hook owns
               every pixel of it, so LiveView never patches its children. --%>
          <div
            id="card-scanner"
            class="card-scanner"
            phx-hook="CardScanner"
            phx-update="ignore"
            phx-mounted={JS.ignore_attributes(["data-state", "data-hint"])}
            data-state="idle"
            data-hint="none"
            data-urls={Jason.encode!(@assets)}
          >
            <div class="scanner-view">
              <video
                id="card-scanner-video"
                playsinline
                muted
                autoplay
                aria-label={gettext("Podgląd z kamery")}
              ></video>
              <div class="scanner-frame" aria-hidden="true"></div>
            </div>
            <progress id="card-scanner-progress" value="0" max="100">
              {gettext("Wczytuję skaner…")}
            </progress>
            <p :for={state <- @states} class="scanner-status" data-for={state}>
              {status_text(state)}
            </p>
            <p :for={hint <- @hints} class="scanner-status" data-for="scanning" data-hint={hint}>
              {hint_text(hint)}
            </p>
            <%!-- Found by a box's barcode: the hook says so in the hint. --%>
            <p class="scanner-status" data-for="found" data-hint="barcode">
              {gettext("Rozpoznano kod kreskowy.")}
            </p>
            <%!-- A card long in the frame and never named: the hook attaches what the
                 camera sees to the report form, which this opens with a message. --%>
            <button
              id="scanner-unknown"
              type="button"
              class="scanner-status scanner-unknown"
              data-for="scanning"
              data-hint="unknown"
              data-message={gettext("Skaner nie rozpoznał tej karty.")}
              popovertarget="report-panel"
            >
              {gettext("Nie znam tej karty. Wyślij nam zdjęcie.")}
            </button>
            <%!-- Icons while the camera runs; the photo's button names itself
                 where it is the way left (denied, unsupported, error). --%>
            <div class="scanner-controls">
              <button id="card-scanner-start" type="button" class="scanner-button">
                <.fluent_icon name={:camera} class="scanner-icon" />
                {gettext("Włącz kamerę")}
              </button>
              <button
                id="card-scanner-torch"
                type="button"
                class="scanner-button scanner-icon-button scanner-torch"
                hidden
                aria-pressed="false"
                aria-label={gettext("Latarka")}
                title={gettext("Latarka")}
              >
                <.fluent_icon name={:flash_off} class="scanner-icon scanner-torch-off" />
                <.fluent_icon name={:flash_on} class="scanner-icon scanner-torch-on" />
              </button>
              <label
                id="card-scanner-photo"
                class="scanner-button scanner-photo"
                title={gettext("Wybierz zdjęcie karty")}
              >
                <.fluent_icon name={:image} class="scanner-icon" />
                <span class="scanner-photo-label">{gettext("Wybierz zdjęcie karty")}</span>
                <input id="card-scanner-file" type="file" accept="image/*" />
              </label>
            </div>
          </div>

          <section id="scanner-found" class="scanner-sheet" aria-labelledby="scanner-found-title">
            <div class="scanner-sheet-head">
              <.link id="scanner-home" class="scanner-logo" navigate={Paths.home()}>
                <img src={~p"/images/tcg-cheap.webp"} alt="TCG Cheap" width="135" height="32" />
              </.link>
              <h2 id="scanner-found-title" class="sr-only">{gettext("Wynik skanowania")}</h2>
              <%!-- Opens the site's report form (the root layout's #report-panel) in
                   place of its floating button, which would cover the sheet. --%>
              <button
                id="scanner-report"
                type="button"
                class="scanner-report"
                popovertarget="report-panel"
                title={gettext("Zgłoś problem")}
                aria-label={gettext("Zgłoś problem")}
              >
                <.fluent_icon name={:chat_warning} class="scanner-icon" />
              </button>
            </div>
            <div id="scanner-results" aria-live="polite">
              <p :if={@results == []} id="scanner-empty" class="scanner-empty">
                {gettext("Tu pojawi się zeskanowana karta z ceną.")}
              </p>
              <ul :if={@results != []} id="scanner-result-list" class="scanner-result-list">
                <li
                  :for={%{barcode: ean, product: product} <- @results}
                  id={"scanner-barcode-#{ean}"}
                  class="scanner-result"
                >
                  <ul :if={product} class="guide-products">
                    <li class="guide-product"><.product_row summary={product} /></li>
                  </ul>
                  <%!-- A code no product in the guide has: the visitor finds the box by
                       its name, or sends the code with the picture it was read in
                       (the hook attaches it). --%>
                  <div :if={!product} id="scanner-barcode-unknown" class="scanner-barcode-unknown">
                    <p>{gettext("Nie znamy jeszcze kodu kreskowego %{ean}.", ean: ean)}</p>
                    <%!-- A shop's own sticker carries its own code, which no product has. --%>
                    <p class="scanner-barcode-hint">
                      {gettext(
                        "Skanuj kod nadrukowany na pudełku, nie naklejkę doklejoną przez sklep."
                      )}
                    </p>
                    <p class="scanner-barcode-actions">
                      <.link id="scanner-barcode-search" navigate={Paths.products()}>
                        {gettext("Znajdź produkt po nazwie")}
                      </.link>
                      <button
                        id="scanner-barcode-report"
                        type="button"
                        popovertarget="report-panel"
                        data-barcode-report
                        data-ean={ean}
                        data-message={gettext("Skaner nie zna kodu kreskowego %{ean}.", ean: ean)}
                      >
                        {gettext("Wyślij nam ten kod")}
                      </button>
                    </p>
                  </div>
                </li>
                <li
                  :for={%{row: _row} = entry <- @results}
                  id={"scanner-result-#{entry.row.card.id}"}
                  class="scanner-result"
                >
                  <%!-- Printings of one picture: the camera cannot tell them apart,
                       the set symbol and the number at the card's foot can. --%>
                  <p :if={entry.alternatives != []} class="scanner-printings">
                    {gettext(
                      "Ten obrazek ma kilka wydań. Porównaj symbol zestawu i numer w dolnym rogu karty."
                    )}
                  </p>
                  <ul class="guide-products">
                    <.card_row
                      :for={row <- [entry.row | entry.alternatives]}
                      id={"scanner-row-#{row.card.id}"}
                      row={row}
                      placement="scanner"
                      rarity?={entry.alternatives != []}
                    />
                  </ul>
                  <p :if={entry.language} class="scanner-language">
                    {language_note(entry.language)}
                  </p>
                </li>
              </ul>
            </div>
          </section>
        </main>
      </div>
    </Layouts.app>
    """
  end

  # The model read the language of the card in the sheet: its row says it,
  # unless it is English, the language of the guide's prices. The language of a
  # card no longer in the sheet is nobody's.
  defp note_language(socket, id, "en"), do: note_language(socket, id, nil)

  defp note_language(socket, id, language) do
    results =
      Enum.map(socket.assigns.results, fn
        %{row: %{card: %{tcgdex_id: ^id}}} = entry -> %{entry | language: language}
        entry -> entry
      end)

    assign(socket, results: results)
  end

  # The scanned card's row and the printings of its picture, each with its
  # price: the visitor tells which one they hold. The sheet
  # shows the last scanned card only: opening its page leaves the scanner, so a
  # list of earlier cards had nothing to offer.
  defp add_scan(socket, ids) do
    market = socket.assigns.region.market
    rows = Guide.scanner_rows(ids, market)

    case rows do
      [] ->
        socket

      [row | alternatives] ->
        # A card held in the frame is named again every few seconds: it keeps
        # its language until the model reads it confidently again (English
        # clears it, see note_language/3).
        language =
          Enum.find_value(socket.assigns.results, fn
            %{row: %{card: %{tcgdex_id: id}}, language: language} ->
              id == row.card.tcgdex_id && language

            _barcode ->
              nil
          end)

        assign(socket, results: [%{row: row, alternatives: alternatives, language: language}])
    end
  end

  # The ids of a frame: one to #{@max_ids} TCGdex card ids, without repeats.
  # Anything else is not the hook's event and changes nothing.
  defp card_ids(ids) when is_list(ids) and ids != [] and length(ids) <= @max_ids do
    if Enum.all?(ids, &valid_id?/1), do: {:ok, Enum.uniq(ids)}, else: :error
  end

  defp card_ids(_ids), do: :error

  defp valid_id?(id) when is_binary(id) and byte_size(id) <= @max_id_length,
    do: Tcgdex.valid_card_id?(id)

  defp valid_id?(_id), do: false

  defp valid_confidence?(confidence),
    do: is_number(confidence) and confidence >= 0 and confidence <= 1

  defp status_text("loading"), do: gettext("Wczytuję skaner…")

  defp status_text("starting"), do: gettext("Włączam kamerę…")

  defp status_text("found"), do: gettext("Rozpoznano kartę.")

  defp status_text("denied"),
    do: gettext("Brak dostępu do kamery. Zezwól na nią w ustawieniach albo wybierz zdjęcie.")

  defp status_text("unsupported"),
    do: gettext("Ta przeglądarka nie obsłuży kamery. Wybierz zdjęcie.")

  defp status_text("error"),
    do: gettext("Skaner się nie wczytał. Odśwież stronę albo wybierz zdjęcie.")

  defp hint_text("none"), do: gettext("Trzymaj kartę w ramce.")
  defp hint_text("align"), do: gettext("Prawie. Trzymaj kartę równo i nieruchomo.")
  defp hint_text("glare"), do: gettext("Unikaj odblasków, trzymaj kartę płasko.")
  defp hint_text("hold"), do: gettext("Nie ruszaj, rozpoznaję…")
  defp hint_text("dark"), do: gettext("Za ciemno. Dodaj światła.")
  defp hint_text("dark-torch"), do: gettext("Za ciemno. Włącz latarkę.")

  # The card's own language, as the scanner's model names it in English: the
  # prices are always the English printing's, so say it in words, one sentence
  # per language (a fragment would need its own grammar inside the sentence).
  defp language_note("en"),
    do: gettext("Ten egzemplarz jest po angielsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("fr"),
    do: gettext("Ten egzemplarz jest po francusku. Ceny dotyczą wydania angielskiego.")

  defp language_note("de"),
    do: gettext("Ten egzemplarz jest po niemiecku. Ceny dotyczą wydania angielskiego.")

  defp language_note("es"),
    do: gettext("Ten egzemplarz jest po hiszpańsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("it"),
    do: gettext("Ten egzemplarz jest po włosku. Ceny dotyczą wydania angielskiego.")

  defp language_note("pt"),
    do: gettext("Ten egzemplarz jest po portugalsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("ja"),
    do: gettext("Ten egzemplarz jest po japońsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("ko"),
    do: gettext("Ten egzemplarz jest po koreańsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("zh-Hans"),
    do: gettext("Ten egzemplarz jest po chińsku uproszczonym. Ceny dotyczą wydania angielskiego.")

  defp language_note("zh-Hant"),
    do: gettext("Ten egzemplarz jest po chińsku tradycyjnym. Ceny dotyczą wydania angielskiego.")

  defp language_note("th"),
    do: gettext("Ten egzemplarz jest po tajsku. Ceny dotyczą wydania angielskiego.")

  defp language_note("id"),
    do: gettext("Ten egzemplarz jest po indonezyjsku. Ceny dotyczą wydania angielskiego.")

  defp language_note(_language),
    do: gettext("Ten egzemplarz jest w innym języku. Ceny dotyczą wydania angielskiego.")
end
