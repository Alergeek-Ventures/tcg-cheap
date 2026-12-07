defmodule TcgCheapWeb.ListingComponents do
  @moduledoc "The rows of the product and card lists, with their images, prices and meta lines."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  import TcgCheapWeb.OfferComponents
  import TcgCheapWeb.VerdictComponents

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{Editions, Kinds}
  alias TcgCheapWeb.{Format, Paths, Region}

  def card_variant_label(:normal), do: gettext("Zwykła / holo")
  def card_variant_label(:reverse), do: gettext("Reverse holo")
  def card_variant_label(:special), do: gettext("Wzór specjalny")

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
  How a card list splits its results, as its counter reads them: the cards
  shops have in stock and those no shop has. A search whose every card lacks
  a shop leads with the cards no shop has (`stock: :out`); its `out_count` is
  then 0 and `main_count` is the leading group's total.
  """
  @spec card_groups(non_neg_integer(), non_neg_integer()) :: %{
          total: non_neg_integer(),
          stock: :in | :out,
          count: non_neg_integer(),
          main_count: non_neg_integer(),
          out_count: non_neg_integer()
        }
  def card_groups(in_stock_count, out_count) do
    only_out? = in_stock_count == 0 and out_count > 0

    %{
      total: in_stock_count + out_count,
      stock: if(only_out?, do: :out, else: :in),
      count: in_stock_count,
      main_count: if(only_out?, do: out_count, else: in_stock_count),
      out_count: if(only_out?, do: 0, else: out_count)
    }
  end

  @doc """
  A card list's counter: the cards shops have in stock, with or without a
  search (0 when no card is), or the plain zero of an empty result.
  """
  def card_count_label(0, _stock, _main), do: Format.cards(0)

  def card_count_label(_total, :in, in_stock),
    do: gettext("%{cards} w sklepach", cards: Format.cards(in_stock))

  def card_count_label(_total, :out, _out_of_stock),
    do: gettext("%{cards} w sklepach", cards: Format.cards(0))

  @doc "A card's row in a list: image, name, number and set, cheapest shop, verdict and price."
  attr :id, :string, required: true
  attr :row, :map, required: true
  attr :placement, :string, default: "list", doc: "where the click came from, for analytics"
  attr :rarity?, :boolean, default: false, doc: "name the rarity, for printings of one card"

  attr :verdict?, :boolean,
    default: true,
    doc: "judge the shop's price; a guide for sellers shows the price alone"

  attr :bare_list?, :boolean,
    default: false,
    doc:
      "the list's note states the delivery of every card's shop, as where no singles shop is at home (a set whose cards one shop abroad sells)"

  attr :cardmarket_caption?, :boolean,
    default: false,
    doc:
      "a price from Cardmarket alone, for a card no shop has in stock, says so where a shop's name would stand (a search's rows)"

  def card_row(assigns) do
    # With an offer in stock, the row answers as the card's page does: its
    # cheapest shop, the verdict and that shop's price. Without one, the
    # lower known price.
    singles? = Region.singles?(Region.current())
    # Without singles shops in the region, only Cardmarket's price.
    offer = if(singles?, do: assigns.row.offer)
    noted? = assigns.bare_list? or !Region.own_singles?(Region.current())

    assigns =
      assign(assigns,
        status: single_verdict_status(assigns.row.verdict),
        singles?: singles?,
        offer: offer,
        # Where no shop at home sells the card, its price has no delivery in
        # it: the list's note says so where it states the delivery, else the
        # row says where the shop ships from beside its name.
        delivery_beside?: assigns.row.abroad_only?,
        delivery_noted?: noted?,
        shop_class:
          if(assigns.row.abroad_only?,
            do: "guide-product-shop guide-product-shop-beside",
            else: "guide-product-shop"
          ),
        shop_note: offer && !(assigns.row.abroad_only? and noted?) && card_row_note(offer),
        price:
          Cards.Guide.price(%{
            offer_price: assigns.row.price,
            cardmarket_trend: assigns.row.cardmarket_trend
          })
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
            <span :if={@rarity? && @row.card.rarity}>{Cards.Rarities.label(@row.card.rarity)} ·</span>
            {@row.card.number} · {@row.expansion_name}
          </p>
        </div>
        <div class="guide-product-deal">
          <%= if @offer do %>
            <%!-- The list's note says the prices have no delivery; the row names the shop only. --%>
            <span :if={!@shop_note} class={@shop_class}>{shop_name(@offer)}</span>
            <span :if={@shop_note} class={@shop_class}>
              <.card_shop offer={@offer} note={@shop_note} />
            </span>
            <%!-- Without a Cardmarket price there is nothing to judge; the card's page says why. --%>
            <.verdict_badge
              :if={@verdict? and @status != :insufficient_data}
              verdict={%{status: @status}}
              id={"card-verdict-#{@row.card.id}"}
              class="guide-product-verdict"
            />
            <p class="guide-product-price"><strong>{Format.price(@offer.price)}</strong></p>
          <% else %>
            <span
              :if={@cardmarket_caption? && @price && @singles?}
              class="guide-product-shop guide-product-shop-beside"
            >Cardmarket</span>
            <p class="guide-product-price">
              <strong :if={@price}>{Format.price(@price)}</strong>
              <span :if={!@price}>{gettext("Cena nieznana")}</span>
            </p>
          <% end %>
        </div>
      </.link>
    </li>
    """
  end

  @doc "A product's row in a list: photo, name, kind, cheapest shop, verdict and price."
  attr :summary, :map, required: true
  attr :priority, :boolean, default: false, doc: "the list's first photo, loaded eagerly"

  attr :delivery_noted?, :boolean,
    default: false,
    doc:
      "a note above the list says which prices include delivery (`RegionText.list_prices_note/0`), so the row names only the shop"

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
