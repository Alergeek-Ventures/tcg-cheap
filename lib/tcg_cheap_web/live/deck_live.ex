defmodule TcgCheapWeb.DeckLive do
  @moduledoc """
  The deck page: a pasted decklist priced in the region's shops, bought from
  the few shops that make it cheapest with their deliveries
  (`TcgCheap.Cards.Deck`). Below the question, the decks of a tournament with
  what each costs today.

  The list stays in the visitor's browser: its form is on the page also under
  the answer, so a reconnect counts it again, and no address or event holds it.
  """

  use TcgCheapWeb, :live_view

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.ListingComponents, only: [print_note: 2]
  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.SiteComponents

  alias TcgCheap.Cards.{Deck, DeckExamples, Guide}

  alias TcgCheapWeb.{
    Analytics,
    DeckText,
    Format,
    Paths,
    RegionText,
    SEO,
    ShopsText,
    SiteSearch,
    VerdictComponents
  }

  @sample "4 Dreepy TWM 128\n4 Drakloak TWM 129\n3 Dragapult ex TWM 130\n2 Boss's Orders MEG 114"

  @impl true
  def mount(_params, _session, socket) do
    seo = SEO.DeckPrice.metadata()

    {:ok,
     assign(socket,
       seo: seo,
       page_title: seo.page_title,
       examples: DeckExamples.priced(socket.assigns.region.market),
       form: list_form(""),
       error: nil,
       title: nil,
       deck: nil,
       chosen: 0,
       answer?: false
     )}
  end

  # The address says which deck is on the page: an example by its key, the
  # visitor's own by `own` alone.
  @impl true
  def handle_params(%{"deck" => "own"}, _uri, %{assigns: %{title: nil}} = socket),
    do: {:noreply, assign(socket, :answer?, socket.assigns.deck != nil)}

  def handle_params(%{"deck" => key}, uri, socket) do
    case DeckExamples.fetch(key) do
      nil ->
        handle_params(%{}, uri, socket)

      example ->
        {:ok, list} = Deck.parse(example.list)

        {:noreply,
         socket
         |> assign(form: list_form(example.list), error: nil, answer?: true)
         |> put_deck(list, example.name)}
    end
  end

  # The visitor's own list stays in the box to be changed, an example's does not.
  def handle_params(_params, _uri, %{assigns: %{title: nil}} = socket),
    do: {:noreply, assign(socket, :answer?, false)}

  def handle_params(_params, _uri, socket),
    do: {:noreply, assign(socket, form: list_form(""), title: nil, deck: nil, answer?: false)}

  @impl true
  def handle_event("typed", %{"list" => list}, socket),
    do: {:noreply, assign(socket, form: list_form(list), error: nil)}

  def handle_event("count", %{"list" => list}, socket) do
    socket = assign(socket, :form, list_form(list))

    case Deck.parse(list) do
      {:ok, parsed} ->
        {:noreply,
         socket
         |> assign(:error, nil)
         |> put_deck(parsed, nil)
         |> push_patch(to: address("own"))}

      {:error, reason} ->
        {:noreply, assign(socket, :error, reason)}
    end
  end

  # After a reconnect the page starts over with the form's values: a list the
  # visitor had counted is counted again, an example the address has brought.
  def handle_event("recover", %{"list" => list, "counted" => "own"}, socket) do
    socket = assign(socket, :form, list_form(list))

    case Deck.parse(list) do
      {:ok, parsed} -> {:noreply, socket |> assign(:answer?, true) |> put_deck(parsed, nil)}
      {:error, _reason} -> {:noreply, socket}
    end
  end

  def handle_event("recover", %{"list" => list}, socket),
    do: {:noreply, assign(socket, :form, list_form(list))}

  def handle_event("shops", %{"basket" => index}, socket) do
    case Integer.parse(index) do
      {index, ""} when index in 0..4 -> {:noreply, assign(socket, :chosen, index)}
      _other -> {:noreply, socket}
    end
  end

  defp put_deck(socket, list, title) do
    deck = Deck.price(list, socket.assigns.region.market)
    basket = Enum.at(deck.baskets, deck.cheapest)

    socket
    |> assign(deck: deck, title: title, chosen: deck.cheapest)
    |> Analytics.track("deck_priced", %{
      source: if(title, do: "example", else: "own"),
      cards: deck.total,
      cards_found: basket.found,
      cards_from_cardmarket: Deck.from_cardmarket(basket),
      shops: length(basket.parcels),
      sealed: Enum.any?(basket.parcels, &(&1.boxes != []))
    })
  end

  defp list_form(list), do: to_form(%{"list" => list})

  defp address(key), do: Paths.page(:deck_price) <> "?" <> URI.encode_query(deck: key)

  @impl true
  def render(assigns) do
    assigns =
      assign(
        assigns,
        :basket,
        assigns.deck &&
          (Enum.at(assigns.deck.baskets, assigns.chosen) || hd(assigns.deck.baskets))
      )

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
        <main id="deck" class="guide-main deck-page">
          <%= if @answer? do %>
            <SiteSearch.search_bar form={@site_search} />
            <.answer deck={@deck} basket={@basket} chosen={@chosen} title={@title} />
          <% end %>
          <.question
            form={@form}
            error={@error}
            counted={if @answer?, do: (@title && "example") || "own"}
          />
          <.examples :if={!@answer?} examples={@examples} />
        </main>
        <.site_footer sets={@footer_sets} />
      </div>
    </Layouts.app>
    """
  end

  attr :form, :any, required: true
  attr :error, :atom, required: true

  attr :counted, :string,
    required: true,
    doc: "whose deck the answer above is for, nil without one"

  # `method="dialog"`: without LiveView the browser would send the list in the
  # address; outside a dialog that method does nothing.
  defp question(assigns) do
    assigns = assign(assigns, :sample, @sample)

    ~H"""
    <div id="deck-ask" class="deck-ask" hidden={@counted != nil}>
      <header>
        <h1>{DeckText.title()}</h1>
        <p>{DeckText.lead()}</p>
      </header>
      <.form
        for={@form}
        id="deck-form"
        class="deck-box ph-no-capture"
        phx-change="typed"
        phx-submit="count"
        phx-auto-recover="recover"
        phx-hook=".DeckPaste"
        method="dialog"
      >
        <input type="hidden" name="counted" value={@counted} />
        <label for="deck-list" class="sr-only">{gettext("Lista kart talii")}</label>
        <textarea
          id="deck-list"
          name="list"
          spellcheck="false"
          autocomplete="off"
          autocapitalize="off"
          maxlength="20000"
          placeholder={@sample}
          phx-debounce="blur"
          aria-invalid={@error && "true"}
          aria-describedby={@error && "deck-error"}
        >{Phoenix.HTML.Form.normalize_value("textarea", @form[:list].value)}</textarea>
        <button type="button" class="deck-clear" data-clear>{gettext("Wyczyść")}</button>
        <p :if={@error} id="deck-error" class="deck-error" role="alert">{error(@error)}</p>
        <p
          id="deck-blocked"
          class="deck-error"
          data-blocked
          role="alert"
          phx-mounted={JS.ignore_attributes(["hidden"])}
          hidden
        >
          {gettext("Przeglądarka nie dała dostępu do schowka. Wklej listę w pole powyżej.")}
        </p>
        <button type="submit" class="deck-submit">
          <svg
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="1.75"
            aria-hidden="true"
          >
            <path d="M8 5H5v16h14V5h-3M8 3h8v4H8zM8.5 12h7M8.5 16h5" />
          </svg>
          <span data-when="empty">{gettext("Wklej listę")}</span>
          <span data-when="filled">{gettext("Policz talię")}</span>
          <span data-when="busy">{gettext("Liczymy…")}</span>
        </button>
      </.form>
    </div>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".DeckPaste">
      export default {
        mounted() {
          const list = this.el.querySelector("textarea")
          const blocked = this.el.querySelector("[data-blocked]")
          const send = () => this.el.requestSubmit()
          // An empty box has nothing to count: its button pastes instead.
          this.el.querySelector("[type=submit]").addEventListener("click", async event => {
            if (list.value.trim()) return
            event.preventDefault()
            try {
              list.value = await navigator.clipboard.readText()
              blocked.hidden = true
            } catch {
              blocked.hidden = false
            }
            list.value.trim() ? send() : list.focus()
          })
          // A list pasted into an empty box is whole, so it is counted at once.
          list.addEventListener("paste", () => {
            blocked.hidden = true
            if (!list.value.trim()) setTimeout(send)
          })
          this.el.querySelector("[data-clear]").addEventListener("click", () => {
            list.value = ""
            list.focus()
          })
        }
      }
    </script>
    """
  end

  defp error(:no_cards),
    do:
      gettext(
        "Nie widzimy tu listy kart. Każda karta w osobnym wierszu, na przykład: %{example}",
        example: "4 Drakloak TWM 129"
      )

  defp error(:too_long), do: gettext("To za długa lista. Wklej jedną talię, najwyżej 60 kart.")

  attr :examples, :map, required: true

  defp examples(assigns) do
    ~H"""
    <section class="deck-examples" aria-labelledby="deck-examples-title">
      <div class="product-section-heading">
        <h2 id="deck-examples-title">{DeckText.examples_title()}</h2>
        <p>
          {DeckText.tournament(@examples)}
          <a href={@examples.url} target="_blank" rel="noopener">Limitless</a>
        </p>
      </div>
      <ul>
        <li :for={example <- @examples.decks} id={"deck-example-#{example.key}"}>
          <span class="deck-fan" aria-hidden="true">
            <img :for={image <- example.fan} src={image} alt="" width="245" height="342" />
          </span>
          <span class="deck-example">
            <.link patch={address(example.key)}>{example.name}</.link>
            <small>{DeckText.place(example.place)}</small>
            <small class="deck-level">
              <span class="sr-only">{gettext("Trudność:")}</span>
              <i :for={step <- 1..3} data-on={step <= example.difficulty} aria-hidden="true"></i>
              {DeckText.difficulty(example.difficulty)}
            </small>
            <strong>{Format.shop_price(example.price)}</strong>
            <small>{DeckText.priced_cards(example)}</small>
            <small :if={price = DeckText.whole_order(example)} class="deck-example-order">{price}</small>
          </span>
        </li>
      </ul>
      <p class="guide-note">{DeckText.difficulty_note()}</p>
      <p :if={note = DeckText.cardmarket_note(@examples)} class="guide-note">{note}</p>
    </section>
    """
  end

  attr :deck, :map, required: true
  attr :basket, :map, required: true
  attr :chosen, :integer, required: true
  attr :title, :string, required: true

  defp answer(assigns) do
    ~H"""
    <div class="deck-title">
      <h1>{@title || gettext("Twoja talia")}</h1>
      <.link id="deck-edit" patch={Paths.page(:deck_price)} class="deck-edit">
        {if @title, do: gettext("Policz swoją talię"), else: gettext("Zmień listę")}
      </.link>
    </div>
    <div class="deck-columns">
      <section class="deck-answer" aria-labelledby="deck-total">
        <p id="deck-total" class="verdict-price">{Format.shop_price(@basket.total)}</p>
        <p :if={@basket.parcels == [] and @basket != @deck.whole_order and not in_shops?(@basket)}>
          {gettext("Żaden sklep, który sprawdzamy, nie ma dziś kart z tej listy.")}
        </p>
        <p class="deck-sum">{total_for(@basket.found, @deck.total)}</p>
        <p class="deck-split">
          {gettext("zakupy %{items}, dostawa %{delivery}",
            items: Format.shop_price(@basket.items),
            delivery: Format.shop_price(@basket.deliveries)
          )}
        </p>
        <p :if={saving = cardmarket_saving(@basket, @deck)} class="deck-estimate">
          {gettext(
            "Na Cardmarket wyjdzie ok. %{price} taniej, jeśli wszystko kupisz u jednego sprzedawcy.",
            price: Format.rough_price(saving)
          )}
        </p>
        <p :if={@basket == @deck.whole_order} class="deck-estimate">
          {gettext(
            "Jeden sprzedawca rzadko ma całą talię. Przy kilku zapłacisz też za kilka przesyłek."
          )}
        </p>
        <div
          :if={length(@deck.baskets) > 1}
          id="deck-shops"
          class="deck-sizes"
          role="group"
          aria-label={gettext("Gdzie kupić talię")}
        >
          <button
            :for={{basket, index} <- Enum.with_index(@deck.baskets)}
            type="button"
            phx-click="shops"
            phx-value-basket={index}
            aria-pressed={to_string(index == @chosen)}
          >
            <strong>{if basket == @deck.whole_order,
              do: "Cardmarket",
              else: shops(length(basket.parcels))}</strong>
            <span>{priced_cards(basket, @deck)}</span>
            <span class="deck-size-price">{Format.shop_price(basket.total)}</span>
          </button>
        </div>
      </section>
      <div>
        <section
          :for={parcel <- @basket.parcels}
          id={"deck-parcel-#{parcel.shop}"}
          class="deck-parcel"
          aria-labelledby={"deck-parcel-#{parcel.shop}-title"}
        >
          <div class="product-section-heading">
            <h2 id={"deck-parcel-#{parcel.shop}-title"}>{shop_name(parcel)}</h2>
            <p>{parcel_price(parcel)}</p>
          </div>
          <ul class="deck-rows">
            <li :for={box <- parcel.boxes} class="deck-row-sealed">
              <.thumb src={box.product.stored_photo_small_url} />
              <span class="deck-count">1×</span>
              <span class="deck-card">
                <.shop_link offer={box.offer} name={box.product.name} product={box.product.slug} />
              </span>
              <span class="deck-price">
                <strong>{Format.shop_price(box.offer.price)}</strong>
              </span>
              <small>{covered(box.covers)}</small>
            </li>
            <li :for={{line, count, offer} <- parcel.rows}>
              <.thumb src={@deck.images[offer.card_id]} />
              <span class="deck-count">{count}×</span>
              <span class="deck-card">
                <.shop_link offer={offer} name={line.name} card={offer.card_id} />
                <small>{offered_print(@deck.cards[offer.card_id], offer)}</small>
              </span>
              <span class="deck-price">
                <strong>{Format.shop_price(Decimal.mult(offer.price, count))}</strong>
                <small :if={count > 1}>
                  {gettext("po %{price}", price: Format.shop_price(offer.price))}
                </small>
              </span>
            </li>
          </ul>
        </section>

        <section
          :if={@basket.cardmarket}
          id="deck-parcel-cardmarket"
          class="deck-parcel"
          aria-labelledby="deck-parcel-cardmarket-title"
        >
          <div class="product-section-heading">
            <h2 id="deck-parcel-cardmarket-title">Cardmarket</h2>
            <p>{with_delivery(@basket.cardmarket)}</p>
          </div>
          <ul class="deck-rows">
            <li :for={line <- @basket.cardmarket.lines}>
              <.thumb src={@deck.images[line.market_card.id]} />
              <span class="deck-count">{line.count}×</span>
              <span class="deck-card">
                <a
                  href={VerdictComponents.cardmarket_url(line.market_card.cardmarket_id)}
                  target="_blank"
                  rel="noopener nofollow"
                  data-track="cardmarket_link_clicked"
                  data-track-placement="deck"
                  data-track-cardmarket-id={line.market_card.cardmarket_id}
                  data-track-card={line.market_card.id}
                >{line.name}</a>
                <small>{print(line.market_card)} · {why_not_in_shops(
                  line,
                  line.market_card,
                  @deck.cards
                )}</small>
              </span>
              <span class="deck-price">
                <strong>
                  {Format.price(Decimal.mult(Guide.price(line.market_card), line.count))}
                </strong>
                <small :if={line.count > 1}>
                  {gettext("po %{price}", price: Format.price(Guide.price(line.market_card)))}
                </small>
              </span>
            </li>
          </ul>
        </section>

        <section
          :if={@basket.left != []}
          id="deck-left"
          class="deck-parcel ph-no-capture"
          aria-labelledby="deck-left-title"
        >
          <div class="product-section-heading">
            <h2 id="deck-left-title">{gettext("Nie wliczone w cenę")}</h2>
          </div>
          <ul class="deck-rows">
            <li :for={line <- @basket.left}>
              <.thumb src={line.card && @deck.images[line.card.id]} />
              <span class="deck-count">{line.count}×</span>
              <span class="deck-card">
                <.link
                  :if={line.card && line.card.public_path}
                  navigate={Paths.localize(line.card.public_path)}
                >{line.name}</.link>
                <span :if={!line.card || !line.card.public_path}>{line.name}</span>
                <small>{why_not_in_shops(line, line.card, @deck.cards)}</small>
              </span>
            </li>
          </ul>
        </section>

        <p class="guide-note deck-note">
          <span :if={@basket.parcels != []}>{gettext(
            "Sklepy nie podają liczby sztuk, więc sprawdź ją w koszyku."
          )}</span>
          <span :if={@basket.cardmarket || @deck.whole_order}>{gettext(
            "Ceny na Cardmarket to trend, a przesyłkę liczymy jak od jednego sprzedawcy."
          )}</span>
          <span :if={(@basket.cardmarket || @deck.whole_order) && RegionText.cardmarket_price_note()}>{RegionText.cardmarket_price_note()}</span>
          <span :if={@deck.energy > 0}>{energy(@deck.energy)}</span>
        </p>
      </div>
    </div>
    """
  end

  attr :src, :string, required: true

  defp thumb(assigns) do
    ~H"""
    <img :if={@src} src={@src} alt="" loading="lazy" width="40" height="56" class="deck-thumb" />
    <span :if={!@src} class="deck-thumb" aria-hidden="true"></span>
    """
  end

  attr :offer, :map, required: true
  attr :name, :string, required: true
  attr :card, :string, default: nil
  attr :product, :string, default: nil

  defp shop_link(assigns) do
    ~H"""
    <a
      href={offer_url(@offer)}
      target="_blank"
      rel="noopener nofollow"
      data-track="shop_link_clicked"
      data-track-placement="deck"
      data-track-shop={@offer.shop}
      data-track-price={@offer.price}
      data-track-card={@card}
      data-track-product-slug={@product}
    >{@name}</a>
    """
  end

  defp total_for(total, total), do: gettext("razem z dostawą za całą talię")

  defp total_for(found, total),
    do: gettext("razem z dostawą za %{found}", found: DeckText.found(found, total))

  defp shops(count),
    do: ngettext("%{number} sklep", "%{number} sklepy", count, number: Format.number(count))

  defp priced_cards(basket, %{whole_order: basket, total: total}),
    do: gettext("%{cards}, szacunek", cards: DeckText.found(basket.found, total))

  defp priced_cards(basket, deck),
    do:
      DeckText.priced_cards(%{
        from_cardmarket: Deck.from_cardmarket(basket),
        found: basket.found,
        total: deck.total
      })

  defp parcel_price(parcel) do
    origin = delivered_term(parcel) && glue_short_words(Format.ships_from(parcel.shop))

    to_free =
      parcel.to_free &&
        gettext("do darmowej dostawy brakuje %{price}", price: Format.shop_price(parcel.to_free))

    delivery = [with_delivery(parcel), origin] |> Enum.filter(& &1) |> Enum.join(" ")

    [delivery, to_free, ShopsText.import_note(parcel.shop)]
    |> Enum.filter(& &1)
    |> Enum.join(", ")
  end

  # How much less the whole deck costs in one order at Cardmarket than in the
  # basket shown; nil when it does not cost less.
  defp cardmarket_saving(_basket, %{whole_order: nil}), do: nil

  defp cardmarket_saving(basket, %{whole_order: order}) do
    if Decimal.lt?(order.total, basket.total), do: Decimal.sub(basket.total, order.total)
  end

  defp with_delivery(%{items: items, delivery: delivery}) do
    if Decimal.eq?(delivery, 0),
      do: gettext("%{price}, darmowa dostawa", price: Format.shop_price(items)),
      else:
        gettext("%{price} + %{delivery} dostawa",
          price: Format.shop_price(items),
          delivery: Format.shop_price(delivery)
        )
  end

  defp covered(covers) do
    cards = Enum.map_join(covers, ", ", fn {line, copies} -> "#{copies}× #{line.name}" end)
    gettext("ma karty z talii: %{cards}", cards: cards)
  end

  defp energy(count),
    do:
      ngettext(
        "Nie liczymy %{number} podstawowej energii.",
        "Nie liczymy %{number} podstawowych energii.",
        count,
        number: Format.number(count)
      )

  defp in_shops?(%{cardmarket: order, left: left}),
    do: Enum.any?(((order && order.lines) || []) ++ left, &(&1.offers != %{} or &1.dear))

  # "TWM 128", with an offer's print or condition when its shop states one.
  defp print(card), do: "#{card.tcgdex_set.abbreviation} #{card.number}"

  defp offered_print(card, offer) do
    case print_note(offer, card.name) do
      nil -> print(card)
      note -> print(card) <> " · " <> note
    end
  end

  # Why a line is not in a shop's parcel, beside the print it shows. A shop may
  # have another print of the card, which the sentence then names. The price is
  # of one copy, and says so where the row's own price is of more.
  defp why_not_in_shops(%{card: nil}, _shown, _cards), do: gettext("nie znamy tej karty")

  defp why_not_in_shops(%{offers: offers, dear: %{price: price}} = line, _shown, _cards)
       when offers == %{} do
    price = Format.shop_price(price)

    # Looked for in one set only, a card may be in the shops as another's reprint.
    if line.every_set?,
      do:
        ngettext(
          "w sklepach tylko wersja kolekcjonerska za %{price}",
          "w sklepach tylko wersja kolekcjonerska po %{price}",
          line.count,
          price: price
        ),
      else:
        ngettext(
          "z setu %{set} w sklepach tylko wersja kolekcjonerska za %{price}",
          "z setu %{set} w sklepach tylko wersja kolekcjonerska po %{price}",
          line.count,
          set: line.set,
          price: price
        )
  end

  defp why_not_in_shops(%{offers: offers}, _shown, _cards) when offers == %{},
    do: gettext("nie ma jej dziś żaden sklep, który sprawdzamy")

  defp why_not_in_shops(%{offers: offers, count: count}, shown, cards) do
    offer = offers |> Map.values() |> Enum.min_by(& &1.price, Decimal)
    shop = shop_name(offer)
    price = Format.shop_price(offer.price)

    if offer.card_id == shown.id,
      do:
        ngettext(
          "%{shop} ma ją za %{price} bez dostawy",
          "%{shop} ma ją po %{price} bez dostawy",
          count,
          shop: shop,
          price: price
        ),
      else:
        ngettext(
          "%{shop} ma %{print} za %{price} bez dostawy",
          "%{shop} ma %{print} po %{price} bez dostawy",
          count,
          shop: shop,
          print: print(cards[offer.card_id]),
          price: price
        )
  end
end
