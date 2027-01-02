defmodule TcgCheapWeb.ListingComponents do
  @moduledoc "The rows of the product and card lists, with their images, prices and meta lines."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.VerdictComponents

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{Editions, Kinds}
  alias TcgCheapWeb.{Format, Paths}

  def card_variant_label(:normal), do: gettext("Zwykła / holo")
  def card_variant_label(:reverse), do: gettext("Reverse holo")
  def card_variant_label(:special), do: gettext("Wzór specjalny")

  @doc """
  The line beside a card's verdict when another printing costs less than the
  one the verdict is about (`TcgCheap.Cards.Guide.cheaper_printing/1`), nil
  when none does or both prices read the same. Beside a price with delivery it
  says that a shop at home's has none.
  """
  @spec cheaper_printing_line(map()) :: String.t() | nil
  def cheaper_printing_line(page) do
    offer = Cards.Guide.cheaper_printing(page)
    own = Cards.Guide.primary(page).cheapest
    price = offer && Format.price(offer.price)

    if offer && price != Format.price(own.price) do
      shop =
        if bare_card_price?(own),
          do: card_shop_name(offer),
          else: quoted_shop_name(offer, card_shop_note(offer))

      gettext("Taniej w innej wersji (%{print}): %{price} – %{shop}",
        print: print_note(offer, page.card),
        price: price,
        shop: shop
      )
    end
  end

  @doc """
  An offer's print of the card: a patterned one by the pattern its title
  names ("wzór: Poké Ball"), one made for a release or a shop by that
  ("Prize Pack"), a stamped one by its stamp ("stempel: Pikachu", or "ze
  stemplem" when the title does not say whose or names only a release whose
  cards are all stamped, `TcgCheap.Cards.Matcher.stamped?/1`), one with both by
  both ("wzór: Cosmos, Prize Pack"), or by the general name of such prints when
  the title names none we know; another by its variant. A copy still in its
  wrapper also says so ("ze stemplem, zafoliowana"). A copy of the first edition
  is named by it, after its print unless that is the normal one
  ("reverse holo, pierwsze wydanie"), and the copy without foil of a holo card by
  that (`TcgCheap.Cards.Guide.non_holo?/1`).
  """
  @spec print_label(map(), map()) :: String.t()
  def print_label(offer, card) do
    cond do
      not first_edition?(offer) -> print_name(offer, card)
      offer.variant == :normal and not Cards.Guide.non_holo?(offer) -> gettext("pierwsze wydanie")
      true -> print_name(offer, card) <> ", " <> gettext("pierwsze wydanie")
    end
  end

  @doc "Whether an offer's title says its copy is of the first edition."
  @spec first_edition?(map()) :: boolean()
  def first_edition?(%{title: "" <> title}), do: Cards.Matcher.first_edition?(title)
  def first_edition?(_offer), do: false

  # Whether an offer's print is another than the ordinary copy a price is
  # taken for when nothing is said.
  defp named_print?(offer),
    do: offer.variant != :normal or first_edition?(offer) or Cards.Guide.non_holo?(offer)

  defp print_name(%{variant: :special, title: title}, card) do
    words =
      title
      |> Cards.Matcher.print_words(card.name)
      |> Cards.AscendedHeroes.name_print(card)

    cond do
      not Cards.Matcher.sealed?(words) -> special_print(words)
      Cards.Matcher.marked_print?(words) -> special_print(words) <> ", " <> gettext("zafoliowana")
      true -> gettext("zafoliowana")
    end
  end

  defp print_name(%{variant: variant} = offer, _card) do
    if Cards.Guide.non_holo?(offer),
      do: gettext("bez holo"),
      else: card_variant_label(variant)
  end

  @doc """
  What sets an offer that a page names as a price apart from an ordinary copy
  in good condition: its print, unless it is the normal one, and the condition
  its title states ("reverse holo, Light Played"); nil when nothing does.
  """
  @spec print_note(map(), map()) :: String.t() | nil
  def print_note(offer, card) do
    print =
      if named_print?(offer),
        do: offer |> print_label(card) |> print_in_sentence(offer.variant)

    notes = Enum.reject([print, condition_label(offer.condition)], &is_nil/1)
    if notes != [], do: Enum.join(notes, ", ")
  end

  # The note stands inside a sentence: a variant's name starts there in lower
  # case ("24 Kč (reverse holo)"). A release's or a shop's name ("Prize Pack")
  # keeps its capital.
  defp print_in_sentence(label, variant) do
    if String.starts_with?(label, card_variant_label(variant)) do
      {first, rest} = String.split_at(label, 1)
      String.downcase(first) <> rest
    else
      label
    end
  end

  @doc "Whether an offer's print of the named card is a patterned reverse holo, as its title names it."
  @spec patterned?(map(), String.t()) :: boolean()
  def patterned?(%{variant: :special, title: title}, card_name),
    do: title |> Cards.Matcher.print_words(card_name) |> pattern() |> is_binary()

  def patterned?(_offer, _card_name), do: false

  @doc """
  The badge of a card's page and of its link preview: the verdict of the page's
  answer (`TcgCheapWeb.VerdictComponents.single_badge/1`), or its print where
  "no Cardmarket price" would read as the card having none. A row's tag is
  written for a sentence, so the badge gives it a capital.
  """
  @spec card_badge(map()) :: %{status: atom(), label: String.t()}
  def card_badge(page) do
    answer = Cards.Guide.primary(page)
    badge = single_badge(answer)

    if Cards.Guide.misread_unknown?(page, answer),
      do: %{
        badge
        | label: Format.capitalize_first(print_label(answer.cheapest, page.card))
      },
      else: badge
  end

  # The pattern, the release and the stamp the title names, else the general name
  # of such prints. Beside a release, a stamp the title does not describe says
  # nothing more.
  defp special_print(words) do
    pattern = pattern(words)
    release = release(words)

    stamp =
      cond do
        stamp = stamp(words) -> gettext("stempel: %{stamp}", stamp: stamp)
        is_nil(release) and Cards.Matcher.stamped?(words) -> gettext("ze stemplem")
        true -> nil
      end

    [pattern && pattern_label(pattern), release, stamp]
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> card_variant_label(:special)
      names -> Enum.join(names, ", ")
    end
  end

  # The energy pattern is an ordinary noun, the others are names.
  defp pattern_label("Energy"), do: gettext("wzór: energia")
  defp pattern_label(pattern), do: gettext("wzór: %{pattern}", pattern: pattern)

  defp pattern(title) do
    Enum.find_value(
      [
        {~r/\bmaster\s*ball/, "Master Ball"},
        {~r/\bpoke\s*ball/, "Poké Ball"},
        {~r/\bquick\s*ball/, "Quick Ball"},
        {~r/\bdusk\s*ball/, "Dusk Ball"},
        {~r/\bfriend\s*ball/, "Friend Ball"},
        {~r/\blove\s*ball/, "Love Ball"},
        # A set can have several balls, and the title does not say which.
        {~r/\b(ball pattern|reverse ball)\b/, "Ball"},
        {~r/\b(energy (rev|reverse|pattern|symbol)|reverse energy)\b/, "Energy"},
        {~r/\b(rocket reverse|team rocket s reverse)\b/, "Team Rocket"},
        {~r/\b(galaxy|galactic)\b/, "Galaxy"},
        {~r/\b(cosmos?|cosmic)\b/, "Cosmos"},
        {~r/\btinsel\b/, "Tinsel"},
        {~r/\bcracked ice\b/, "Cracked Ice"}
      ],
      fn {regex, name} -> if Regex.match?(regex, title), do: name end
    )
  end

  # The release a print was made for, which tells it from the card's
  # other special prints.
  defp release(title) do
    named(title, [
      {~r/\b(prize pack|pps\s*\d)/, "Prize Pack"},
      {~r/\bsoutheast asia\b/, "Southeast Asia Promo"}
    ]) || placement(title)
  end

  defp named(title, names),
    do: Enum.find_value(names, fn {regex, name} -> if Regex.match?(regex, title), do: name end)

  # A tournament's prize card, given to its best players: "Top 32".
  defp placement(title) do
    case Regex.run(~r/\btop\s*(4|8|16|32|64|128)\b/, title) do
      [_, place] -> "Top " <> place
      nil -> nil
    end
  end

  # What a stamp shows: the shop chain the print was made for, whose bare name
  # would read as a second shop, or what the title says before the word "stamp".
  # The snowflake is an ordinary noun, the others are names.
  defp stamp(title) do
    if String.contains?(title, "snowflake stamp"),
      do: gettext("płatek śniegu"),
      else:
        named(title, [
          {~r/\bgamestop\b/, "GameStop"},
          {~r/\beb games\b/, "EB Games"},
          {~r/\bpokemon center\b/, "Pokémon Center"},
          {~r/\bpokemon day\b/, "Pokémon Day"},
          {~r/\bthank you\b/, "Thank You"},
          {~r/\bw (stamp|promo\b)/, "W"},
          {~r/\bcharizard stamp/, "Charizard"},
          {~r/\bmewtwo stamp/, "Mewtwo"},
          {~r/\bpikachu stamp/, "Pikachu"}
        ])
  end

  @doc """
  The print and condition an ungraded offer's price is for, as the card pages
  name them: "Reverse holo · Near Mint"; nil for the plain normal print of an
  unrecorded or unheard condition.
  """
  @spec card_offer_note(map()) :: String.t() | nil
  def card_offer_note(offer) do
    print =
      case Map.get(offer, :variant) do
        nil -> nil
        :normal -> nil
        variant -> card_variant_label(variant)
      end

    [print, condition_label(Map.get(offer, :condition))]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
    |> case do
      "" -> nil
      note -> note
    end
  end

  @doc """
  Product packaging image from our storage, else a placeholder drawn for its kind.

  With a `blur` (the photo's tiny inline preview), the preview shows blurred
  right away and the photo fades in over it once it has loaded (see the
  `data-progressive` script in the root layout).
  """
  attr :small_photo, :string, default: nil, doc: "the `small` variant (192 px), once stored"
  attr :photo, :string, default: nil
  attr :page_photo, :string, default: nil
  attr :blur, :string, default: nil
  attr :sizes, :string, default: nil
  attr :kind, :atom, default: nil
  attr :alt, :string, required: true
  attr :class, :any, default: nil
  attr :loading, :string, default: "lazy"
  attr :fetchpriority, :string, default: nil

  def product_image(assigns) do
    assigns =
      assigns
      |> assign(:url, assigns.photo)
      |> assign(:srcset, srcset(assigns))
      |> assign(:shape, placeholder_shape(assigns.kind))

    ~H"""
    <div class={["product-image", !@url && "product-image-placeholder", @class]}>
      <img :if={@url && @blur} src={@blur} alt="" aria-hidden="true" class="product-image-blur" />
      <img
        :if={@url}
        data-progressive={@blur && true}
        src={@url}
        srcset={@srcset}
        sizes={@srcset && @sizes}
        alt={@alt}
        loading={@loading}
        fetchpriority={@fetchpriority}
        decoding="async"
        referrerpolicy="no-referrer"
      />
      <svg :if={!@url && @alt == ""} viewBox="0 0 64 48" aria-hidden="true" focusable="false">
        <path :for={d <- @shape} d={d} />
      </svg>
      <svg
        :if={!@url && @alt != ""}
        viewBox="0 0 64 48"
        role="img"
        aria-label={gettext("Brak zdjęcia")}
      >
        <path :for={d <- @shape} d={d} />
      </svg>
    </div>
    """
  end

  defp srcset(%{photo: photo, page_photo: page_photo} = assigns)
       when is_binary(photo) and is_binary(page_photo) do
    [{assigns.small_photo, 192}, {photo, 352}, {page_photo, 960}]
    |> Enum.filter(&elem(&1, 0))
    |> Enum.map_join(", ", fn {url, width} -> "#{url} #{width}w" end)
  end

  defp srcset(_assigns), do: nil

  @doc "Line drawings (64×48, stroked) of the packaging, so a product without a photo still reads by shape."
  @spec placeholder_shape(atom()) :: [String.t()]
  def placeholder_shape(:booster),
    do: ["M24 6h16l2 4-2 4v20l2 4-2 4H24l-2-4 2-4V14l-2-4z", "M24 14h16M24 34h16"]

  def placeholder_shape(:blister),
    do: ["M14 6h36v36H14z", "M20 14h10v22H20zM34 14h10v22H34z", "M28 9h8"]

  def placeholder_shape(:tin),
    do: ["M16 12c0-4 32-4 32 0v24c0 4-32 4-32 0z", "M16 12c0 4 32 4 32 0"]

  def placeholder_shape(:deck), do: ["M18 8h24v32H18z", "M22 12h16v24H22z"]

  def placeholder_shape(:card_set),
    do: ["M14 10h20v28H14z", "M22 8h20v28H22z", "M30 6h20v28H30z"]

  def placeholder_shape(:case), do: ["M8 12h48v28H8z", "M8 20h48M24 12v28M40 12v28"]
  def placeholder_shape(:booster_box), do: ["M10 16h44v24H10z", "M10 16l6-8h44l-6 8M54 40l6-8V8"]
  def placeholder_shape(_kind), do: ["M8 10h48v30H8z", "M8 18h48M24 10v8M40 10v8"]

  @doc """
  How a card list's counter reads its scope's count: the leading group is the
  whole scope (`stock: :in` for the cards in shops; the caller restates it as
  `:all` for every card), so total, count and main count are one number.
  """
  @spec card_groups(non_neg_integer()) :: %{
          total: non_neg_integer(),
          stock: :in,
          count: non_neg_integer(),
          main_count: non_neg_integer()
        }
  def card_groups(count),
    do: %{total: count, stock: :in, count: count, main_count: count}

  @doc """
  A card list's counter: the cards shops have in stock (`:in`), every card
  of the list's scope (`:all`, the plain count), with or without a search,
  or the plain zero of an empty result.
  """
  def card_count_label(0, _stock, _main), do: Format.cards(0)

  def card_count_label(_total, :all, count), do: Format.cards(count)

  def card_count_label(_total, :in, in_stock),
    do: gettext("%{cards} w sklepach", cards: Format.cards(in_stock))

  @doc """
  A card's row in a list: image, name, number and set, and its price, the
  Cardmarket trend behind Cardmarket's logo (`TcgCheap.Cards.Guide.price/1`).
  The card's page compares the shops' offers with it. A list of cards in stock
  (`offer?`) shows the offer the card's page leads with instead: its price, its
  shop and, unless it is the normal one, its print.
  """
  attr :id, :string, required: true
  attr :row, :map, required: true
  attr :placement, :string, default: "list", doc: "where the click came from, for analytics"
  attr :rarity?, :boolean, default: false, doc: "name the rarity, for printings of one card"

  attr :offer?, :boolean,
    default: false,
    doc: "price the card at its shop offer, which it must have"

  def card_row(assigns) do
    assigns =
      assign(assigns,
        offer: assigns.offer? && assigns.row.offer,
        price: Cards.Guide.price(assigns.row)
      )

    ~H"""
    <li
      id={@id}
      class="guide-product guide-card"
    >
      <.link
        navigate={Paths.localize(@row.path)}
        class="guide-product-link"
        data-track="card_clicked"
        data-track-placement={@placement}
        data-track-card={@row.card.id}
        data-track-card-name={@row.card.name}
        data-track-verdict={@row.verdict}
      >
        <div class="guide-product-image guide-card-image">
          <img
            :if={@row.image}
            src={@row.image}
            alt=""
            loading="lazy"
            width="88"
            height="88"
          />
          <span :if={!@row.image} class="guide-card-placeholder" aria-hidden="true"></span>
        </div>
        <div class="guide-product-copy">
          <h3 class="guide-product-name">{@row.card.name}</h3>
          <p class="guide-product-meta">
            {card_meta(@row, @rarity?, @offer && offer_terms(@offer, @row.card))}
          </p>
        </div>
        <div :if={@offer} class="guide-product-deal">
          <span class="guide-product-shop">{card_shop_name(@offer)}</span>
          <p class="guide-product-price"><strong>{Format.price(@offer.price)}</strong></p>
        </div>
        <div :if={!@offer} class="guide-product-deal">
          <%!-- The row links to the card's page, so the logo marks the price
               rather than linking to Cardmarket; the card's page does. --%>
          <p class="guide-product-price">
            <strong
              :if={@price}
              class="guide-product-cardmarket"
              title={gettext("Cena na Cardmarket (bez wysyłki)")}
            >
              <img src={~p"/images/cardmarket.png"} alt="Cardmarket" width="16" height="16" />{Format.price(
                @price
              )}
            </strong>
            <span :if={!@price}>{gettext("Brak ceny Cardmarket")}</span>
          </p>
        </div>
      </.link>
    </li>
    """
  end

  # The print and the stated condition the row's price is for, named as on the
  # card's own page.
  defp offer_terms(offer, card) do
    print = if named_print?(offer), do: print_label(offer, card)
    Enum.reject([print, condition_label(offer.condition)], &is_nil/1)
  end

  defp card_meta(%{card: card, expansion_name: set}, rarity?, print) do
    rarity = if rarity? && card.rarity, do: [Cards.Rarities.label(card.rarity)], else: []
    join_terms(rarity ++ [card.number, set] ++ List.wrap(print || nil))
  end

  @doc "A product's row in a list: photo, name, kind, cheapest shop, verdict and price."
  attr :summary, :map, required: true
  attr :priority, :boolean, default: false, doc: "the list's first photo, loaded eagerly"

  attr :delivery_noted?, :boolean,
    default: false,
    doc:
      "a note above the list says which prices include delivery (`RegionText.list_prices_note/0`), so the row names only the shop"

  attr :cardmarket?, :boolean,
    default: false,
    doc:
      "the row prints the compared Cardmarket price beside its own, as the products list does; other lists price the card alone"

  # The whole row leads to the product through its name's link, stretched over
  # the row (CSS), so the "Za mało sklepów" note can open inside the row
  # without nesting a control in a link.
  def product_row(assigns) do
    ~H"""
    <div class="guide-product-link">
      <.product_image
        small_photo={@summary.product.stored_photo_small_url}
        photo={@summary.product.stored_photo_card_url}
        page_photo={@summary.product.stored_photo_page_url}
        blur={@summary.product.photo_placeholder}
        sizes="(max-width: 42rem) 4.5rem, 5.5rem"
        loading={if(@priority, do: "eager", else: "lazy")}
        fetchpriority={if(@priority, do: "high")}
        kind={@summary.product.kind}
        alt=""
        class="guide-product-image"
      />
      <div class="guide-product-copy">
        <h3 class="guide-product-name">
          <.link
            navigate={Paths.product(@summary.product.slug)}
            class="guide-product-target"
            data-track="product_clicked"
            data-track-product-slug={@summary.product.slug}
            data-track-verdict={@summary.verdict.status}
            data-track-preorder={to_string(@summary.preorder?)}
          >{@summary.product.name}</.link>
        </h3>
        <p class="guide-product-meta">
          {product_meta(@summary.product)}
        </p>
      </div>
      <div class="guide-product-deal">
        <span :if={@summary.verdict.cheapest} class="guide-product-shop">
          {if(@delivery_noted?,
            do: shop_name(@summary.verdict.cheapest),
            else: priced_shop_name(@summary.verdict.cheapest)
          )}
        </span>
        <%= if @summary.verdict.status in [:cardmarket, :insufficient_data] do %>
          <.few_shops_badge
            verdict={@summary.verdict}
            id={"verdict-#{@summary.product.slug}"}
            class="guide-product-verdict"
          />
        <% else %>
          <.verdict_badge
            verdict={@summary.verdict}
            id={"verdict-#{@summary.product.slug}"}
            class="guide-product-verdict"
          />
        <% end %>
        <p :if={@summary.verdict.cheapest} class="guide-product-price">
          <span
            :if={@summary.preorder?}
            id={"preorder-#{@summary.product.slug}"}
            class="guide-product-preorder"
          >
            <.verdict_icon status={:preorder} />{preorder_tag(@summary.premiere_in)}
          </span>
          <strong>{Format.price(@summary.verdict.cheapest.price)}</strong>
          <span
            :if={
              @cardmarket? && @summary.verdict.status in [:cardmarket, :insufficient_data] &&
                @summary.cardmarket_price
            }
            id={"cardmarket-#{@summary.product.slug}"}
            class="guide-product-reference"
          >
            {gettext("Cardmarket (bez wysyłki): %{price}",
              price: Format.price(@summary.cardmarket_price)
            )}
          </span>
        </p>
      </div>
    </div>
    """
  end

  @doc """
  Kind, the set where the name does not already say it, and the language
  edition unless English: "Kolekcja · Pitch Black", "Booster · Japońska".
  """
  @spec product_meta(TcgCheap.Sealed.Product.t()) :: String.t()
  def product_meta(%{set_name: set} = product) do
    set =
      if set && !String.contains?(String.downcase(product.name), String.downcase(set)), do: set

    edition = if product.edition != :en, do: Editions.label(product.edition)

    [Kinds.label(product.kind), set, edition]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" · ")
  end

  @doc ~S'The list tag of a pre-order: "przedsprzedaż · za 4 dni", or plain without a coming premiere.'
  @spec preorder_tag(non_neg_integer() | nil) :: String.t()
  def preorder_tag(nil), do: gettext("przedsprzedaż")

  def preorder_tag(days),
    do: gettext("przedsprzedaż · %{when}", when: Format.days_until(days))
end
