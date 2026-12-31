defmodule TcgCheapWeb.BrowseLive.ChaseBanners do
  @moduledoc "A set page's chase banner: its most valuable card against pulling it from packs, or the set's single booster when its cards have no prices."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.VerdictComponents

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{Kinds, PriceGuide}
  alias TcgCheapWeb.{Format, Paths, RegionText, ShopsText}

  attr :booster, :map, required: true
  attr :releases_on, Date, default: nil
  attr :set, :map, default: nil
  attr :cardmarket, :list, default: []
  attr :count, :integer, required: true
  attr :cards_href, :string, required: true

  # A set whose cards have no prices yet opens with its single booster: what
  # shops usually ask against the cheapest offer, then the set in numbers.
  def set_booster(assigns) do
    reference = booster_reference(assigns.booster)

    assigns =
      assign(assigns,
        cheapest: assigns.booster.verdict.cheapest,
        reference: reference,
        percent: booster_discount(assigns.booster.verdict.cheapest, reference),
        facts: booster_facts(assigns, reference)
      )

    ~H"""
    <div id="set-chase" class="set-chase">
      <.link
        class={["set-chase-art", @booster.product.stored_photo_card_url && "set-chase-products"]}
        navigate={Paths.product(@booster.product.slug)}
        tabindex="-1"
        aria-hidden="true"
      >
        <img
          :if={@booster.product.stored_photo_card_url}
          src={@booster.product.stored_photo_card_url}
          alt=""
          loading="eager"
          fetchpriority="high"
          class="set-chase-box"
        />
        <span :if={!@booster.product.stored_photo_card_url} class="set-chase-img set-chase-noart">
          <span class="set-chase-noart-note">{gettext("brak zdjęcia")}</span>
        </span>
      </.link>
      <div class="set-chase-head">
        <p class="set-chase-kicker">
          {cond do
            @booster.product.kind != :booster -> String.capitalize(gettext("przedsprzedaż"))
            @booster.preorder? -> gettext("Booster w przedsprzedaży")
            true -> gettext("Pojedynczy booster")
          end}
        </p>
        <h2 class="set-chase-name">
          <.link id="set-booster" navigate={Paths.product(@booster.product.slug)}>
            {@booster.product.name}
          </.link>
        </h2>
        <p class="set-chase-meta"><.verdict_badge verdict={@booster.verdict} /></p>
        <p :if={@releases_on && !@booster.verdict[:premiere]} class="set-chase-meta">
          {ShopsText.set_release(%{released_on: @releases_on})}
        </p>
      </div>
      <div class="set-chase-pair">
        <p :if={@reference} id="set-chase-pull" class="set-chase-side set-chase-pull">
          <%= case @reference do %>
            <% {:shops, typical, shops} -> %>
              <span class="set-chase-label">{gettext("Zwykle w sklepach")}</span>
              <strong>{Format.price(typical)}</strong>
              <span class="set-chase-detail">{ngettext(
                "mediana z %{count} sklepu",
                "mediana z %{count} sklepów",
                shops
              )}</span>
            <% {:cardmarket, price, basis} -> %>
              <span class="set-chase-label">{gettext("Na Cardmarket")}</span>
              <strong>{Format.price(price)}</strong>
              <span class="set-chase-detail">{basis}</span>
          <% end %>
        </p>
        <span :if={@percent} class="set-chase-or">{"−" <> Format.percent(@percent)}</span>
        <.link
          id="set-chase-buy"
          class="set-chase-side set-chase-buy"
          navigate={Paths.product(@booster.product.slug)}
        >
          <%= if @cheapest do %>
            <span class="set-chase-label">{if(@booster.preorder?,
              do: String.capitalize(gettext("przedsprzedaż")),
              else: gettext("Kupisz za")
            )}</span>
            <strong>{Format.price(@cheapest.price)}</strong>
            <span class="set-chase-detail">{gettext("w sklepie %{shop}",
              shop: quoted_shop_name(@cheapest, delivered_term(@cheapest))
            )
            |> glue_short_words()}</span>
          <% else %>
            <strong class="set-chase-unknown">{if(@booster.verdict[:premiere],
              do: gettext("jeszcze nie w sklepach"),
              else: gettext("brak na stanie")
            )}</strong>
          <% end %>
        </.link>
      </div>
      <ul :if={@facts != []} id="set-booster-facts" class="set-chase-facts">
        <li
          :for={{{value, label}, index} <- Enum.with_index(@facts)}
          class={index == 3 && "set-chase-fact-extra"}
        >
          <strong>{value}</strong>
          <span>{label}</span>
        </li>
      </ul>
      <.chase_foot count={@count} priced?={false} href={@cards_href} />
    </div>
    """
  end

  # The shops' median when enough shops have it, else Cardmarket.
  # A median of delivered prices is no price "shops usually ask" for one
  # booster, so it is not shown (nor measured against): Cardmarket is.
  defp booster_reference(
         %{verdict: %{typical_source: :shops, typical_with_delivery: false}} = booster
       ),
       do: {:shops, booster.verdict.typical, length(booster.verdict.shop_prices)}

  # Cardmarket's price holds a delivery only beside an offer that does.
  defp booster_reference(%{verdict: %{cheapest: cheapest}} = booster) do
    {price, basis} =
      if cheapest && delivered_term(cheapest),
        do: {booster.cardmarket_delivered_price, RegionText.cardmarket_delivery()},
        else: {booster.cardmarket_price, gettext("bez dostawy")}

    if price, do: {:cardmarket, price, basis}
  end

  # Three numbers beside the banner, as on every set page, and a fourth for
  # the 2×2 grid on a phone: the set's own first, then its boxes on Cardmarket.
  defp booster_facts(
         %{booster: booster, set: set, cardmarket: cardmarket, count: count},
         _reference
       ) do
    # Borrowed odds are another set's, so they say nothing of this one's chase.
    rarest =
      set && set.pull_rates && !set.pull_rates.borrowed_from && List.first(set.pull_rates.rates)

    shops = length(booster.verdict.shop_prices)
    shop_count = shops >= PriceGuide.min_shops() && shops

    [
      count > 0 && {Format.number(count), ngettext("karta w secie", "kart w secie", count)},
      rarest && {Format.odds(rarest.rate), rarest.rarity},
      shop_count && {Format.number(shop_count), booster_shops_label(booster, shop_count)}
      | Enum.map(
          cardmarket,
          &{Format.price(&1.price),
           gettext("%{kind} na Cardmarket", kind: Kinds.label(&1.kind)) <>
             ", " <> gettext("bez dostawy")}
        )
    ]
    |> Enum.filter(& &1)
    |> Enum.take(4)
  end

  defp booster_shops_label(%{preorder?: true}, count),
    do: ngettext("sklep przyjmuje zamówienia", "sklepy przyjmują zamówienia", count)

  defp booster_shops_label(_booster, count),
    do: ngettext("sklep ma go na stanie", "sklepy mają go na stanie", count)

  # How far the cheapest offer is under what shops usually ask. Cardmarket
  # with delivery stays context: a parcel for one booster is not a price to
  # measure a discount against.
  defp booster_discount(%{price: price}, {:shops, reference, _shops}),
    do: PriceGuide.discount_percent(price, reference)

  defp booster_discount(_cheapest, _reference), do: nil

  attr :top, :map, required: true
  attr :next, :list, required: true
  attr :booster, :map, required: true
  attr :count, :integer, required: true
  attr :cards_href, :string, required: true
  # `:set_page` is the set's own banner; `:shops` (the home page) shows the
  # dearest in-stock cards that can also be pulled (their sets state their
  # own odds and have a buyable booster), across sets: each card's cheapest
  # shop offer beside its Cardmarket price, and the set in its identity
  # line, since there is no set logo to name it.
  attr :variant, :atom, default: :set_page
  # The home variant rotates through these (the first shown, the rest
  # hidden); the set page's single card arrives as `top`/`next`.
  attr :tops, :list, default: []

  attr :pulled?, :boolean,
    default: true,
    doc: "the set's cards come in boosters, not a promo set's (`SetCards.read/3`)"

  attr :borrowed?, :boolean,
    default: false,
    doc: "the page's odds are another set's, so the banner states none and says why"

  def set_chase(assigns) do
    assigns =
      assign(assigns,
        top_booster: Map.get(assigns.top, :booster, assigns.booster),
        bare?: Enum.all?(assigns.tops, &bare_card_price?(&1.offer))
      )

    ~H"""
    <%= if @variant == :shops do %>
      <div
        id={"set-chase-#{chase_fingerprint(@tops, @count)}"}
        class="set-chase"
        phx-hook=".ChaseRotation"
        phx-update="ignore"
      >
        <div class="set-chase-slides">
          <div
            :for={{top, index} <- Enum.with_index(@tops)}
            class="set-chase-slide set-chase"
            hidden={index > 0}
            inert={index > 0}
            data-track-context
            data-track-placement="banner"
            data-track-card={top.card.id}
            data-track-card-name={top.card.name}
          >
            <.chase_main
              top={top}
              next={chase_next(@tops, index)}
              booster={top.booster}
              variant={:shops}
              bare?={@bare?}
              id_suffix={"-#{index}"}
              eager?={index == 0}
            />
          </div>
        </div>
        <.chase_foot
          count={@count}
          priced?={true}
          shops?={true}
          delivery?={!@bare?}
          rotates?={length(@tops) > 1}
          href={@cards_href}
        />
      </div>

      <script :type={Phoenix.LiveView.ColocatedHook} name=".ChaseRotation">
        export default {
          mounted() {
            const root = this.el;
            const slides = Array.from(root.querySelectorAll(".set-chase-slide"));
            if (slides.length < 2) return;
            const reduce = window.matchMedia("(prefers-reduced-motion: reduce)");
            // Without a mouse to hold it still, the card would change under a
            // finger about to tap it: there it changes only on "next".
            const touch = window.matchMedia("(hover: none)");
            const button = root.querySelector(".set-chase-pause");
            const nextButton = root.querySelector(".set-chase-next");
            let index = 0;
            let timer = null;
            let leaveTimer = null;
            // An explicit pause outlives a remount (new banner data).
            const pausedKey = "set-chase-paused";
            const remember = (value) => {
              try {
                if (value) window.sessionStorage.setItem(pausedKey, "1");
                else window.sessionStorage.removeItem(pausedKey);
              } catch (_error) {}
            };
            let paused = false;
            try {
              paused = window.sessionStorage.getItem(pausedKey) === "1";
            } catch (_error) {}
            let hovering = root.matches(":hover");
            let focusing = root.contains(document.activeElement);
            let onScreen = false;
            let leaving = null;

            // Parked slides leave the flow by visibility, not display, so
            // every slide stays in the one grid cell and the stack keeps
            // the tallest slide's height; the server's `hidden` is only
            // the no-JS fallback.
            const park = (slide) => {
              slide.removeAttribute("hidden");
              slide.classList.add("is-off");
              slide.classList.remove("is-enter", "is-leaving");
              slide.inert = true;
              slide.setAttribute("aria-hidden", "true");
            };
            const wake = (slide) => {
              slide.removeAttribute("hidden");
              slide.classList.remove("is-off");
              slide.removeAttribute("aria-hidden");
              slide.inert = false;
            };
            const finishLeaving = () => {
              if (leaveTimer !== null) {
                window.clearTimeout(leaveTimer);
                leaveTimer = null;
              }
              if (leaving) {
                park(leaving);
                leaving = null;
              }
            };
            const show = (n) => {
              finishLeaving();
              const current = slides[index];
              const next = slides[n];
              slides.forEach((slide, k) => {
                if (k !== index && k !== n) park(slide);
              });
              wake(next);
              next.classList.add("is-enter");
              void next.offsetWidth;
              next.classList.remove("is-enter");
              // The outgoing slide stops taking focus and clicks at once;
              // only its fade-out runs on.
              current.inert = true;
              current.classList.add("is-leaving");
              leaving = current;
              leaveTimer = window.setTimeout(finishLeaving, 450);
              index = n;
            };
            const advance = () => show((index + 1) % slides.length);
            const stop = () => {
              if (timer !== null) {
                window.clearInterval(timer);
                timer = null;
              }
            };
            const start = () => {
              if (timer === null) timer = window.setInterval(advance, 7000);
            };
            const sync = () => {
              const still =
                reduce.matches || touch.matches || paused || hovering || focusing ||
                document.hidden || !onScreen;
              if (still) stop();
              else start();
              if (button) {
                button.setAttribute(
                  "aria-label",
                  paused ? button.dataset.resumeLabel : button.dataset.pauseLabel
                );
                button.toggleAttribute("data-paused", paused);
              }
            };
            slides.forEach((slide, k) => {
              if (k !== 0) park(slide);
            });
            // The cards can change from here on, so their control shows: CSS
            // picks pause or next by the pointer, and neither under reduced
            // motion.
            if (nextButton) {
              nextButton.hidden = false;
              nextButton.addEventListener("click", advance);
            }
            if (button) {
              button.hidden = false;
              button.addEventListener("click", () => {
                paused = !paused;
                remember(paused);
                sync();
              });
            }
            root.addEventListener("mouseenter", () => { hovering = true; sync(); });
            root.addEventListener("mouseleave", () => { hovering = false; sync(); });
            root.addEventListener("focusin", () => { focusing = true; sync(); });
            root.addEventListener("focusout", (event) => {
              if (!root.contains(event.relatedTarget)) { focusing = false; sync(); }
            });
            document.addEventListener("visibilitychange", sync);
            const observer = new IntersectionObserver((entries) => {
              onScreen = entries[entries.length - 1].isIntersecting;
              sync();
            });
            observer.observe(root);
            for (const query of [reduce, touch]) query.addEventListener("change", sync);
            // A live navigation away removes the banner: drop the timers and
            // the listeners outside it.
            this.cleanup = () => {
              stop();
              finishLeaving();
              document.removeEventListener("visibilitychange", sync);
              observer.disconnect();
              for (const query of [reduce, touch]) query.removeEventListener("change", sync);
            };
            sync();
          },
          destroyed() {
            if (this.cleanup) this.cleanup();
          },
        };
      </script>
    <% else %>
      <div
        id="set-chase"
        class="set-chase"
        data-track-context
        data-track-placement="banner"
        data-track-card={@top.card.id}
        data-track-card-name={@top.card.name}
      >
        <.chase_main
          top={@top}
          next={@next}
          booster={@top_booster}
          variant={@variant}
          pulled?={@pulled?}
          borrowed?={@borrowed?}
          id_suffix=""
          eager?={true}
        />
        <.chase_foot count={@count} priced?={true} pulled?={@pulled?} href={@cards_href} />
      </div>
    <% end %>
    """
  end

  attr :top, :map, required: true
  attr :next, :list, required: true
  attr :booster, :map, required: true
  attr :variant, :atom, default: :set_page
  attr :pulled?, :boolean, default: true
  attr :borrowed?, :boolean, default: false
  attr :bare?, :boolean, default: false, doc: "the footnote says that no price has delivery in it"
  attr :id_suffix, :string, default: ""
  attr :eager?, :boolean, default: true

  # One card in the banner's shape: its art, name and set line, what pulling
  # it costs against buying it (buying it alone where no booster holds it), and
  # the cards that follow it in `next`.
  defp chase_main(assigns) do
    assigns = assign(assigns, :top_booster, Map.get(assigns.top, :booster, assigns.booster))

    ~H"""
    <.link
      class="set-chase-art"
      navigate={Paths.localize(@top.path)}
      data-track="card_clicked"
      tabindex="-1"
      aria-hidden="true"
    >
      <.chase_art top={@top} hero?={true} eager?={@eager?} />
    </.link>
    <div class="set-chase-head">
      <p class="set-chase-kicker">
        {if(@variant == :shops,
          do: gettext("Najcenniejsze karty, które wylosujesz albo kupisz"),
          else: gettext("Najcenniejsza karta w secie")
        )}
      </p>
      <h2 class="set-chase-name">
        <.link
          navigate={Paths.localize(@top.path)}
          data-track="card_clicked"
        >{@top.card.name}</.link>
      </h2>
      <p class="set-chase-meta">
        <%= if @variant == :shops do %>
          {@top.expansion_name} · {chase_identity(@top.card)}
        <% else %>
          {chase_identity(@top.card)}
        <% end %>
      </p>
    </div>
    <div class="set-chase-pair">
      <.link
        :if={@pulled? && @top.packs && @top_booster}
        id={"set-chase-pull#{@id_suffix}"}
        class="set-chase-side set-chase-pull"
        navigate={Paths.product(@top_booster.product.slug)}
      >
        <.chase_pull_copy top={@top} booster={@top_booster} borrowed?={@borrowed?} />
      </.link>
      <p
        :if={@pulled? && (!@top.packs || !@top_booster)}
        id={"set-chase-pull#{@id_suffix}"}
        class="set-chase-side set-chase-pull"
      >
        <.chase_pull_copy top={@top} booster={@top_booster} borrowed?={@borrowed?} />
      </p>
      <span :if={@pulled?} class="set-chase-or" aria-hidden="true">{gettext("albo")}</span>
      <.link
        id={"set-chase-buy#{@id_suffix}"}
        class="set-chase-side set-chase-buy"
        navigate={Paths.localize(@top.path)}
        data-track="card_clicked"
      >
        <%= if @variant == :shops do %>
          <span class="set-chase-label">{gettext("Kupisz ją za")}</span>
          <strong>{Format.price(@top.offer.price)}</strong>
          <%!-- One detail: the pair's subgrid has three rows, and a fourth
               child would land on the third's row. --%>
          <span class="set-chase-detail">
            {gettext("w sklepie %{shop}",
              shop:
                if(@bare? && !free_delivery?(@top.offer),
                  do: shop_name(@top.offer),
                  else: card_shop_name(@top.offer)
                )
            )},<br />{gettext(
              "trend Cardmarket: %{price}",
              price: Format.price(@top.price)
            )}
          </span>
        <% else %>
          <%!-- An average of sales, not an offer to buy at. --%>
          <span class="set-chase-label">{gettext("Trend Cardmarket")}</span>
          <strong>{Format.price(@top.price)}</strong>
        <% end %>
      </.link>
    </div>
    <div :if={@next != []} class="set-chase-rest">
      <h3 id={"set-chase-next-title#{@id_suffix}"} class="set-chase-kicker">
        {if(@pulled?, do: gettext("Kolejne: wylosujesz albo kupisz"), else: gettext("Inne karty"))}
      </h3>
      <ul
        id={"set-chase-next#{@id_suffix}"}
        class="set-chase-more"
        aria-labelledby={"set-chase-next-title#{@id_suffix}"}
      >
        <li
          :for={top <- @next}
          data-track-context
          data-track-placement="banner"
          data-track-card={top.card.id}
          data-track-card-name={top.card.name}
        >
          <div class="set-chase-mini">
            <.link
              class="set-chase-mini-thumb"
              navigate={Paths.localize(top.path)}
              data-track="card_clicked"
              tabindex="-1"
              aria-hidden="true"
            >
              <.chase_art top={top} />
            </.link>
            <.link
              class="set-chase-mini-name"
              navigate={Paths.localize(top.path)}
              data-track="card_clicked"
            >{top.card.name}</.link>
            <span class="set-chase-mini-meta">{chase_identity(top.card)}</span>
            <span class="set-chase-chips">
              <.link
                :if={@pulled? && top.packs && top_booster(top, @booster)}
                class="set-chase-chip set-chase-chip-pull"
                navigate={Paths.product(top_booster(top, @booster).product.slug)}
              >
                <span class="sr-only">{gettext("wylosujesz średnio: ")}</span>{chase_pull_short(
                  top,
                  @borrowed?
                )}
              </.link>
              <span
                :if={@pulled? && (!top.packs || !top_booster(top, @booster))}
                class={[
                  "set-chase-chip set-chase-chip-pull",
                  !top.packs && "set-chase-chip-unknown"
                ]}
              >
                <span class="sr-only">{gettext("wylosujesz: ")}</span>{chase_pull_short(
                  top,
                  @borrowed?
                )}
              </span>
              <.link
                class="set-chase-chip set-chase-chip-buy"
                navigate={Paths.localize(top.path)}
                data-track="card_clicked"
              >
                <%= if @variant == :shops do %>
                  <span class="sr-only">{gettext("kupisz za ")}</span>{Format.price(top.offer.price)}
                <% else %>
                  {gettext("trend Cardmarket: %{price}", price: Format.price(top.price))}
                <% end %>
              </.link>
            </span>
          </div>
        </li>
      </ul>
    </div>
    """
  end

  # A fingerprint of everything the rotating banner renders (its cards with
  # their offers, images and boosters, and the footer's count): the ignored
  # subtree's id, so LiveView replaces it and the rotation hook remounts
  # when a fetch changed the banner.
  @doc false
  def chase_fingerprint(tops, count), do: :erlang.phash2({tops, count})

  # The three cards after `index` in `tops`, wrapping around the list, so a
  # rotating slide's "Kolejne" are the next three the rotation reaches.
  @doc false
  def chase_next(tops, index) do
    count = length(tops)

    if count <= 1 do
      []
    else
      Enum.map(1..min(3, count - 1), &Enum.at(tops, rem(index + &1, count)))
    end
  end

  attr :top, :map, required: true
  attr :hero?, :boolean, default: false
  attr :eager?, :boolean, default: true

  def chase_art(assigns) do
    ~H"""
    <img
      :if={@top.image}
      src={
        if(@hero?,
          do: Cards.Image.detail_url(@top.image),
          else: Cards.Image.thumbnail_url(@top.image)
        )
      }
      alt=""
      width="600"
      height="825"
      loading={if(@hero? && @eager?, do: "eager", else: "lazy")}
      class={if(@hero?, do: "set-chase-img", else: "set-chase-mini-art")}
    />
    <span
      :if={!@top.image}
      class={[
        if(@hero?, do: "set-chase-img", else: "set-chase-mini-art"),
        "set-chase-noart"
      ]}
      aria-hidden="true"
    >
      <span class="set-chase-noart-number">{@top.card.number}</span>
      <span :if={@hero?} class="set-chase-noart-note">{gettext("brak zdjęcia")}</span>
    </span>
    """
  end

  attr :top, :map, required: true
  attr :booster, :map, required: true
  attr :borrowed?, :boolean, required: true

  defp chase_pull_copy(assigns) do
    ~H"""
    <%= cond do %>
      <% is_nil(@top.packs) -> %>
        <span class="set-chase-label">{gettext("Wylosujesz?")}</span>
        <strong class="set-chase-unknown">{unknown_odds(@borrowed?)}</strong>
      <% @top.cost -> %>
        <span class="set-chase-label">{gettext("Wylosujesz średnio za")}</span>
        <strong>{Format.about(@top.cost)}</strong>
        <span class="set-chase-detail">{gettext("%{packs} po %{price}",
          packs: Format.packs(@top.packs),
          price: Format.price(@booster.verdict.cheapest.item_price)
        )}{if(delivered_term(@booster.verdict.cheapest), do: ", " <> gettext("bez dostawy"))}</span>
      <% true -> %>
        <span class="set-chase-label">{gettext("Wylosujesz średnio raz na")}</span>
        <strong>{Format.packs(@top.packs)}</strong>
        <span class="set-chase-detail">{chase_booster_state(@booster)}</span>
    <% end %>
    """
  end

  defp chase_booster_state(%{preorder?: true, premiere: %Date{} = date}),
    do: gettext("booster w przedsprzedaży, premiera %{date}", date: Format.day_month(date))

  defp chase_booster_state(%{preorder?: true}), do: gettext("booster w przedsprzedaży")
  defp chase_booster_state(_booster), do: gettext("boostera nie ma teraz na stanie")

  defp chase_pull_short(%{packs: nil}, borrowed?), do: unknown_odds(borrowed?)
  defp chase_pull_short(%{cost: %Decimal{} = cost}, _borrowed?), do: Format.about(cost)

  defp chase_pull_short(%{packs: packs}, _borrowed?),
    do: gettext("raz na %{packs}", packs: Format.packs(packs))

  # The table below a banner may show an earlier set's odds: "unknown" would
  # contradict it, so the banner says what the table's note does.
  defp unknown_odds(true), do: gettext("tego setu nikt jeszcze nie policzył")
  defp unknown_odds(false), do: gettext("szansy nie znamy")

  @doc false
  def chase_identity(card),
    do:
      gettext("nr %{number} · %{rarity}",
        number: card.number,
        rarity:
          if(card.rarity,
            do: Cards.Rarities.label(card.rarity),
            else: gettext("Rzadkość nieznana")
          )
      )

  @doc false
  def chase_source({:shop, offer}),
    do: glue_short_words(gettext("w sklepie %{shop}", shop: card_shop_name(offer)))

  # The card's own booster where the variant carries one (the home page's
  # cards come from several sets), else the banner's.
  @doc false
  def top_booster(top, fallback), do: Map.get(top, :booster, fallback)

  attr :count, :integer, required: true
  attr :priced?, :boolean, required: true
  attr :href, :string, required: true
  attr :shops?, :boolean, default: false
  attr :pulled?, :boolean, default: true, doc: "chances are shown above"

  attr :delivery?, :boolean,
    default: false,
    doc: "a price above holds a shop abroad's delivery, so the footnote does not deny it"

  attr :rotates?, :boolean,
    default: false,
    doc: "the cards change, so the foot holds their control: pause with a mouse, next on touch"

  def chase_foot(assigns) do
    ~H"""
    <p class="set-chase-foot">
      <span :if={@priced?}>{cond do
        !@pulled? -> gettext("Ceny bez dostawy.")
        @delivery? -> gettext("Ceny sklepów, szanse to szacunki.")
        true -> gettext("Ceny bez dostawy, szanse to szacunki.")
      end}</span>
      <a :if={@count > 0} href={@href}>{if(@shops?,
        do:
          ngettext(
            "Wszystkie karty w sklepach (%{cards})",
            "Wszystkie %{cards} karty w sklepach",
            @count,
            cards: Format.number(@count)
          ),
        else:
          ngettext(
            "Wszystkie karty (%{cards})",
            "Wszystkie %{cards} karty",
            @count,
            cards: Format.number(@count)
          )
      )}</a>
      <button
        :if={@rotates?}
        type="button"
        hidden
        class="set-chase-control set-chase-pause"
        data-pause-label={gettext("Wstrzymaj rotację kart")}
        data-resume-label={gettext("Wznów rotację kart")}
        aria-label={gettext("Wstrzymaj rotację kart")}
      >
        <svg class="set-chase-pause-icon" viewBox="0 0 16 16" aria-hidden="true">
          <rect x="3.5" y="2.5" width="3" height="11" rx="1" />
          <rect x="9.5" y="2.5" width="3" height="11" rx="1" />
        </svg>
        <svg class="set-chase-play-icon" viewBox="0 0 16 16" aria-hidden="true">
          <path d="M5 2.9v10.2a.9.9 0 0 0 1.37.77l8.1-5.1a.9.9 0 0 0 0-1.54l-8.1-5.1A.9.9 0 0 0 5 2.9Z" />
        </svg>
      </button>
      <button
        :if={@rotates?}
        type="button"
        hidden
        class="set-chase-control set-chase-next"
        aria-label={gettext("Następna karta")}
      >
        <svg viewBox="0 0 16 16" aria-hidden="true">
          <path d="M2.5 3.2v9.6a.9.9 0 0 0 1.41.74l6.9-4.8a.9.9 0 0 0 0-1.48l-6.9-4.8a.9.9 0 0 0-1.41.74Z" />
          <rect x="11.25" y="2.5" width="2.5" height="11" rx="1" />
        </svg>
      </button>
    </p>
    """
  end
end
