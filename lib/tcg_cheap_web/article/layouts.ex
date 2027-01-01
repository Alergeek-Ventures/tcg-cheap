defmodule TcgCheapWeb.Article.Layouts do
  @moduledoc """
  The five visual article layouts every region shares: the answer chips, the
  packaging and card tiles, the price bars, the shop rows and the kind blocks
  of a topic, in the order a reader compares them.

  A layout takes two maps:

    * **rows** - plain data built by `TcgCheapWeb.Article.Rows` (or by an
      article itself): dates, `Decimal` amounts, counts, shop keys, paths,
      photos and the price's `basis` (`:domestic`, `:abroad`, or `nil` for
      no shop). A row never carries a formatted price, a formatted count or a
      composed shop label.
    * **text** - the region's own words: section headings, leads, captions and
      short notes. A string may hold `%{name}` placeholders, which the layout
      fills with formatted data (see each layout's keys).

  Money, counts, dates and price bases are written inside the layout through
  `TcgCheapWeb.Format` and `TcgCheap.Sealed.Shops`, so a region cannot format
  them differently. Every section without data is dropped, heading included.
  Third-party facts (customs, counterfeit warnings, hand-checked fees) reach a
  page through its text: the layout writes their paragraphs where the topic
  needs them and closes with one sources block, so a page never carries a
  second "Sources" heading.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, ShopsText}

  @typedoc """
  The price's basis of a row: the market's own shop (its item price, delivery
  not counted), a shop abroad (its price with delivery to the market), or no
  shop at all (`nil`).
  """
  @type basis :: :domestic | :abroad | nil

  @typedoc "A product's packaging photo, as the guide's tiles draw it."
  @type photo :: %{image: String.t() | nil, placeholder: String.t() | nil, kind: atom() | nil}

  @typedoc """
  The rows of `booster_prices/2`: the cheapest booster on its basis
  (`cheapest`), the cheapest abroad beside it when the cheapest leads at home
  (`abroad`), the newest set's name and its products (booster, Bundle, ETB,
  Booster Box), the tile row (`tiles`: the cheapest booster, then the newest
  set's Bundle, ETB and Booster Box) and one row per set on the price page.
  """
  @type booster_rows :: %{
          today: Date.t(),
          cheapest: offer_row() | nil,
          abroad: offer_row() | nil,
          newest: String.t() | nil,
          products: [product_row()],
          tiles: [product_row()],
          sets: [set_row()]
        }

  @typedoc "One product offer: its price, shop and basis, and the product's page."
  @type offer_row :: %{
          set: String.t() | nil,
          product: String.t() | nil,
          price: Decimal.t(),
          shop: String.t() | nil,
          basis: basis(),
          path: String.t() | nil
        }

  @typedoc "One product of the newest set, in the row shape the tiles and kinds read."
  @type product_row :: %{
          kind: atom(),
          name: String.t(),
          path: String.t() | nil,
          price: Decimal.t(),
          shop: String.t() | nil,
          basis: basis(),
          boosters: non_neg_integer() | nil,
          photo: photo()
        }

  @typedoc """
  One set of the price bars: its cheapest booster and how many shops have it.
  `shop` and `basis` are optional, so rows built before the bars named a
  price's basis keep rendering with the availability note alone.
  """
  @type set_row :: %{
          required(:name) => String.t(),
          required(:path) => String.t() | nil,
          required(:price) => Decimal.t(),
          required(:shops) => non_neg_integer(),
          optional(:shop) => String.t() | nil,
          optional(:basis) => basis(),
          optional(:stocked_domestic) => non_neg_integer(),
          optional(:stocked_abroad) => non_neg_integer()
        }

  @typedoc """
  The rows of `expensive_cards/2`: the ranking's day and basis, the cards and
  how many of the market's offers are graded and raw, how many shops sell
  singles and which, and the two guide pages the note links.
  """
  @type card_ranking_rows :: %{
          today: Date.t(),
          basis: :shops | :abroad | :cardmarket,
          cards: [card_row()],
          graded: non_neg_integer(),
          raw: non_neg_integer(),
          shops_total: non_neg_integer(),
          singles_shops: [String.t()],
          cards_path: String.t() | nil,
          card_value_path: String.t() | nil
        }

  @typedoc """
  One card of the tiles: the card's Cardmarket trend as its one price, the
  cheapest shop offer beside it, the identity facets the tile prints (a
  rarity, a number, an expansion - the row builder's own list) and the card's
  page.
  """
  @type card_row :: %{
          # A shop abroad's offer says whether delivery is already in it, free
          # at that price or paid on top; a row priced at home, and a value
          # example, carries none.
          optional(:delivery) => :included | :free | :separate | nil,
          # The cheapest in-stock offer of the market's shops, printed under
          # the price with its shop and basis.
          optional(:offer_price) => Decimal.t() | nil,
          # Marks a tile whose one price is the shop offer the bars count
          # (see `price`).
          optional(:price_from) => :offer | nil,
          name: String.t(),
          set: String.t() | nil,
          meta: [String.t() | nil],
          # The card's one price: the Cardmarket trend, without delivery, or
          # the shop offer the bars count where the market prices its cards
          # from shops abroad.
          price: Decimal.t() | nil,
          shop_name: String.t() | nil,
          basis: basis(),
          cardmarket: Decimal.t() | nil,
          image: String.t() | nil,
          path: String.t() | nil
        }

  @typedoc """
  The rows of `card_value/2`: the spread's day and basis, its figures and
  bins, a few example cards, and the guide pages beside them.
  """
  @type value_rows :: %{
          today: Date.t(),
          basis: :shops | :abroad | :cardmarket,
          spread: spread() | nil,
          cards: [card_row()],
          cards_path: String.t() | nil,
          priciest_path: String.t() | nil,
          scanner_path: String.t() | nil,
          where_to_buy_path: String.t() | nil
        }

  @typedoc "The prices' spread as `TcgCheap.Cards.Value` reads it."
  @type spread :: TcgCheap.Cards.Value.spread()

  @typedoc """
  The rows of `where_to_buy/2`: the shops with stock, their delivery, the
  cheapest products, and the shops abroad that deliver to the market.
  """
  @type buy_rows :: %{
          today: Date.t(),
          cheapest: offer_row() | nil,
          stocked: non_neg_integer(),
          domestic: non_neg_integer(),
          # Every home shop with stock, most stock first: the text names them all.
          largest: [String.t()],
          products: [product_row()],
          delivery_from: Decimal.t() | nil,
          free_from: Decimal.t() | nil,
          shops: [shop_row()],
          abroad: non_neg_integer(),
          abroad_total: non_neg_integer(),
          abroad_shops: [abroad_row()],
          unpriced_abroad: non_neg_integer(),
          singles_count: non_neg_integer(),
          singles_names: [String.t()],
          # The cheapest in-stock single booster at home: the where-to-buy
          # page's places.
          cheapest_booster: map() | nil
        }

  @typedoc """
  The rows of releases/2: the next coming set (next, with its pre-order tiles
  and the shops taking its pre-orders), every coming set (upcoming, nearest
  first) and the recent released sets, newest first (recent), with today's
  cheapest in-stock booster, or booster nil when no shop has one in stock.
  """
  @type releases_rows :: %{
          today: Date.t(),
          next: upcoming_set() | nil,
          upcoming: [upcoming_set()],
          recent: [recent_set()]
        }

  @typedoc "One coming set: its release day, its page and its pre-order tiles."
  @type upcoming_set :: %{
          name: String.t(),
          released_on: Date.t(),
          path: String.t(),
          tiles: [product_row()],
          preorder_shops: non_neg_integer()
        }

  @typedoc """
  One released set: its release day, its page and today's cheapest in-stock
  booster (offer_row() or nil).
  """
  @type recent_set :: %{
          name: String.t(),
          released_on: Date.t(),
          path: String.t(),
          booster: offer_row() | nil
        }

  @typedoc "One shop at home: its stock, free-delivery threshold and delivery floor."
  @type shop_row :: %{
          key: String.t(),
          name: String.t(),
          url: String.t(),
          in_stock: non_neg_integer(),
          cards_in_stock: non_neg_integer(),
          free_from: Decimal.t() | nil,
          delivery_from: Decimal.t() | nil
        }

  @typedoc "One shop abroad: the delivery price to the market, or nil when unknown."
  @type abroad_row :: %{
          key: String.t(),
          name: String.t(),
          url: String.t(),
          delivery: Decimal.t() | nil
        }

  @typedoc """
  The rows of `delivery_abroad/2`: the shops abroad that publish a delivery
  price to the market, what they stock, and the products a reader orders from
  them.
  """
  @type delivery_rows :: %{
          today: Date.t(),
          count: non_neg_integer(),
          unpriced: non_neg_integer(),
          cheapest: delivery_shop_row() | nil,
          free_from: Decimal.t() | nil,
          stock: non_neg_integer(),
          shops: [delivery_shop_row()],
          products: [product_row()]
        }

  @typedoc "One shop abroad on the delivery page: where it ships from and its delivery price."
  @type delivery_shop_row :: %{
          key: String.t(),
          name: String.t(),
          url: String.t(),
          country: String.t(),
          delivery: Decimal.t(),
          free_from: Decimal.t() | nil,
          stock: non_neg_integer()
        }

  @doc """
  The booster page: the answer (cheapest booster and the newest set's boxes),
  the packaging tiles (the same cheapest booster first), one bar a set, and
  what each kind of box holds.

  Text keys: `lead`, `lead_abroad`, `lead_none` (templates with `%{set}`,
  `%{price}` and `%{shop}`), optional `lead_both` (also `%{abroad_set}`,
  `%{abroad_price}` and `%{abroad_shop}`, used when a home and an abroad
  offer both exist), `cheapest_label`, `sets_heading`,
  `sets_basis`, `kinds_heading`, `basis_domestic`, `in_stock` (with
  `%{count}`, the shops as a counted phrase, and `%{n}`, the bare number) and
  optional `in_stock_abroad` (the same for the sets found only abroad, named
  without the country; without it `in_stock` carries them too) and optional
  `basis_abroad` (without it a shop abroad is named by its country's
  `delivered_from` phrase).

  With no cheapest offer the page is one lead: no shop has a booster today.

  A region may append its own blocks - one short dated third-party section,
  with its notes - through `extra`; they come after the kind blocks, before
  the sources. Passing `sources_heading` and `sources` (a list of
  `{label, url}`) closes the page with one sources block that lists the
  section's sources beside the page's own, so a page never carries a second
  "Sources" heading.
  """
  @spec booster_prices(booster_rows(), map(), [TcgCheapWeb.Article.block()]) ::
          [TcgCheapWeb.Article.block()]
  def booster_prices(rows, text, extra \\ [])

  def booster_prices(%{cheapest: nil}, text, extra) do
    [{:lead, text.lead_none}] ++ extra ++ sources_section(text)
  end

  def booster_prices(rows, text, extra) do
    [{:lead, booster_lead(rows, text)}] ++
      chips_block(booster_chips(rows, text)) ++
      products_block(rows.tiles, text) ++
      sets_section(rows.sets, text) ++
      kinds_section(rows.products, text) ++ extra ++ sources_section(text)
  end

  # A home offer leads; when an abroad offer exists beside it, the lead names
  # both on their own bases, so a delivered abroad price is never compared with
  # a home item price as if the two were the same figure.
  defp booster_lead(%{cheapest: %{basis: :domestic} = offer} = rows, text) do
    case rows[:abroad] do
      nil ->
        fill(text.lead, offer_values(offer))

      abroad ->
        fill(
          Map.get(text, :lead_both, text.lead),
          Map.merge(offer_values(offer), abroad_values(abroad))
        )
    end
  end

  defp booster_lead(%{cheapest: offer}, text), do: fill(text.lead_abroad, offer_values(offer))

  defp offer_values(offer) do
    %{
      "set" => offer.set,
      "price" => Format.price(offer.price),
      "shop" => Shops.name(offer.shop)
    }
  end

  defp abroad_values(offer) do
    %{
      "abroad_set" => offer.set,
      "abroad_price" => Format.price(offer.price),
      "abroad_shop" => Shops.name(offer.shop)
    }
  end

  defp booster_chips(rows, text) do
    [
      booster_cheapest_chip(rows.cheapest, text)
      | Enum.map(box_products(rows.products), &box_chip(&1, rows.newest, text))
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp booster_cheapest_chip(nil, _text), do: nil

  defp booster_cheapest_chip(offer, text) do
    %{
      label: linked(text.cheapest_label, offer.path),
      value: Format.price(offer.price),
      caption: offer.set,
      detail: basis_note(offer, text)
    }
  end

  defp box_chip(row, newest, text) do
    %{
      label: linked(kind_title(row.kind), row.path),
      value: Format.price(row.price),
      caption: newest,
      detail: basis_note(row, text)
    }
  end

  defp box_products(products), do: Enum.reject(products, &(&1.kind == :booster))

  defp sets_section([], _text), do: []

  defp sets_section(sets, text) do
    [{:h2, text.sets_heading}, {:p, text.sets_basis} | set_groups(sets, text)]
  end

  # A bar's length compares prices on one basis only: a home shop's item price
  # is not the same figure as a shop abroad's price with its delivery. When the
  # sets mix the two, the home sets stay first and the sets found only abroad
  # follow under a caption, each group counter naming the shops it counts.
  # Both groups keep one scale: the longest bar in either is the whole chart's
  # full width, so the two charts read as two rows of one comparison.
  defp set_groups(sets, text) do
    {abroad, home} = Enum.split_with(sets, &(&1[:basis] == :abroad))
    dearest = sets |> Enum.map(& &1.price) |> Enum.max(Decimal, fn -> nil end)

    if abroad == [] or home == [] do
      # One basis only: the counter counts the shops of that basis, never every
      # shop that lists the product, so a domestic price never carries a count
      # that includes shops abroad.
      [
        bars_block(
          sets,
          if(abroad == [], do: :stocked_domestic, else: :stocked_abroad),
          dearest,
          text
        )
      ]
    else
      [
        bars_block(home, :stocked_domestic, dearest, text),
        caption_block(text),
        bars_block(abroad, :stocked_abroad, dearest, text)
      ]
      |> Enum.reject(&is_nil/1)
    end
  end

  # The second chart's own caption, ruled off from the first, so two scales in
  # one comparison never read as one chart.
  defp caption_block(text) do
    case Map.get(text, :sets_abroad) || Map.get(text, :basis_abroad) do
      nil -> nil
      caption -> {:caption, caption}
    end
  end

  defp bars_block(sets, count_key, dearest, text) do
    # A set found only abroad counts foreign shops, so it must not say its
    # shops are at home: its own wording names the count without the country.
    in_stock =
      if count_key == :stocked_abroad,
        do: Map.get(text, :in_stock_abroad, text.in_stock),
        else: text.in_stock

    bars =
      Enum.map(sets, fn set ->
        count = Map.get(set, count_key) || set.shops

        %{
          label: set.name,
          path: set.path,
          value: Format.price(set.price),
          note:
            [
              basis_note(set, text),
              fill(in_stock, %{"count" => Format.shops(count), "n" => Format.number(count)})
            ]
            |> Enum.reject(&(&1 in [nil, ""]))
            |> Enum.join(" · "),
          share: share(set.price, dearest)
        }
      end)

    {:bars, bars}
  end

  defp kinds_section([], _text), do: []

  defp kinds_section(products, text) do
    [{:h2, text.kinds_heading} | Enum.map(products, &{:kind, kind(&1, text)})]
  end

  # One kind: the site's own sentence on what it holds, its photo, and the
  # newest set's price of it on the basis its line names. A region may write
  # the sentence itself (`kind_booster`, `kind_bundle`, `kind_etb`), so a page
  # never prints a count its catalogue cannot confirm; otherwise the gettext
  # sentence stands, as the Polish pages keep it.
  defp kind(row, text) do
    Map.merge(row.photo, %{
      name: kind_title(row.kind),
      text: [first_sentence(kind_what(row.kind, row[:boosters], text))],
      price: Format.price(row.price),
      product: row.name,
      path: row.path,
      note: basis_note(row, text)
    })
  end

  defp kind_title(:booster), do: gettext("Booster")
  defp kind_title(:booster_bundle), do: gettext("Booster Bundle")
  defp kind_title(:elite_trainer_box), do: gettext("Elite Trainer Box (ETB)")
  defp kind_title(:booster_box), do: gettext("Booster Box")

  defp kind_what(kind, count, text) do
    case Map.get(text, kind_text_key(kind)) do
      nil -> kind_what(kind, count)
      sentence -> sentence
    end
  end

  defp kind_text_key(:booster), do: :kind_booster
  defp kind_text_key(:booster_bundle), do: :kind_bundle
  defp kind_text_key(:elite_trainer_box), do: :kind_etb
  defp kind_text_key(:booster_box), do: :kind_box

  defp kind_what(:booster) do
    gettext(
      "Saszetka z kartami jednego setu: 10 losowych kart, karta energii i karta z kodem do gry Pokémon TCG Live. Każde pudełko niżej to boostery i coś jeszcze, dlatego liczymy, ile kosztowałyby same boostery z tego pudełka."
    )
  end

  defp kind_what(:booster_bundle),
    do: gettext("Sześć boosterów w kartonowym pudełku. Bez dodatków.")

  defp kind_what(:elite_trainer_box) do
    gettext(
      "Pudełko na prezent albo na start: zwykle dziewięć boosterów, karta promo, akcesoria do gry (koszulki, karty energii, kości, moneta) i pudełko z przegródkami, w którym potem trzymasz karty."
    )
  end

  # A box's booster count is the picked product's own, from its recorded
  # contents; a box whose boosters the catalogue cannot confirm gets a sentence
  # without a number rather than a made-up box size (18-packs and cases exist).
  defp kind_what(:booster_box, count) when is_integer(count) and count > 0 do
    gettext(
      "%{boosters} w zafoliowanym kartonie jednego setu. Wychodzi tylko do zwykłych setów, sety specjalne go nie mają. Do niektórych setów jest też Enhanced Booster Display z dodatkową kartą promo.",
      boosters: Format.boosters(count)
    )
  end

  defp kind_what(:booster_box, _count) do
    gettext(
      "Zafoliowany karton z boosterami jednego setu. Wychodzi tylko do zwykłych setów, sety specjalne go nie mają. Do niektórych setów jest też Enhanced Booster Display z dodatkową kartą promo."
    )
  end

  defp kind_what(kind, _count), do: kind_what(kind)

  defp first_sentence(text) do
    case String.split(text, ". ", parts: 2) do
      [sentence, _rest] -> sentence <> "."
      [sentence] -> sentence
    end
  end

  @doc """
  The dearest cards page: the ranking's lead and figures, one tile a card, the
  note on the price basis and on what the ranking leaves out, and why it is
  short. The ranking is Cardmarket's trend, the card's one price; each tile
  prints it and the cheapest shop offer under it.

  Text keys: `lead` (`%{name}`, `%{set}`, `%{price}`, `%{shop}`),
  `lead_empty`, `lead_cardmarket` (the list has no offer at all),
  optional `lead_no_offer` (the first card has none), `cards_link` (the
  linked label), `cards_prices` (a template with `%{cards}`),
  `dearest`, `singles`, `singles_caption` (`%{shops}`), `graded`,
  `graded_caption`, `raw`, `raw_caption`, `delivery_domestic`,
  `delivery_mixed`, `delivery_abroad`, `graded_note` (`%{graded}`,
  `%{raw}`), `read_note` (`%{link}`), `read_link`, `reason_heading`,
  `reason_base`, `reason_one` (`%{name}`), `reason_none`,
  `reason_many` (`%{verb}`, `%{shops}`, `%{names}`) and `reason_verbs`
  (one, few, many forms of "sell", chosen through `ArticleText.plural/2`).

  The figures count what they name: `singles` labels the domestic shops with
  singles in stock out of `singles_caption`'s `%{shops}` domestic shops, while
  `graded` and `raw` count offers, so their labels say so; their captions are
  optional and carry no counted noun.

  A card's tile prints its trend, then the cheapest shop offer: its shop, its
  price and, where the language passes the optional `delivery_included` and
  `delivery_separate`, whether the shop abroad's price carries delivery to
  the market or leaves it to the card's page. A shop at home prices the card
  without delivery, so the optional `basis_domestic` names that basis beside
  the shop; without it the tile keeps the plain shop name. A list whose
  foreign offers all carry delivery takes the optional `delivery_labeled`;
  without it its note is `delivery_abroad`.
  """
  @spec expensive_cards(card_ranking_rows(), map()) :: [TcgCheapWeb.Article.block()]
  def expensive_cards(%{cards: []} = rows, text) do
    [
      {:lead, text.lead_empty},
      {:p, fill(text.cards_prices, %{"cards" => cards_link(rows.cards_path, text)})}
    ]
  end

  def expensive_cards(rows, text) do
    expensive_lead(rows, text) ++
      chips_block(expensive_chips(rows, text)) ++
      [
        {:cards, card_tiles(rows.cards, text)},
        {:note, expensive_note(rows, text)},
        {:h2, text.reason_heading},
        {:p, short_reason(rows, text)}
      ]
  end

  # The lead quotes the card's Cardmarket trend, the one price every list of
  # cards heads with; the cheapest shop offer follows in the tile and in the
  # first chip. A region whose list has no offer at all words its own lead.
  defp expensive_lead(%{cards: [first | _]} = rows, text) do
    lead =
      if rows.basis == :cardmarket do
        fill(text.lead_cardmarket, trend_slots(first))
      else
        offer = offer_line(first, text)
        template = if offer, do: text.lead, else: Map.get(text, :lead_no_offer) || text.lead
        fill(template, Map.put(trend_slots(first), "shop", offer || ""))
      end

    [{:lead, lead}]
  end

  defp trend_slots(card) do
    %{"name" => card.name, "set" => card.set, "price" => Format.price(card.price)}
  end

  # The first card's cheapest offer, its shop and the offer's basis, exactly
  # as its tile states them; without an offer the lead keeps the shop name.
  defp shop_note(card, text), do: offer_line(card, text) || card.shop_name

  defp expensive_chips(rows, text) do
    first = hd(rows.cards)

    [
      %{
        label: text.dearest,
        value: Format.price(first.price),
        caption: first.name,
        detail: shop_note(first, text)
      },
      %{
        label: text.singles,
        value: Format.number(length(rows.singles_shops)),
        caption: fill(text.singles_caption, %{"shops" => Format.number(rows.shops_total)}),
        detail: Enum.join(rows.singles_shops, ", ")
      },
      %{
        label: text.graded,
        value: Format.number(rows.graded),
        caption: text.graded_caption,
        detail: nil
      },
      %{
        label: text.raw,
        value: Format.number(rows.raw),
        caption: text.raw_caption,
        detail: nil,
        zero: :answer
      }
    ]
  end

  defp expensive_note(rows, text) do
    [
      delivery_note(rows.cards, text),
      graded_note(rows.graded, rows.raw, text),
      read_note(rows.card_value_path, text)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.join(" ")
  end

  # Each offer names its own basis, so the note only has to describe the
  # offers the list carries: its domestic offers, its foreign offers, or the
  # labels the tiles carry. A list whose cards have no offer says nothing.
  defp delivery_note(cards, text) do
    offers = Enum.filter(cards, & &1.shop_name)

    cond do
      offers == [] -> nil
      Enum.all?(offers, &(&1.basis == :domestic)) -> text.delivery_domestic
      Enum.any?(offers, &(&1.basis == :domestic)) -> text.delivery_mixed
      Enum.all?(offers, &(&1[:delivery] in [:free, :separate])) -> text.delivery_abroad
      true -> Map.get(text, :delivery_labeled) || text.delivery_abroad
    end
  end

  defp graded_note(0, _raw, _text), do: nil

  defp graded_note(graded, raw, text) do
    fill(text.graded_note, %{"graded" => Format.number(graded), "raw" => Format.number(raw)})
  end

  defp read_note(nil, _text), do: nil

  defp read_note(path, text) do
    fill(text.read_note, %{"link" => ArticleText.link(text.read_link, path)})
  end

  defp short_reason(rows, text) do
    text.reason_base <> " " <> reason_clause(rows, text)
  end

  defp reason_clause(%{singles_shops: [name]}, text) do
    fill(text.reason_one, %{"name" => name})
  end

  defp reason_clause(%{singles_shops: []}, text), do: text.reason_none

  defp reason_clause(rows, text) do
    count = length(rows.singles_shops)

    fill(text.reason_many, %{
      "verb" => ArticleText.plural(count, text.reason_verbs),
      "count" => Format.number(count),
      "shops" => Format.shops(count),
      "names" => Enum.join(rows.singles_shops, ", ")
    })
  end

  defp cards_link(nil, text), do: text.cards_link

  defp cards_link(path, text), do: ArticleText.link(text.cards_link, path)

  @doc """
  The card value page: the spread's lead and figures, how to read the price on
  a card's page, a few example cards, one bar a price band, and the way out to
  the card list. Each example tile heads with the card's one price - the
  Cardmarket trend, or the shop offer the bars count when the example is one of
  the spread's own cards, marked `price_from: :offer` - and names the shop the
  offer is from.

  Text keys: `lead`, `lead_empty`, `lead_cardmarket`, `cards_link`,
  `cards_trends` and `cards_prices` (templates with `%{cards}`),
  `median`, `median_caption` (`%{cards}`), `ninetieth`,
  `ninetieth_caption`, `dearest_max`, `max_caption`, `over_detail`
  (`%{cards}`, `%{price}`), `count`, `count_caption`, `where_shops`,
  `where_abroad`, `prices_heading`, `prices_basis` (`%{count}`,
  `%{where}`), `band_from` and `band_to` (`%{price}`), `examples_heading`,
  `read_heading`, `read_shops`, `read_abroad`, `good_price`, `scanner`
  (`%{link}`), `scanner_link`, `where` (`%{link}`) and `where_link`, and,
  optionally, `cards_line` (`%{cards}`, `%{priciest}`) with `priciest_link`
  for the line out to the card list and the dearest-cards article, and the
  example tiles' `delivery_included`, `delivery_separate` and
  `basis_domestic`.

  A card's reference counts delivery only where a shop at home competes with
  the shops abroad (`Cards.Guide.for_card/2`), so `read_shops`, `read_abroad`
  and `good_price` must say which comparison they mean: the good limit is a
  price at least 5% below the bare Cardmarket price, whatever the page shows
  with delivery.
  """
  @spec card_value(value_rows(), map()) :: [TcgCheapWeb.Article.block()]
  def card_value(%{basis: :cardmarket} = rows, text) do
    [
      {:lead, text.lead_cardmarket},
      {:p, fill(text.cards_trends, %{"cards" => cards_link(rows.cards_path, text)})}
    ] ++ where_section(rows.where_to_buy_path, text)
  end

  def card_value(%{spread: nil} = rows, text) do
    [
      {:lead, text.lead_empty},
      {:p, fill(text.cards_prices, %{"cards" => cards_link(rows.cards_path, text)})}
    ] ++ where_section(rows.where_to_buy_path, text)
  end

  def card_value(rows, text) do
    [
      {:lead, text.lead}
    ] ++
      chips_block(value_chips(rows.spread, rows.basis, text)) ++
      read_section(rows, text) ++
      examples_section(rows.cards, text) ++
      prices_section(rows, text) ++
      lists_section(rows, text)
  end

  # The page's own way out to the card list and to the dearest-cards article,
  # in the same shape as the empty page's line. A region supplies the sentence
  # (`cards_line`, with `%{cards}` and `%{priciest}`) and the article's label
  # (`priciest_link`), or neither and the line is not shown.
  defp lists_section(rows, text) do
    case Map.get(text, :cards_line) do
      nil ->
        []

      line ->
        [
          {:p,
           fill(line, %{
             "cards" => ArticleText.link(text.cards_link, rows.cards_path),
             "priciest" => priciest_link(rows.priciest_path, text)
           })}
        ]
    end
  end

  defp priciest_link(nil, text), do: text.priciest_link
  defp priciest_link(path, text), do: ArticleText.link(text.priciest_link, path)

  defp value_chips(spread, basis, text) do
    [
      %{
        label: text.median,
        value: Format.price(spread.median),
        caption: fill(text.median_caption, %{"cards" => Format.cards_of(spread.count)}),
        detail: where(basis, text)
      },
      %{
        label: text.ninetieth,
        value: Format.price(spread.ninetieth),
        caption: text.ninetieth_caption,
        detail: nil
      },
      %{
        label: text.dearest_max,
        value: Format.price(spread.max),
        caption: text.max_caption,
        detail: over_detail(spread, text)
      },
      %{
        label: text.count,
        value: Format.number(spread.count),
        caption: text.count_caption,
        detail: nil
      }
    ]
  end

  defp over_detail(%{over_count: 0}, _text), do: nil

  defp over_detail(spread, text) do
    fill(text.over_detail, %{
      "cards" => Format.cards(spread.over_count),
      "price" => Format.whole_price(spread.over)
    })
  end

  defp prices_section(%{spread: %{bins: []}}, _text), do: []

  defp prices_section(%{spread: spread} = rows, text) do
    tallest = spread.bins |> Enum.map(& &1.count) |> Enum.max(fn -> 1 end) |> max(1)

    bars =
      Enum.map(spread.bins, fn bin ->
        %{
          label: band_label(bin, text),
          value: if(bin.count > 0, do: Format.cards(bin.count)),
          share: bin.count / tallest
        }
      end)

    [
      {:h2, text.prices_heading},
      {:p,
       fill(text.prices_basis, %{
         "count" => Format.number(spread.count),
         "where" => where(rows.basis, text)
       })},
      {:bars, bars},
      {:p,
       gettext(
         "Liczby na wykresie to karty, każda w najniższej cenie sklepu. Filtr listy kart liczy trend Cardmarket, więc pokaże inne liczby."
       )}
    ]
  end

  defp band_label(%{from: from, to: nil}, text),
    do: fill(text.band_from, %{"price" => Format.band_price(from)})

  defp band_label(%{from: from, to: to}, text) do
    if Decimal.eq?(from, 0),
      do: fill(text.band_to, %{"price" => Format.band_price(to)}),
      else: Format.band_range(from, to)
  end

  defp where(:shops, text), do: text.where_shops
  defp where(_abroad, text), do: text.where_abroad

  defp examples_section([], _text), do: []
  defp examples_section([_one], _text), do: []

  defp examples_section(cards, text) do
    [{:h2, text.examples_heading}, {:cards, card_tiles(cards, text)}]
  end

  defp read_section(rows, text) do
    [
      {:h2, text.read_heading},
      {:p, if(rows.basis == :shops, do: text.read_shops, else: text.read_abroad)},
      {:note, text.good_price <> scanner_sentence(rows.scanner_path, text)}
    ]
  end

  defp scanner_sentence(nil, _text), do: ""

  defp scanner_sentence(path, text) do
    " " <> fill(text.scanner, %{"link" => ArticleText.link(text.scanner_link, path)})
  end

  defp where_section(nil, _text), do: []

  defp where_section(path, text) do
    [{:p, fill(text.where, %{"link" => ArticleText.link(text.where_link, path)})}]
  end

  @doc """
  The where-to-buy page: the shops with stock, the products a reader came to
  buy, the home shops in order of stock, the single-card shops, and the shops
  abroad that deliver to the market.

  Text keys: `lead` (`%{stocked}`, `%{domestic}`, `%{product}`,
  `%{price}`, `%{shop}`, `%{basis}`), `lead_none` (`%{shops}`),
  `stocked`, `stocked_caption`, `stocked_value` (`%{stocked}`,
  `%{domestic}`), `largest` (`%{names}`, the home shops with the most
  stock, three at most), `cheapest_label`,
  `delivery_label`, `delivery_caption`, `free_label`, `free_caption`
  (both are the lowest figures among the domestic shops with stock, sealed or
  single cards, and the captions say so),
  `shops_heading`, `shops_empty_heading`, `shops_empty`, `shops_basis`
  (`%{shops}`), `singles_heading`, `singles_none`, `singles_one`
  (`%{name}`), `singles_many` (`%{names}`), `abroad_heading`,
  `abroad_none` (`%{count}`), `abroad_basis` (`%{count}`),
  `abroad_unpriced` (`%{count}`), `basis_domestic`,
  `in_stock` (`%{count}`, the distinct products a shop has in stock, not its
  offers), `free_from` (`%{price}`), `delivery_from` (`%{price}`) and
  optional `basis_abroad`.

  The singles figures count domestic shops only, so `singles_none` must not
  promise singles from shops abroad. `abroad` counts the shops abroad whose
  delivery price to the market is known, the same count the buying-abroad page
  prints; `abroad_total` counts every shop abroad that ships here and
  `abroad_unpriced` the difference, so `abroad_basis` and `abroad_unpriced`
  never claim one list twice.
  """
  @spec where_to_buy(buy_rows(), map()) :: [TcgCheapWeb.Article.block()]
  def where_to_buy(rows, text) do
    [{:lead, buy_lead(rows, text)}] ++
      chips_block(buy_chips(rows, text)) ++
      products_block(rows.products, text) ++
      shops_section(rows, text) ++
      singles_section(rows, text) ++
      abroad_section(rows, text)
  end

  @doc """
  The releases page: the next set's day and its cheapest pre-order, one tile
  row per coming set (nearest first), then the last releases.

  Text keys: lead_booster (set, day, days, price, basis), lead_other (the
  same with product, for the cheapest pre-order of another kind),
  lead_no_preorder (set, day, days), lead_last (set, day) and lead_none,
  day_label, cheapest_label, cheapest_other_label, shops_label,
  set_heading (set, day), recent_heading, set_column, day_column,
  booster_column, recent_booster (price, basis), recent_none,
  basis_domestic and optional basis_abroad, and note. Placeholders are
  written %{name} in the templates.

  The days figure is the site's own days-until wording (today, tomorrow, or
  in N days in the region's language), so a release day today reads as today,
  not as in zero days. A coming set without pre-orders keeps its heading out
  of the page with its empty tiles; its lead still names it.
  """
  @spec releases(releases_rows(), map()) :: [TcgCheapWeb.Article.block()]
  def releases(rows, text) do
    [{:lead, releases_lead(rows, text)}] ++
      chips_block(releases_chips(rows, text)) ++
      upcoming_sections(rows.upcoming, text) ++
      recent_section(rows.recent, text) ++
      [{:note, text.note}]
  end

  # Nothing coming: the lead names the last released set, when there is one.
  defp releases_lead(%{next: nil, recent: [%{name: name, released_on: day} | _]}, text) do
    fill(text.lead_last, %{"set" => name, "day" => Format.date(day)})
  end

  defp releases_lead(%{next: nil}, text), do: text.lead_none

  defp releases_lead(%{next: next} = rows, text) do
    values = %{
      "set" => next.name,
      "day" => Format.date(next.released_on),
      "days" => Format.days_until(Date.diff(next.released_on, rows.today))
    }

    case lead_tile(next) do
      nil ->
        fill(text.lead_no_preorder, values)

      tile ->
        template = if(tile.kind == :booster, do: text.lead_booster, else: text.lead_other)

        fill(
          template,
          Map.merge(values, %{
            "product" => tile.name,
            "price" => Format.price(tile.price),
            "basis" => basis_note(tile, text)
          })
        )
    end
  end

  # The tile the lead and the cheapest chip quote: the cheapest booster on
  # pre-order, else the cheapest product of any other kind.
  defp lead_tile(set) do
    Enum.find(set.tiles, &(&1.kind == :booster)) ||
      Enum.min_by(set.tiles, & &1.price, Decimal, fn -> nil end)
  end

  defp releases_chips(%{next: nil}, _text), do: []

  defp releases_chips(%{} = rows, text) do
    next = rows.next

    [
      %{
        label: text.day_label,
        value: Format.date(next.released_on),
        caption: next.name,
        detail: Format.days_until(Date.diff(next.released_on, rows.today))
      },
      cheapest_preorder_chip(next, text),
      shops_chip(next, text)
    ]
  end

  defp cheapest_preorder_chip(next, text) do
    case lead_tile(next) do
      nil ->
        nil

      tile ->
        label =
          if(tile.kind == :booster, do: text.cheapest_label, else: text.cheapest_other_label)

        %{
          label: label,
          value: Format.price(tile.price),
          caption: next.name,
          detail: basis_note(tile, text)
        }
    end
  end

  # Without a tile the lead says there is no pre-order, which a count of shops
  # selling something else of the set would contradict.
  defp shops_chip(%{tiles: []}, _text), do: nil

  defp shops_chip(next, text) do
    %{
      label: text.shops_label,
      value: shops_count(next.preorder_shops),
      caption: nil,
      detail: nil
    }
  end

  # The count with its noun in the nominative, for a chip's value: the
  # genitive helper (Format.shops/1) belongs inside a sentence that governs
  # it, and a chip stands alone.
  defp shops_count(count),
    do: ngettext("%{number} sklep", "%{number} sklepy", count, number: Format.number(count))

  defp upcoming_sections(sets, text) do
    Enum.flat_map(sets, fn set ->
      case set.tiles do
        [] ->
          []

        tiles ->
          [
            {:h2,
             fill(text.set_heading, %{"set" => set.name, "day" => Format.date(set.released_on)})}
            | products_block(tiles, text)
          ]
      end
    end)
  end

  defp recent_section([], _text), do: []

  defp recent_section(recent, text) do
    rows =
      Enum.map(recent, fn set ->
        [
          linked(set.name, set.path),
          Format.date(set.released_on),
          recent_booster(set.booster, text)
        ]
      end)

    [
      {:h2, text.recent_heading},
      {:table, [text.set_column, text.day_column, text.booster_column], rows, :prose}
    ]
  end

  defp recent_booster(nil, text), do: text.recent_none

  defp recent_booster(offer, text) do
    fill(text.recent_booster, %{
      "price" => Format.price(offer.price),
      "basis" => basis_note(offer, text)
    })
  end

  defp buy_lead(%{cheapest: nil} = rows, text) do
    fill(text.lead_none, %{"shops" => Format.number(rows.domestic)})
  end

  defp buy_lead(%{cheapest: offer} = rows, text) do
    fill(text.lead, %{
      "stocked" => Format.number(rows.stocked),
      "domestic" => Format.number(rows.domestic),
      "product" => offer.product,
      "price" => Format.price(offer.price),
      "shop" => Shops.name(offer.shop),
      "basis" => basis_note(offer, text)
    })
  end

  defp buy_chips(rows, text) do
    [
      stock_chip(rows, text),
      buy_cheapest_chip(rows.cheapest, text),
      %{
        label: text.delivery_label,
        value: price_chip(rows.delivery_from),
        caption: text.delivery_caption,
        detail: nil
      },
      %{
        label: text.free_label,
        value: price_chip(rows.free_from),
        caption: text.free_caption,
        detail: nil
      }
    ]
    |> Enum.reject(&is_nil/1)
  end

  # No shop of the market at all: "0 of 0 shops" is not a figure to show.
  defp stock_chip(%{domestic: 0}, _text), do: nil

  # Shops exist but none is stocked: the lead already says no shop has stock,
  # and "0 of 7" is not a figure a buyer acts on.
  defp stock_chip(%{stocked: 0}, _text), do: nil

  defp stock_chip(rows, text) do
    %{
      label: text.stocked,
      value:
        fill(text.stocked_value, %{
          "stocked" => Format.number(rows.stocked),
          "domestic" => Format.number(rows.domestic)
        }),
      caption: text.stocked_caption,
      detail: largest_detail(rows.largest, text)
    }
  end

  # The where-to-buy answer's cheapest booster: its label stays plain text, the
  # product's page is the tiles above it.
  defp buy_cheapest_chip(nil, _text), do: nil

  defp buy_cheapest_chip(offer, text) do
    %{
      label: text.cheapest_label,
      value: Format.price(offer.price),
      caption: offer.set,
      detail: basis_note(offer, text)
    }
  end

  defp largest_detail([], _text), do: nil

  defp largest_detail(names, text) do
    fill(text.largest, %{"names" => Enum.join(names, text.names_separator)})
  end

  defp price_chip(nil), do: nil
  defp price_chip(%Decimal{} = price), do: Format.price(price)

  defp shops_section(%{shops: []}, text) do
    [{:h2, text.shops_empty_heading}, {:p, text.shops_empty}]
  end

  defp shops_section(rows, text) do
    [
      {:h2, text.shops_heading},
      {:p, fill(text.shops_basis, %{"shops" => Format.shops(length(rows.shops))})},
      {:shops, Enum.map(rows.shops, &shop_row(&1, text)), %{more: text[:shops_more]}}
    ]
  end

  defp shop_row(row, text) do
    %{
      key: row.key,
      name: row.name,
      url: row.url,
      note: stock_note(row, text),
      delivery: delivery_price(row, text),
      delivery_known?: row.delivery_from != nil
    }
  end

  defp stock_note(row, text) do
    stock = fill(text.in_stock, %{"count" => Format.number(row.in_stock)})

    case row.free_from do
      nil -> stock
      %Decimal{} = free -> stock <> fill(text.free_from, %{"price" => Format.price(free)})
    end
  end

  # A shop that publishes no delivery rate leaves the price column empty, which
  # reads as a broken tile: the region's wording says the rate is not published
  # (PRODUCT.md: a missing figure is shown as missing). Only a text without that
  # wording keeps the column empty.
  @doc """
  A shop row's delivery column: the rate in the region's wording, and the
  region's word for a rate that is not published when the shop has none.
  Shared with articles that draw their own shop rows, so one rule covers
  every shelf.

  The text carries delivery_from (a template with %{price}) and
  delivery_unknown.
  """
  @spec delivery_price(map(), map()) :: String.t() | nil
  def delivery_price(%{delivery_from: nil}, text), do: Map.get(text, :delivery_unknown)

  def delivery_price(%{delivery_from: %Decimal{} = price}, text) do
    fill(text.delivery_from, %{"price" => Format.price(price)})
  end

  defp singles_section(%{singles_count: 0}, text) do
    [{:h2, text.singles_heading}, {:p, text.singles_none}]
  end

  defp singles_section(%{singles_names: [name]}, text) do
    [{:h2, text.singles_heading}, {:p, fill(text.singles_one, %{"name" => name})}]
  end

  defp singles_section(%{singles_names: names}, text) do
    [
      {:h2, text.singles_heading},
      {:p, fill(text.singles_many, %{"names" => Enum.join(names, ", ")})}
    ]
  end

  defp abroad_section(%{abroad_total: 0}, _text), do: []

  defp abroad_section(%{abroad_shops: []} = rows, text) do
    [
      {:h2, text.abroad_heading},
      {:p, fill(text.abroad_none, %{"count" => Format.number(rows.abroad_total)})}
    ]
  end

  defp abroad_section(rows, text) do
    [
      {:h2, text.abroad_heading},
      {:p, abroad_basis(rows, text)},
      {:shops,
       Enum.map(rows.abroad_shops, fn row ->
         %{
           key: row.key,
           name: row.name,
           url: row.url,
           note: abroad_shop_note(row),
           delivery: row.delivery && Format.price(row.delivery)
         }
       end), %{more: text[:shops_more]}}
    ]
  end

  defp abroad_basis(rows, text) do
    basis = fill(text.abroad_basis, %{"count" => Format.number(rows.abroad)})

    case rows.unpriced_abroad do
      0 -> basis
      count -> basis <> " " <> fill(text.abroad_unpriced, %{"count" => Format.number(count)})
    end
  end

  @doc """
  The buying-abroad page: the customs answer as the lead, the delivery figures
  as chips, the products a reader orders from abroad at their delivered prices,
  the shops abroad with the cheapest deliveries, the customs paragraphs, the
  dated note and the sources.

  Text keys: `lead`, `heading`, `basis` (`%{count}`) and `unpriced`
  (`%{count}`), `cheapest_label`, `shops_label`, `shops_caption`,
  `free_label`, `free_caption`, `stock_label`, `stock_caption`,
  `customs_heading`, `customs` (a list of paragraphs), and optional
  `note`, `sources_heading` with `sources` (a list of `{label, url}`),
  `basis_abroad` and `none` (`%{count}`) for a market whose shops abroad
  publish no delivery price today.
  """
  @spec delivery_abroad(delivery_rows(), map()) :: [TcgCheapWeb.Article.block()]
  def delivery_abroad(%{cheapest: nil} = rows, text) do
    [
      {:lead, text.lead},
      {:h2, text.heading},
      {:p, fill(text.none, %{"count" => Format.number(rows.count)})}
    ] ++
      customs_section(text) ++ note_section(text) ++ sources_section(text)
  end

  def delivery_abroad(rows, text) do
    [{:lead, text.lead}] ++
      chips_block(delivery_chips(rows, text)) ++
      products_block(rows.products, text) ++
      deliveries_section(rows, text) ++
      customs_section(text) ++ note_section(text) ++ sources_section(text)
  end

  # The shops abroad and their delivery prices, the way the where-to-buy page
  # lists them: the count, then one row a shop; the chip over them names how
  # many publish no delivery price.
  defp deliveries_section(rows, text) do
    [
      {:h2, text.heading},
      {:p, delivery_basis(rows, text)},
      {:shops, Enum.map(rows.shops, &delivery_shop_row/1), %{more: text[:shops_more]}}
    ]
  end

  defp delivery_basis(rows, text),
    do: fill(text.basis, %{"count" => Format.number(rows.count)})

  defp delivery_shop_row(row) do
    %{
      key: row.key,
      name: row.name,
      url: row.url,
      note: abroad_shop_note(row),
      delivery: Format.price(row.delivery)
    }
  end

  # Where a shop abroad ships from, whether it is read for single cards alone,
  # and whether its price holds the import VAT and duty.
  defp abroad_shop_note(row) do
    [
      delivered_from(row.country),
      row.singles_only? && String.downcase(gettext("Tylko karty")),
      ShopsText.import_note(row.key)
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" · ")
  end

  defp delivered_from(country), do: Countries.fetch!(country).shipped_from()

  defp delivery_chips(rows, text) do
    [
      delivery_cheapest_chip(rows.cheapest, text),
      %{
        label: text.shops_label,
        value: Format.number(rows.count),
        caption: text.shops_caption,
        detail: unpriced_detail(rows, text)
      },
      %{
        label: text.free_label,
        value: price_chip(rows.free_from),
        caption: text.free_caption,
        detail: nil
      },
      delivery_stock_chip(rows, text)
    ]
  end

  defp delivery_cheapest_chip(nil, _text), do: nil

  defp delivery_cheapest_chip(row, text) do
    %{
      label: text.cheapest_label,
      value: Format.price(row.delivery),
      caption: row.name,
      detail: delivered_from(row.country)
    }
  end

  defp unpriced_detail(%{unpriced: 0}, _text), do: nil

  defp unpriced_detail(rows, text) do
    fill(text.unpriced, %{"count" => Format.number(rows.unpriced)})
  end

  defp delivery_stock_chip(%{stock: 0}, _text), do: nil

  defp delivery_stock_chip(rows, text) do
    %{
      label: text.stock_label,
      value: Format.number(rows.stock),
      caption: text.stock_caption,
      detail: nil
    }
  end

  defp customs_section(text),
    do: [{:h2, text.customs_heading} | Enum.map(text.customs, &{:p, &1})]

  defp note_section(text) do
    case Map.get(text, :note) do
      nil -> []
      note -> [{:note, note}]
    end
  end

  # A page's sources: one list for every claim it repeats from elsewhere, at
  # its end. A section that brings a third-party fact passes its sources with
  # it, so the page keeps a single sources block.
  defp sources_section(text) do
    case Map.get(text, :sources) do
      sources when is_list(sources) and sources != [] ->
        [{:h2, text.sources_heading}, {:sources, sources}]

      _none ->
        []
    end
  end

  # The packaging tiles: the photo, the name, the price and the shop with the
  # price's basis.
  defp products_block([], _text), do: []

  defp products_block(products, text) do
    [
      {:products,
       Enum.map(products, fn row ->
         Map.merge(row.photo, %{
           name: row.name,
           price: Format.price(row.price),
           note: basis_note(row, text),
           path: row.path
         })
       end)}
    ]
  end

  defp chips_block(chips) do
    chips =
      chips
      |> Enum.reject(&blank_chip?/1)
      |> Enum.map(fn chip ->
        chip
        |> Map.put(:detail, blank(chip[:detail]))
        |> Map.drop([:zero])
      end)

    if chips == [], do: [], else: [{:chips, chips}]
  end

  # A chip with no figure says nothing: its label and caption without a value
  # read as a broken tile, and the ruled grid would show it as a gap. A zero
  # figure is no figure either — the lead or the note already carries the empty
  # result — unless the layout means the zero as its answer and marks the chip
  # with `zero: :answer`.
  defp blank_chip?(chip) do
    is_nil(chip) or chip[:value] in [nil, ""] or (zero?(chip) and chip[:zero] != :answer)
  end

  defp zero?(%{value: value}), do: value in [0, "0"]

  defp blank(value) when value in [nil, ""], do: nil
  defp blank(value), do: value

  # The card tiles: the picture, name, its identity facets, the card's
  # Cardmarket trend as its one price, and the cheapest shop offer under it
  # with its shop and basis. A card with no trend beside tiles that print one
  # names the gap rather than leaving the price out, which would read as a
  # cheaper card (PRODUCT.md: show missing data as missing).
  defp card_tiles(cards, text) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: card_price(row, text),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: card_note(row, text),
        path: row.path,
        image: row.image,
        photo_missing: Map.get(text, :photo_missing)
      }
    end)
  end

  # A tile whose price is the shop's offer names that shop and the offer's
  # basis, as the offer line would, without printing the price twice. A tile
  # priced by the trend alone says so in the page's language instead of
  # leaving the line empty (PRODUCT.md: show missing as missing).
  defp card_note(%{price_from: :offer} = row, text) do
    [row.shop_name, basis_phrase(row, text)]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join(" · ")
    |> blank()
  end

  defp card_note(row, text), do: offer_line(row, text) || Map.get(text, :no_offer)

  defp card_price(%{price: nil}, text), do: Map.get(text, :market_unknown)
  defp card_price(%{price: price}, _text), do: Format.price(price)

  @doc """
  A card's cheapest shop offer as one line: the shop, the offer's price and
  the offer's basis. A language that names a shop abroad's delivery passes
  `delivery_included` or `delivery_separate`, and one that names the
  domestic basis passes `basis_domestic`; a text map without them keeps the
  plain shop name. A row with no shop offer has no line.
  """
  @spec offer_line(card_row(), map()) :: String.t() | nil
  def offer_line(row, text) do
    case row[:offer_price] do
      %Decimal{} = price ->
        [row.shop_name, Format.price(price), basis_phrase(row, text)]
        |> Enum.reject(&(&1 in [nil, ""]))
        |> Enum.join(" · ")
        |> blank()

      _no_offer ->
        nil
    end
  end

  defp basis_phrase(row, text) do
    case row[:delivery] do
      :included -> Map.get(text, :delivery_included)
      :free -> gettext("darmowa dostawa")
      :separate -> Map.get(text, :delivery_separate)
      _none -> domestic_phrase(row, text)
    end
  end

  defp domestic_phrase(%{basis: :domestic}, text), do: Map.get(text, :basis_domestic)
  defp domestic_phrase(_row, _text), do: nil

  # A shop and the price's basis: at home the item price without delivery, or
  # with free delivery where the price alone reaches it, as the product's page
  # says; a shop abroad the price with delivery to the market. A row that carries no
  # shop at all (the bars' earlier shape) has no basis to name.
  defp basis_note(row, _text) when not is_map_key(row, :shop), do: nil

  defp basis_note(%{shop: nil}, text), do: text.basis_domestic

  defp basis_note(%{shop: shop, basis: :abroad}, text) do
    shop_with(shop, abroad_phrase(shop, text))
  end

  defp basis_note(%{shop: shop} = offer, text) do
    phrase =
      if OfferComponents.free_delivery?(offer),
        do: OfferComponents.bare_price_note(offer),
        else: text.basis_domestic

    shop_with(shop, phrase)
  end

  @typedoc """
  The drawing of a converted article's home-page cover: the first visual the
  layout itself shows.
  """
  @type cover :: %{picture: String.t()} | %{schematic: map()}

  @cover_layouts [:expensive_cards, :card_value, :where_to_buy, :buying_abroad]

  @doc """
  The cover a layout gives its article, drawn from the layout's own first
  visual: the first card's picture for `expensive_cards/2` and `card_value/2`,
  and the first product tile's photo for `where_to_buy/2` and
  `delivery_abroad/2` - or, when no product carries a picture, a drawing of a
  parcel. Never a shop's logo: a cover shows a product or a drawing. It is keyed
  by the article's topic, which is `:buying_abroad` for the page on
  `delivery_abroad/2`. `nil` where the layout has nothing to draw
  (`booster_prices/2`, and every topic without a layout: the article writes its
  own `cover/1` there).

  The home page reads it through `TcgCheapWeb.Article.cover/2`; an article on a
  layout needs no cover callback of its own.
  """
  @spec cover(atom(), map()) :: cover() | nil
  def cover(:expensive_cards, %{rows: %{cards: cards}}), do: card_cover(cards)

  # A market whose singles come only from shops abroad has no example cards to
  # show; the spread's bars are then the page's own first visual, with its
  # bands' own edges as the axis ends.
  def cover(:card_value, %{rows: rows}) do
    card_cover(rows.cards) || spread_cover(rows.spread)
  end

  def cover(:where_to_buy, %{rows: rows}) do
    case product_picture(rows.products) do
      nil -> parcel_cover()
      picture -> %{picture: picture}
    end
  end

  def cover(:buying_abroad, %{rows: rows}) do
    case product_picture(rows.products) do
      nil -> parcel_cover()
      picture -> %{picture: picture}
    end
  end

  def cover(_topic, _data), do: nil

  @doc "Whether the topic's layout gives its articles a cover of their own."
  @spec coverable?(atom()) :: boolean()
  def coverable?(topic), do: topic in @cover_layouts

  # The spread's bins as the home cover's bars: a bar's height is the square
  # root of its share, so the dear tail stays visible, and the bin holding the
  # dearest card is the one lit. Shared with the built-in Polish cover.
  @spec spread_bars(spread()) :: [%{height: non_neg_integer(), dearest?: boolean()}]
  def spread_bars(%{bins: bins, max: max}) do
    top = bins |> Enum.map(& &1.count) |> Enum.max(fn -> 0 end)

    for bin <- bins do
      %{
        height: if(top > 0, do: round(:math.sqrt(bin.count / top) * 100), else: 0),
        dearest?: not Decimal.lt?(max, bin.from) and (is_nil(bin.to) or Decimal.lt?(max, bin.to))
      }
    end
  end

  defp spread_cover(nil), do: nil

  # The axis ends come from the bands the spread counted, so a region cover
  # does not carry the Polish cover's 0 to 1000. The last band ends where it
  # ends: a closed band prints its upper edge without a plus, only an open one
  # prints its lower edge with one.
  defp spread_cover(%{bins: bins} = spread) when bins != [] do
    last = List.last(bins)

    %{
      spread: spread,
      bars: spread_bars(spread),
      axis_from: hd(bins).from,
      axis_to: last.to || last.from,
      axis_to_open?: is_nil(last.to)
    }
  end

  defp spread_cover(spread), do: %{spread: spread, bars: spread_bars(spread)}

  # The first card of the layout's own tiles that carries a picture.
  defp card_cover([%{image: image} | _rest]) when is_binary(image), do: %{picture: image}
  defp card_cover([_card_without_picture | rest]), do: card_cover(rest)
  defp card_cover(_no_cards), do: nil

  defp product_picture([%{photo: %{image: image}} | _rest]) when is_binary(image), do: image
  defp product_picture([_product_without_photo | rest]), do: product_picture(rest)
  defp product_picture(_no_products), do: nil

  # A shop or delivery page whose products carry no photo: a parcel drawing,
  # never a shop's logo.
  defp parcel_cover do
    %{schematic: %{kind: :parcel, description: ""}}
  end

  defp shop_with(shop, phrase) when phrase in [nil, ""], do: Shops.name(shop)
  defp shop_with(shop, phrase), do: Shops.name(shop) <> " · " <> phrase

  # A shop abroad's basis phrase: the region's own wording when it gives one,
  # else the shop's country as the guide words a delivery ("from Germany,
  # delivery included").
  defp abroad_phrase(shop, text) do
    Map.get(text, :basis_abroad) || country_phrase(shop)
  end

  defp country_phrase(shop) do
    case Shops.fetch(shop) do
      {:ok, %{country: country}} -> Countries.fetch!(country).delivered_from()
      :error -> nil
    end
  end

  defp share(_price, nil), do: nil
  defp share(price, dearest), do: Decimal.to_float(Decimal.div(price, dearest))

  defp linked(label, nil), do: label
  defp linked(label, path), do: ArticleText.link(label, path)

  # A region's sentence with its data: every %{name} replaced by its value.
  # A text that names a key the layout does not pass is a programming error
  # and raises, rather than print the placeholder to a reader.
  defp fill(template, values) do
    Regex.replace(~r/%\{(\w+)\}/, template, fn _, key -> Map.fetch!(values, key) end)
  end
end
