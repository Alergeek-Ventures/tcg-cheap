defmodule TcgCheapWeb.VerdictComponents do
  @moduledoc "The price verdict: its badge and drawn mark, the panel and method around it, and the Cardmarket reference price it is judged against."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.OfferComponents

  alias TcgCheap.Sealed.PriceGuide
  alias TcgCheapWeb.{Format, Region, RegionText, ShopsText}

  # From this many recorded days of the 30 a price is said to be of "the last 30 days".
  @nearly_all_days 25

  @doc """
  The verdict as a labelled badge; shape and text carry the meaning, not color
  alone. A price rated against Cardmarket alone (fewer than 3 shops) keeps its
  good/normal/expensive badge; the badge's title names that basis.
  """
  attr :verdict, :map, required: true
  attr :id, :string, default: nil
  attr :class, :any, default: nil

  def verdict_badge(assigns) do
    assigns = assign(assigns, :status, badge_status(assigns.verdict.status))

    ~H"""
    <span
      id={@id}
      class={["verdict-badge", "verdict-#{@status}", @class]}
      title={badge_title(@verdict)}
    >
      <.verdict_icon status={@status} />{verdict_label(@verdict)}
    </span>
    """
  end

  defp badge_status(:cardmarket), do: :insufficient_data
  defp badge_status(status), do: status

  @doc """
  "Za mało sklepów" as a badge that opens a short note on why there is no
  verdict yet and how many shops have the product now. A disclosure, so it
  opens by touch and keyboard too; it closes on a click outside or Escape
  (app.js). In a list row it sits above the row's link.
  """
  attr :verdict, :map, required: true, doc: "a verdict of too few shops"
  attr :id, :string, required: true
  attr :class, :any, default: nil
  attr :badge_class, :any, default: nil, doc: "the badge's own class, e.g. its large form"

  def few_shops_badge(assigns) do
    ~H"""
    <details
      id={@id}
      class={["verdict-tip", @class]}
      phx-mounted={JS.ignore_attributes(["open"])}
    >
      <summary class={["verdict-badge verdict-insufficient_data", @badge_class]}>
        <.verdict_icon status={:insufficient_data} />{verdict_label(@verdict)}
      </summary>
      <p class="verdict-tip-body">
        <%!-- A pre-order is never rated against Cardmarket; anything else
        lands here only when Cardmarket has no price. --%>
        {no_verdict_note(@verdict, preorder?(@verdict), unknown_deliveries_note(@verdict))}
      </p>
    </details>
    """
  end

  defp preorder?(verdict),
    do: verdict.status == :cardmarket or match?(%{preorder: true}, verdict.cheapest)

  defp no_verdict_note(verdict, true, nil),
    do:
      gettext(
        "Ocenę pokażemy, gdy produkt będzie w przedsprzedaży w co najmniej %{count} sklepach.",
        count: PriceGuide.min_shops()
      ) <> " " <> few_shops_now(length(verdict.shop_prices), true)

  defp no_verdict_note(verdict, false, nil),
    do:
      gettext(
        "Cenę oceniamy, gdy produkt jest w co najmniej %{minimum} sklepach. Przy mniejszej liczbie oceniamy ją względem Cardmarket z wysyłką, ale tutaj Cardmarket nie podaje ceny, więc na razie jej nie oceniamy.",
        minimum: PriceGuide.min_shops()
      ) <> " " <> few_shops_now(length(verdict.shop_prices), false)

  defp no_verdict_note(_verdict, true, unknown_deliveries), do: unknown_deliveries

  defp no_verdict_note(_verdict, false, unknown_deliveries),
    do:
      unknown_deliveries <>
        " " <>
        gettext("Cardmarket nie podaje ceny tego produktu, więc na razie go nie oceniamy.")

  defp few_shops_now(0, _preorder?), do: gettext("Teraz nie ma go w żadnym sklepie.")

  defp few_shops_now(count, true),
    do: gettext("Teraz jest w przedsprzedaży w %{shops}.", shops: Format.in_shops(count))

  defp few_shops_now(count, false),
    do: gettext("Teraz jest w %{shops}.", shops: Format.in_shops(count))

  @doc "The drawn mark of a verdict: down for good, equals for normal, up for expensive."
  attr :status, :atom, required: true

  def verdict_icon(assigns) do
    assigns = assign(assigns, :paths, verdict_paths(assigns.status))

    ~H"""
    <svg class="verdict-mark" viewBox="0 0 16 16" aria-hidden="true" focusable="false">
      <path :for={d <- @paths} d={d} />
    </svg>
    """
  end

  @doc "The SVG paths (16×16, stroked) of a verdict's drawn mark."
  @spec verdict_paths(atom()) :: [String.t()]
  def verdict_paths(:good), do: ["M8 2.5v11", "M3.5 9 8 13.5 12.5 9"]
  def verdict_paths(:normal), do: ["M3 5.75h10", "M3 10.25h10"]
  def verdict_paths(:expensive), do: ["M8 13.5v-11", "M3.5 7 8 2.5 12.5 7"]

  def verdict_paths(status) when status in [:cardmarket, :insufficient_data],
    do: ["M5.75 5.75a2.25 2.25 0 1 1 3.4 1.95c-.7.4-1.15.9-1.15 1.7v.6", "M8 12.75v.25"]

  def verdict_paths(:out_of_stock), do: ["M3 8h10"]
  # A clock: a pre-order, shipped on the premiere.
  def verdict_paths(:preorder),
    do: ["M8 2.5a5.5 5.5 0 1 1 0 11a5.5 5.5 0 1 1 0-11", "M8 5v3.25l2 1.5"]

  @doc ~S'The localized label of a verdict: "Dobra cena", "Za mało sklepów", …'
  @spec verdict_label(map()) :: String.t()
  def verdict_label(%{status: :good}), do: gettext("Dobra cena")
  def verdict_label(%{status: :normal}), do: gettext("Normalna cena")
  def verdict_label(%{status: :expensive}), do: gettext("Drogo")

  def verdict_label(%{status: status}) when status in [:cardmarket, :insufficient_data],
    do: gettext("Za mało sklepów")

  def verdict_label(%{status: :out_of_stock, premiere: date}),
    do: gettext("Premiera %{date}", date: Format.day_month(date))

  def verdict_label(%{status: :out_of_stock}), do: gettext("Brak w sklepach")

  @doc "Why a product has no price: it is not out yet, or no shop has it in stock."
  @spec out_of_stock_note(map()) :: String.t()
  def out_of_stock_note(%{premiere: date}), do: ShopsText.not_released(date)

  def out_of_stock_note(_verdict),
    do: gettext("Teraz żaden sklep nie ma tego produktu na stanie.")

  @doc "Why a price from a shop abroad is not rated good: its delivery costs more than the product does."
  @spec delivery_over_item_note() :: String.t()
  def delivery_over_item_note,
    do: gettext("To nie „dobra cena”, bo dostawa z zagranicy kosztuje więcej niż sam produkt.")

  @doc """
  Why a price is rated against Cardmarket with delivery: too few shops have the
  product for their median, or too few of them a known price with delivery.
  """
  @spec cardmarket_basis_note(map()) :: String.t()
  def cardmarket_basis_note(%{typical: typical, shop_prices: shops} = verdict) do
    if unknown_deliveries?(verdict),
      do:
        gettext(
          "Oceniamy względem Cardmarket z wysyłką (%{price}), bo cenę z dostawą znamy dziś tylko w %{shops}.",
          price: Format.limit_price(typical),
          shops: Format.in_shops(verdict.typical_shops)
        ),
      else:
        gettext(
          "Oceniamy względem Cardmarket z wysyłką (%{price}), bo dziś jest tylko w %{shops}.",
          price: Format.limit_price(typical),
          shops: Format.in_shops(length(shops))
        )
  end

  @doc """
  In how many shops the price with delivery is known, when that and not the
  number of shops is why their prices are not compared; else nil.
  """
  @spec unknown_deliveries_note(map()) :: String.t() | nil
  def unknown_deliveries_note(verdict) do
    if unknown_deliveries?(verdict),
      do:
        gettext("Cenę z dostawą znamy dziś tylko w %{shops}.",
          shops: Format.in_shops(verdict.typical_shops)
        )
  end

  defp unknown_deliveries?(%{typical_shops: compared, shop_prices: shops}) do
    minimum = PriceGuide.min_shops()
    compared < minimum and length(shops) >= minimum
  end

  @doc "Why a price rated against Cardmarket is not rated good: the parcel costs more than the bare product."
  @spec cardmarket_delivery_over_item_note() :: String.t()
  def cardmarket_delivery_over_item_note,
    do:
      gettext(
        "To nie „dobra cena”, bo wysyłka z Cardmarket kosztuje więcej niż sam produkt na Cardmarket."
      )

  @doc """
  Buying is a pre-order: a shop ships on the premiere at the earliest, once its
  stock is in. With the premiere's day and the days until it, when known.
  """
  @spec preorder_note(Date.t() | nil, non_neg_integer() | nil) :: String.t()
  def preorder_note(nil, nil),
    do: gettext("To przedsprzedaż: sklep wyśle produkt w dniu premiery albo później.")

  def preorder_note(premiere, days),
    do:
      gettext(
        "Przedsprzedaż: premiera %{when} (%{date}). Sklepy wyślą zamówienia w dniu premiery albo później.",
        when: Format.days_until(days),
        date: Format.day_month(premiere)
      )

  @doc """
  The highest good price to name; nil when a delivery that costs more than the
  product keeps every price of it from being rated good.
  """
  @spec good_limit(map()) :: integer() | Decimal.t() | nil
  def good_limit(%{delivery_over_item: true}), do: nil
  def good_limit(%{cardmarket_delivery_over_item: true}), do: nil
  def good_limit(%{good_max: good_max}), do: good_max

  @doc """
  Why the good limit is as low as it is, where the last 30 days alone decide it
  and the page shows no usual price to explain it by: the price it is taken
  from and how many days that rests on. Nil otherwise.
  """
  @spec history_limit_note(map(), map()) :: String.t() | nil
  def history_limit_note(%{good_limits: limits} = verdict, %{typical: nil, bound: %{} = bound}) do
    {past, others} = Map.pop(limits, :past)

    if past && good_limit(verdict) &&
         Enum.all?(Map.values(others), &(Decimal.compare(past, &1) == :lt)),
       do: history_limit(past, bound)
  end

  def history_limit_note(_verdict, _past), do: nil

  defp history_limit(limit, bound) do
    values = [price: Format.limit_price(limit), median: Format.limit_price(bound.price)]

    if few_days?(bound.days),
      do:
        gettext(
          "Dobra cena: do %{price}. W %{days} dniach, które bierzemy pod uwagę, produkt kosztował zwykle %{median} lub mniej.",
          [days: bound.days] ++ values
        ),
      else:
        gettext(
          "Dobra cena: do %{price}. W ostatnich %{days} dniach produkt kosztował zwykle %{median} lub mniej.",
          [days: PriceGuide.window_days()] ++ values
        )
  end

  @doc """
  Whether prices of clearly fewer days than the window are recorded: the page
  then names those days instead of "the last 30".
  """
  @spec few_days?(non_neg_integer()) :: boolean()
  def few_days?(days), do: days < @nearly_all_days

  @doc "The product's usual price over the days its history has."
  @spec usual_price_note(map()) :: String.t()
  def usual_price_note(%{typical: typical, days_with_stock: days}) do
    price = Format.limit_price(typical)

    if few_days?(days),
      do:
        gettext("Zwykła cena z %{days} dni, które bierzemy pod uwagę: %{price}",
          days: days,
          price: price
        ),
      else:
        gettext("Zwykła cena z ostatnich %{days} dni: %{price}",
          days: PriceGuide.window_days(),
          price: price
        )
  end

  @doc """
  Why a verdict is held at normal, one reason of the two; nil when it is not:
  a price above the good limit of the shops or Cardmarket would not be rated
  good anyway. A limit from the history does not count: the price still stands
  well below the reference beside it, and the page owes the reason.
  """
  @spec capped_note(map()) :: String.t() | nil
  def capped_note(%{status: :normal, cheapest: %{price: price}, good_max: good_max} = verdict)
      when not is_nil(good_max) do
    limit = verdict.good_limits |> Map.delete(:past) |> Map.values() |> Enum.min(Decimal)

    cond do
      Decimal.gt?(price, limit) -> nil
      verdict.delivery_over_item -> delivery_over_item_note()
      verdict.cardmarket_delivery_over_item -> cardmarket_delivery_over_item_note()
      true -> nil
    end
  end

  def capped_note(_verdict), do: nil

  # A verdict against Cardmarket alone says so where the badge is read on its
  # own (a list row), without crowding the row.
  defp badge_title(%{typical_source: :cardmarket, status: status} = verdict)
       when status in [:good, :normal, :expensive],
       do: cardmarket_basis_note(verdict)

  defp badge_title(_verdict), do: nil

  def single_verdict_status(:cheaper), do: :good
  def single_verdict_status(:expensive), do: :expensive
  def single_verdict_status(v) when v in [:similar, :pennies], do: :normal
  def single_verdict_status(:unavailable), do: :out_of_stock
  def single_verdict_status(_), do: :insufficient_data

  @doc "Whether a list shows a single's verdict: not for an offer it cannot judge."
  def single_verdict_shown?(verdict), do: single_verdict_status(verdict) != :insufficient_data

  # The same short words as a sealed product's verdict; how the price was
  # judged is told under "Jak liczymy?".
  def single_verdict_label(:unknown), do: gettext("Brak ceny Cardmarket")

  def single_verdict_label(verdict),
    do: verdict_label(%{status: single_verdict_status(verdict)})

  @doc """
  A card's badge, in the words its page uses: the verdict's own label while a
  shop has it in stock; where none of the region's shops does, the region's
  sentence for that (`TcgCheapWeb.RegionText.card_unavailable/0`); where shops
  do not sell singles at all, the Cardmarket price alone. Both the page and its
  link preview draw from here, so their titles cannot drift apart.
  """
  @spec single_badge(map()) :: %{status: atom(), label: String.t()}
  def single_badge(%{cheapest: cheapest, verdict: verdict}) do
    cond do
      not Region.singles?(Region.current()) ->
        %{status: :insufficient_data, label: gettext("Cena na Cardmarket")}

      cheapest ->
        %{status: single_verdict_status(verdict), label: single_verdict_label(verdict)}

      true ->
        %{status: single_verdict_status(verdict), label: RegionText.card_unavailable()}
    end
  end

  attr :id, :string, required: true
  attr :status, :atom, required: true
  slot :header, required: true
  slot :inner_block, required: true

  def verdict_panel(assigns) do
    ~H"""
    <section
      id={@id}
      class={["verdict-block", "verdict-block-#{@status}"]}
      aria-labelledby={"#{@id}-title"}
    >
      <h2 id={"#{@id}-title"} class="sr-only">{gettext("Ocena ceny")}</h2>
      {render_slot(@header)}
      <div class="verdict-body">{render_slot(@inner_block)}</div>
    </section>
    """
  end

  attr :id, :string, required: true
  slot :inner_block, required: true

  def verdict_method(assigns) do
    ~H"""
    <details id={@id} class="verdict-method">
      <summary data-track="product_section_opened" data-track-section="verdict_method">
        {gettext("Jak liczymy?")}<.fluent_icon name={:chevron_down} class="verdict-method-chevron" />
      </summary>
      {render_slot(@inner_block)}
    </details>
    """
  end

  attr :offer, :map, required: true
  attr :preorder?, :boolean, default: false
  attr :prefix, :string, default: "verdict"

  attr :card?, :boolean,
    default: false,
    doc: "the offer is a card's: its price may have no delivery in it (`card_shop_name/1`)"

  attr :delivery, :string,
    default: nil,
    doc: "the shop's delivery, a line under the shop that stays above the link to it"

  attr :cheapest?, :boolean,
    default: true,
    doc: "false where the page names a cheaper offer beside it, a card's other print"

  def verdict_now(assigns) do
    assigns = assign(assigns, :note, assigns.offer && shop_note(assigns.offer, assigns.card?))

    ~H"""
    <div :if={@offer} class="verdict-now">
      <div>
        <p id={"#{@prefix}-price"} class="verdict-price">{Format.price(@offer.price)}</p>
        <p id={"#{@prefix}-shop"} class="verdict-shop">
          <span :if={@cheapest?}>{if(@preorder?,
            do: gettext("najtaniej w przedsprzedaży:"),
            else: gettext("najtaniej teraz:")
          )}&nbsp;</span><strong>{shop_name(@offer)}</strong><span :if={@note}>, {@note}</span>
        </p>
        <p :if={@delivery} id={"#{@prefix}-delivery"} class="guide-note verdict-delivery">
          {@delivery}
        </p>
      </div>
      <a
        id={"#{@prefix}-go"}
        href={offer_url(@offer)}
        target="_blank"
        rel="noopener nofollow"
        class="verdict-go"
        data-track="shop_link_clicked"
        data-track-placement="verdict"
        data-track-shop={@offer.shop}
        data-track-price={@offer.price}
        data-track-in-stock={to_string(@offer.in_stock)}
        data-track-preorder={to_string(Map.get(@offer, :preorder, false))}
      >
        {gettext("Do sklepu")}<span class="sr-only">{gettext("(otwiera się w nowej karcie)")}</span>
      </a>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :offer, :map, required: true
  attr :card?, :boolean, default: false, doc: "as `verdict_now/1` takes it"
  attr :preorder?, :boolean, default: false
  attr :print, :string, default: nil, doc: "a card's print, when it is not the ordinary one"
  attr :trend, :any, default: nil, doc: "a card's Cardmarket price without delivery"

  @doc """
  The page's answer in one sentence right under its name, with the day the price
  was read. AI assistants quote a page from its heading on, and only about 200
  characters of it, so the price stands before everything else said there. A
  card's Cardmarket price follows, for whoever asks what their copy is worth.
  """
  def lowest_price(assigns) do
    ~H"""
    <p id={@id} class="lowest-price">
      {lowest_price_text(assigns)}{if(@trend, do: " " <> cardmarket_sentence(@trend))}
    </p>
    """
  end

  @doc "A Cardmarket price without delivery, as a sentence."
  @spec cardmarket_sentence(integer() | Decimal.t()) :: String.t()
  def cardmarket_sentence(trend),
    do: gettext("Na Cardmarket %{price} (bez wysyłki).", price: Format.limit_price(trend))

  defp lowest_price_text(%{offer: offer, print: print, preorder?: preorder?} = assigns) do
    delivery = if assigns.card?, do: dearer_delivery(offer)

    shop =
      if delivery,
        do: shop_name(offer) <> " " <> delivery,
        else: quoted_shop_name(offer, shop_note(offer, assigns.card?))

    price = Format.price(offer.price) <> if(print, do: " (#{print})", else: "")
    date = offer.last_seen_at |> DateTime.to_date() |> Format.date()

    text =
      if preorder?,
        do:
          gettext(
            "Najniższa cena w przedsprzedaży: %{price} w sklepie %{shop} (sprawdzona %{date}).",
            date: date,
            price: price,
            shop: shop
          ),
        else:
          gettext("Najniższa cena teraz: %{price} w sklepie %{shop} (sprawdzona %{date}).",
            date: date,
            price: price,
            shop: shop
          )

    text |> Format.sentence() |> glue_short_words()
  end

  # What follows the shop's name: where its parcel ships from, with the
  # delivery in the price or not.
  defp shop_note(offer, true), do: card_shop_note(offer)
  defp shop_note(offer, false), do: delivered_term(offer)

  @doc """
  A Cardmarket price in złoty behind the Cardmarket logo, the one mark for a
  Cardmarket reference price, linking to the product there.
  """
  attr :price, :any, required: true
  attr :href, :string, required: true
  attr :id, :string, default: nil
  attr :class, :any, default: nil
  # The click's analytics properties: where the link is, and what it opens.
  attr :placement, :string, required: true
  attr :cardmarket_id, :integer, required: true
  attr :card, :any, default: nil

  def cardmarket_price(assigns) do
    ~H"""
    <a
      id={@id}
      href={@href}
      target="_blank"
      rel="noopener nofollow"
      class={["cardmarket-price", @class]}
      data-track="cardmarket_link_clicked"
      data-track-placement={@placement}
      data-track-cardmarket-id={@cardmarket_id}
      data-track-card={@card}
      title={gettext("Cena na Cardmarket (bez wysyłki)")}
    >
      <img src={~p"/images/cardmarket.png"} alt="Cardmarket" width="16" height="16" />{Format.limit_price(
        @price
      )}
    </a>
    """
  end

  @doc "A product's page on Cardmarket, by its Cardmarket product id."
  @spec cardmarket_url(integer()) :: String.t()
  def cardmarket_url(id), do: "https://www.cardmarket.com/en/Pokemon/Products?idProduct=#{id}"

  attr :product, :map, required: true
  attr :cardmarket_price, :any, required: true
  attr :eur_rate, :map, default: nil

  attr :id, :string, default: "product-cardmarket"
  attr :reverse, :any, default: nil
  attr :reverse_pln, :any, default: nil

  def cardmarket_reference(assigns) do
    assigns = assign(assigns, :converted?, !euro_region?())

    ~H"""
    <section
      id={@id}
      class="product-section cardmarket-reference"
      aria-labelledby={"#{@id}-title"}
    >
      <div class="product-section-heading">
        <h2 id={"#{@id}-title"} class="cardmarket-title">
          <img src={~p"/images/cardmarket.png"} alt="" width="24" height="24" />{gettext(
            "Cena na Cardmarket"
          )}
        </h2>
        <p :if={@product.cardmarket_price_updated_on}>
          {gettext("stan na %{date}", date: Format.date(@product.cardmarket_price_updated_on))}
        </p>
      </div>
      <%= if @product.cardmarket_trend || @reverse do %>
        <p :if={@product.cardmarket_trend} id="cardmarket-trend" class="cardmarket-trend">
          {gettext("Trend:")} <strong>{Format.eur(@product.cardmarket_trend)}</strong>
          <span :if={@converted? && @cardmarket_price}>≈ {Format.rough_price(@cardmarket_price)}</span>
        </p>
        <p :if={@reverse} class="cardmarket-trend">
          {gettext("Reverse holo:")}
          <strong>{Format.eur(@reverse)}</strong><span :if={@converted? && @reverse_pln}>≈ {Format.rough_price(
            @reverse_pln
          )}</span>
        </p>
        <p class="guide-note">
          {gettext("Europejska giełda.")}
          <span :if={@converted? && @eur_rate}>
            {euro_rate_note(@eur_rate)}
          </span>
          <span :if={listed_since?(@product.cardmarket_added_on)} id="product-added">
            {gettext("Na Cardmarket od %{date}.", date: Format.date(@product.cardmarket_added_on))
            |> Format.sentence()}
          </span>
        </p>
        <p class="reference-link">
          <a
            href={cardmarket_url(@product.cardmarket_id)}
            target="_blank"
            rel="noopener nofollow"
            data-track="cardmarket_link_clicked"
            data-track-placement="product_reference"
            data-track-cardmarket-id={@product.cardmarket_id}
          >
            {gettext("Zobacz na Cardmarket")} →
          </a>
        </p>
      <% else %>
        <p id="cardmarket-none" class="guide-note">
          {gettext("Cardmarket nie podaje jeszcze ceny tego produktu.")}
        </p>
      <% end %>
    </section>
    """
  end

  # Cardmarket's filler for a product whose listing day it does not know: the
  # next earliest day in its catalogue is years later.
  @unknown_listing_day ~D[2007-01-01]

  defp listed_since?(nil), do: false
  defp listed_since?(date), do: date != @unknown_listing_day

  @doc """
  Whether the current region prices in euro, as Cardmarket does: its
  Cardmarket prices need no conversion, nor a note on the euro's rate.
  """
  @spec euro_region?() :: boolean()
  def euro_region?, do: Region.current().market.currency == "EUR"

  @doc """
  The euro's rate behind a Cardmarket price in the region's currency: NBP's
  own for złoty; another currency's goes through złoty at NBP's rates.
  """
  @spec euro_rate_note(%{rate: Decimal.t(), date: Date.t()}) :: String.t()
  def euro_rate_note(rate) do
    note =
      case Format.currency_symbol() do
        "zł" ->
          gettext("Kurs NBP %{rate} zł z %{date}.",
            rate: Format.rate(rate.rate),
            date: Format.date(rate.date)
          )

        # The pound leads its amount ("£0.84"), so the rate takes its symbol;
        # the empty currency placeholder leaves the one space it stood in.
        "£" ->
          gettext("Kurs %{rate} %{currency} za euro z kursów NBP z %{date}.",
            rate: "£" <> Format.rate(rate.rate, 4),
            currency: "",
            date: Format.date(rate.date)
          )
          |> String.replace("  ", " ")

        # A rate tens or hundreds of units to the euro reads in hundredths.
        currency ->
          gettext("Kurs %{rate} %{currency} za euro z kursów NBP z %{date}.",
            rate: Format.rate(rate.rate, 2),
            currency: currency,
            date: Format.date(rate.date)
          )
      end

    Format.sentence(note)
  end
end
