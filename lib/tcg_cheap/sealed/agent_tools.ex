defmodule TcgCheap.Sealed.AgentTools do
  @moduledoc """
  Actions behind the MCP tools for AI agents (see the `tools` of
  `TcgCheap.Sealed`): shop status, offer lists, product detail, match
  explanations, manual decisions, product barcodes, contents and photos,
  expansion logos, REBEL suggested prices, stored price history and its repair,
  fetch, import and card copy jobs. They do what the admin buying-guide desk
  (`TcgCheapWeb.Admin.BuyingGuideLive`) does, except that stored price history
  is repaired only here, and store nothing themselves.
  """

  use Ash.Resource,
    otp_app: :tcg_cheap,
    domain: TcgCheap.Sealed,
    extensions: [AshJsonApi.Resource]

  alias TcgCheap.Sealed.AgentTools.{
    Decide,
    Enqueue,
    ExplainMatch,
    OfferList,
    PriceHistory,
    ProductDetail,
    SetContents,
    SetEans,
    SetExpansionLogo,
    SetPhoto,
    ShopStatus,
    SuggestedPrices
  }

  alias TcgCheap.Sealed.{Market, Plausibility, Shops}

  @shops Enum.join(Shops.keys(), ", ")
  @markets Market.all() |> Enum.map_join(", ", & &1.code)
  @current "An offer is current while it was in its shop's latest fetch and that fetch is at most 3 days old."
  @recomputes "Manual decisions are never overwritten by automatic matching. Prices, availability and today's daily prices are recomputed in the same transaction, which can take a few seconds."
  @held_below_percent Plausibility.min_ratio()
                      |> Decimal.mult(100)
                      |> Decimal.normalize()
                      |> Decimal.to_integer()

  @held_below_trend_percent Plausibility.trend_min_ratio()
                            |> Decimal.mult(100)
                            |> Decimal.normalize()
                            |> Decimal.to_integer()

  json_api do
    type "sealed_agent_tool"
  end

  actions do
    action :shop_status, {:array, :map} do
      description """
      Per configured shop: `last_fetch` (UTC time of the latest successful fetch, null if never),
      `seen` (offers in that fetch), `matched` (of those, assigned to a catalogue product) and
      `matched_in_stock` (current matched offers in stock). #{@current} Start here to see whether
      fetching works and how well each shop matches. Singles have independent singles_seen,
      singles_matched, singles_matched_in_stock and singles_last_fetch fields.
      """

      run ShopStatus
    end

    action :unmatched_offers, :map do
      description """
      Current offers matched to no catalogue product and without a manual decision, sorted by shop
      and title; held offers are listed by list_held_offers instead. Each offer has `matcher`: `unmatched` (no product name fits the title),
      `ambiguous` (two equally specific products fit) or `excluded` with the `reason`
      (preorder, bundle of many, damaged, accessory, …; excluded offers are only listed with
      `include_excluded`). `matched` there means the catalogue changed since the last fetch and
      the next recomputation will match it. Returns `total`, `excluded_total`, `limit`, `offset`
      and `offers`. Use explain_match to see why a title does not match, then assign_offer or
      exclude_offer. #{@current}
      """

      argument :shop, :string, description: "Only offers of this shop key (#{@shops})."

      argument :title, :string,
        description: "Only offers whose title contains this text (case and accents ignored)."

      argument :include_excluded, :boolean,
        default: false,
        description:
          "Also list offers whose titles the matcher excludes outright (false by default)."

      argument :limit, :integer,
        default: 50,
        constraints: [min: 1, max: 200],
        description: "Page size, 50 by default."

      argument :offset, :integer,
        default: 0,
        constraints: [min: 0],
        description: "Offers to skip, for the next page."

      run {OfferList, list: :unmatched}
    end

    action :matched_offers, :map do
      description """
      Current offers matched to a catalogue product automatically (manual decisions are listed by
      list_manual_decisions), sorted by shop and title, each with its `product`. Use it to audit
      automatic matches; a wrong one is fixed with assign_offer (right product) or exclude_offer
      (never match). Returns `total`, `limit`, `offset` and `offers`. #{@current}
      """

      argument :shop, :string, description: "Only offers of this shop key (#{@shops})."

      argument :title, :string,
        description: "Only offers whose title contains this text (case and accents ignored)."

      argument :product_id, :uuid, description: "Only offers matched to this product."

      argument :limit, :integer,
        default: 50,
        constraints: [min: 1, max: 200],
        description: "Page size, 50 by default."

      argument :offset, :integer,
        default: 0,
        constraints: [min: 0],
        description: "Offers to skip, for the next page."

      run {OfferList, list: :matched}
    end

    action :held_offers, :map do
      description """
      Current offers automatic matching assigned to a product but held out of every price: in
      stock under #{@held_below_percent}% of `reference_price`, the median of the
      lowest in-stock prices of the other shops of its country (in PLN without delivery, at least
      3 other shops), or, when fewer shops have it, under #{@held_below_trend_percent}% of the
      product's Cardmarket trend in PLN without delivery; `reference_source` says which one
      (`shops` or `cardmarket`, null when neither could judge the offer). The trend can only
      hold an offer: a held one is shown again only when its country's shops judge it
      plausible, so an offer listed here with `cardmarket` waits for an administrator or for
      more shops of its country to sell it. Such
      an offer is usually another edition (Chinese, Japanese, Korean) or another product, which
      the shop's photo (`image_url`) and page often show when the title does not. Each has its
      `held_product`. Check the page and photo, then assign_offer when it is that product (the
      offer counts again) or exclude_offer, or assign_offer to the right product. Undecided, it
      stays held until its price is plausible again. Sorted by shop and title; returns `total`,
      `limit`, `offset` and `offers`. #{@current}
      """

      argument :shop, :string, description: "Only offers of this shop key (#{@shops})."

      argument :title, :string,
        description: "Only offers whose title contains this text (case and accents ignored)."

      argument :product_id, :uuid, description: "Only offers held from this product."

      argument :limit, :integer,
        default: 50,
        constraints: [min: 1, max: 200],
        description: "Page size, 50 by default."

      argument :offset, :integer,
        default: 0,
        constraints: [min: 0],
        description: "Offers to skip, for the next page."

      run {OfferList, list: :held}
    end

    action :manual_decisions, :map do
      description """
      Every offer with a manual decision, current or not, sorted by shop and title: assigned to a
      `product`, or kept unmatched for good when `product` is null. `current` says whether the
      offer is still listed by its shop. Undo a decision with clear_manual_decision. Returns
      `total`, `limit`, `offset` and `offers`.
      """

      argument :shop, :string, description: "Only offers of this shop key (#{@shops})."

      argument :title, :string,
        description: "Only offers whose title contains this text (case and accents ignored)."

      argument :product_id, :uuid, description: "Only offers assigned to this product."

      argument :limit, :integer,
        default: 50,
        constraints: [min: 1, max: 200],
        description: "Page size, 50 by default."

      argument :offset, :integer,
        default: 0,
        constraints: [min: 0],
        description: "Offers to skip, for the next page."

      run {OfferList, list: :manual}
    end

    action :product, :map do
      description """
      One catalogue product by `slug` or `id`: its catalogue data, the public verdict on today's
      market (`status` good/normal/expensive against the median of each in-stock shop's lowest
      item price (the product alone, without delivery; with delivery when the cheapest
      offer is a shop abroad's, then `typical_with_delivery` is true, a shop at home that publishes
      no delivery price is left out, and never good while `delivery_over_item`
      is true, i.e. delivery costs more than the product; `typical_shops` says how many shops it is
      of; the cheapest offer, rated against the
      limits, counts a shop abroad with delivery), cardmarket (compared with the Cardmarket
      trend with shipping when `typical_shops` is under 3 and that price is known;
      `typical_source` is then :cardmarket and `cardmarket_delivery_over_item` caps it at
      normal when the parcel costs more than the bare trend), insufficient_data or out_of_stock; cheapest in-stock offer,
      `shop_prices`, typical price and its source, price limits; good also needs the price at most
      95% of the 30-day usual price and of the 30-day median of all days with stock (also without
      those with delivery when it has none), and of
      the Cardmarket trend with shipping when known,
      `good_limits` has each limit), `past`: the same cheapest price against the days of the
      last 30 whose lowest price is of its kind, without delivery or with it (`status`
      low/usual/high, insufficient_data before 7 such days, when they are under half of the days
      with stock or when days whose kind is unknown could change the usual price, or
      out_of_stock; usual price, limits, `days_with_stock` of that kind, last known price),
      `preorder` (true when nothing is in stock and the verdict
      rates the pre-order offers instead; `premiere`, the release day of the product or of its
      expansion when still to come, is when shops ship them), the Cardmarket trend in PLN without and with shipping to
      Poland, every current offer assigned to it, with offer ids, the REBEL `suggested_price`
      matched to it (null when none) and its `contents` (null when unknown).
      """

      argument :slug, :string, description: "The product slug, as in /produkty/{slug}."
      argument :id, :uuid, description: "The product id."

      run ProductDetail
    end

    action :explain_match, :map do
      description """
      Explains how automatic matching decides an offer, given an `offer_id` or a raw `title` (and
      optional `ean`). Returns the `result` (matched/unmatched/ambiguous/excluded) with a
      `summary`, the normalized title, the `tokens` compared with product names, the
      `qualifiers` (kind and language words every matching name must contain) and the closest
      `candidates`, each saying why it does or does not qualify. Rules: every name token must be
      in the title, every title qualifier in the name, at most `max_unexplained` title tokens may
      be absent from the name, the most specific qualifying product wins, a tie goes to the one
      leaving fewer title tokens absent, then to the one saying "ex" as often as the title, and
      otherwise stays unmatched; a title that sets "mega", "ex", "vmax", "vstar" or "gx" beside a Pokémon, as some
      product of its kind does, matches no product naming that Pokémon without it; a capital
      bracketed language code ("[FR]") or a language's own name ("Español") is an edition
      qualifier no product meets; a leading Chinese set code in a name ("CBB3C:") is not a name token, and a title
      may name it without it counting as absent (`set_code_tokens`); nor is "S-Ch" ("Simplified
      Chinese"), but such a product needs a title saying Chinese or naming its set code; a title
      may leave out the "ex" ending a Japanese set's name ("Terastal Festival ex") when the
      product's name holds that set name and no other "ex", and such a product then yields to
      one the title names in full; a product meets some title qualifiers without naming them
      (`met_qualifiers`: its language, "pack" for a single booster, "checklane" for a 1-Pack
      Blister, "slim" for the non-Jumbo product of a set sold in both, "sch" for an S-Ch
      product); a "Checklane" title without "Premium" or a pack count must name the blister's
      Pokémon and no other word; a known EAN (product barcode or manual assignment) wins over the
      title, unless the title matches another product and contradicts the EAN's one: the EAN's
      product does not fit the title's qualifiers or pack count, or the matched product has a word
      the title names and the EAN's product lacks ("Booster pack" with a Booster Box's EAN is the
      booster, "Mega Charizard X ex Tin" with the Mega Clefable ex Tin's EAN is the Charizard
      tin); a title stating no edition gains the Asian edition its photo's file name names
      ("…-chn-booster.png", `photo_editions`); excluded titles never match. It changes nothing.
      """

      argument :offer_id, :uuid, description: "A stored offer to explain."
      argument :title, :string, description: "A raw offer title to explain instead of an offer."
      argument :ean, :string, description: "The EAN that goes with `title`, if any."

      argument :image_url, :string,
        description: "The shop's photo URL that goes with `title`, if any."

      argument :shop, :string,
        description:
          "The shop key the raw `title` is from, for a shop that sells one language edition only (its offers match that edition's products alone). A stored offer uses its own shop."

      argument :candidates, :integer,
        default: 5,
        constraints: [min: 1, max: 20],
        description: "How many candidate products to explain, 5 by default."

      run ExplainMatch
    end

    action :assign_offer, :map do
      description """
      Manually assigns an offer to a catalogue product (find it with search_products), also
      correcting a wrong automatic match. Its EAN then identifies that product for other shops.
      #{@recomputes} Returns the updated offer.
      """

      argument :offer_id, :uuid, allow_nil?: false
      argument :product_id, :uuid, allow_nil?: false

      run {Decide, decision: :assign}
    end

    action :exclude_offer, :map do
      description """
      Keeps an offer unmatched for good, e.g. after a wrong automatic match or for an item that is
      not in the catalogue. #{@recomputes} Returns the updated offer.
      """

      argument :offer_id, :uuid, allow_nil?: false

      run {Decide, decision: :exclude}
    end

    action :clear_manual_decision, :map do
      description """
      Removes an offer's manual assignment or exclusion and hands it back to automatic matching,
      which decides it again right away. #{@recomputes} Returns the updated offer.
      """

      argument :offer_id, :uuid, allow_nil?: false

      run {Decide, decision: :clear}
    end

    action :price_history, :map do
      description """
      The stored daily prices of one catalogue product (`slug` or `id`) in one market: every
      stored day since `since` (the 90 days the product page shows by default), in order, each
      with its `date`, `lowest_price` (the lowest in-stock price in the market's currency, null
      when no shop had it), `shops_in_stock` and, in Poland, its `cardmarket_trend` in EUR. Use
      it to see the days a wrong offer match wrote before remove_price_points.
      """

      argument :slug, :string, description: "The product slug, as in /produkty/{slug}."
      argument :id, :uuid, description: "The product id."

      argument :market, :string,
        default: "pl",
        description: "The market's region code (#{@markets}); Poland by default."

      argument :since, :date,
        description: "The first day to list; 90 days back by default, as the product page shows."

      run {PriceHistory, action: :list}
    end

    action :remove_price_points, :map do
      description """
      Removes the whole day's shop price - the lowest price of all the shops that had the product
      that day, so also the other shops' prices when more than one had it - for the listed past
      `dates` of one product (`slug` or `id`) in one market. Remove a day only when evidence for
      that very day shows its price is false, stale or misleading where the page shows it,
      whatever left it there (a wrong match, a shop with a dead price list, a placeholder price,
      a wrong source): the day then reads as a day no shop had the product (a gap), and a Polish
      day keeps its Cardmarket trend. Give explicit dates you have
      seen with list_price_history (1 to 100, no ranges); a day without a stored shop price is
      reported back as nothing stored, not as an error. Today and later days (UTC) are refused:
      fixing the match recomputes today's price at once (assign_offer, exclude_offer), while a
      removed past day is permanent; after a fetch that ran over midnight UTC, check the day
      again with list_price_history. A `reason` is required and the removal is logged with its
      dates and prices, because it cannot be undone. All the listed days are cleared in one
      transaction or none is. Returns the removed days with the prices they had.
      """

      argument :slug, :string, description: "The product slug, as in /produkty/{slug}."
      argument :id, :uuid, description: "The product id."

      argument :market, :string,
        default: "pl",
        description: "The market's region code (#{@markets}); Poland by default."

      argument :dates, {:array, :date},
        allow_nil?: false,
        constraints: [min_length: 1, max_length: 100],
        description: "The days to remove, explicitly, at most 100."

      argument :reason, :string,
        allow_nil?: false,
        constraints: [min_length: 1, max_length: 500],
        description:
          "What is wrong with these days' prices and what shows it, e.g. the offer and the " <>
            "product it was wrongly matched to, or the shop whose price list was dead."

      run {PriceHistory, action: :remove}
    end

    action :set_product_eans, :map do
      description """
      Replaces a product's complete barcode list with verified EAN-13 or UPC-A codes. Read its
      current eans with get_product first and retain any codes you want to keep; [] clears the
      list. Only use codes confirmed for this exact product. Invalid check digits are rejected;
      UPC-A is normalized to EAN-13. Codes claimed by different products identify neither.
      Re-matches offers and recomputes prices in the same transaction. Returns the product.
      """

      argument :product_id, :uuid, allow_nil?: false
      argument :eans, {:array, :string}, allow_nil?: false

      run SetEans
    end

    action :set_product_contents, :map do
      description """
      Replaces what a product holds, shown on its public page: items (boosters with their set,
      every named card such as promo and oversize cards, accessories by type), the https sources
      read and the day they were checked. Record only facts that a publisher page or at least two
      shops agree on, never guesses; omit what you could not confirm. Give each card its TCGdex
      id (tcgdex_id, e.g. svp-085) when you are sure of the exact card: its set, number, picture
      and Cardmarket link are filled in from TCGdex, and an unknown id is rejected. A fixed deck
      (type deck), or a row of fixed cards that is not a ready deck (type card, e.g. a
      deck-building box's cards), may carry its full list in cards: every card with its copies
      and TCGdex id, checked the same way. A random deck (type deck) instead has variants:
      [{name: "Enamorus", cards: [...]}, ...], one per possible deck, with English featured
      Pokémon names. Its quantity is the number of random decks (1 in a Build & Battle Box,
      10 in a Display of 10 boxes), not the number of variants. cards and variants are mutually
      exclusive. Variant cards get the same TCGdex validation and enrichment as fixed cards.
      When TCGdex has no picture of a card (image null, e.g. basic Energy), give it a photo
      checked by eye to show that printing, on an allowed image host.
      Record only known cards even if the publisher's list is incomplete (e.g. 39 cards).
      Read the current contents with get_product first. contents null removes them. Returns the product
      with its contents.
      """

      argument :product_id, :uuid, allow_nil?: false
      argument :contents, TcgCheap.Sealed.ProductContents

      run SetContents
    end

    action :set_product_photo, :map do
      description """
      Sets or clears a product's photo, shown on its page, in search results and in link previews,
      for a product whose shop photos are missing, tiny or wrong. Give only a photo you checked by
      eye shows this exact product in its edition (language, version), large and sharp, ideally
      the publisher's or a retailer's packshot, as an https url on an allowed image host. The
      photo is copied to our storage in the background (within 10 minutes) and then replaces the
      shops' photos. url null goes back to the shops' photos. Returns the product.
      """

      argument :product_id, :uuid, allow_nil?: false
      argument :url, :string, description: "The https photo; null goes back to the shops' photos."

      run SetPhoto
    end

    action :set_expansion_logo, :map do
      description """
      Sets or clears the logo of a Cardmarket expansion (the cardmarket_expansion_id of its
      products, from search_products or get_product), shown on its tile in the public expansion
      filter. Give only a logo you checked by eye is this expansion's, in its edition (a Japanese
      set's own logo, not its English counterpart's): `url` the image, on an allowed image host,
      `page` the https page it was found on and `checked_on` the day. An English TCGdex logo,
      when there is one, is shown instead. The image is copied to our storage in the background
      and shown once copied. url null clears the logo. Returns the expansion's logo.
      """

      argument :expansion_id, :integer,
        allow_nil?: false,
        constraints: [min: 1],
        description: "The Cardmarket expansion id."

      argument :url, :string, description: "The https logo image; null clears the logo."
      argument :page, :string, description: "The https page the logo was found on."
      argument :checked_on, :date, description: "The day the logo was checked."

      run SetExpansionLogo
    end

    action :enqueue_shop_fetch, :map do
      description """
      Queues a background fetch of one shop's product feed; it upserts the offers, re-matches every
      offer and recomputes prices. Returns the job; `already_queued` is true when a fetch of that
      shop was already waiting or running. Check shop_status afterwards. A shop abroad needs a recent
      NBP rate of its currency first (enqueue_exchange_rate_fetch).
      """

      argument :shop, :string, allow_nil?: false, description: "The shop key (#{@shops})."

      run {Enqueue, job: :shop_fetch}
    end

    action :enqueue_catalogue_import, :map do
      description """
      Queues a background import of the Cardmarket sealed catalogue and prices (also run daily). New
      products are matched at the next shop fetch. Returns the job; `already_queued` is true when an
      import was already waiting or running.
      """

      run {Enqueue, job: :catalogue_import}
    end

    action :enqueue_card_sync, :map do
      description """
      Queues a background copy of the TCGdex set cards (also run daily), needed by singles
      matching and set_pull_rates, then looks up the Cardmarket product ids of cards
      without one (about a thousand per run), which link booster pages' cards to Cardmarket and
      their prices. One run stops after five minutes; queue another while sets remain unsynced or
      cards lack ids. Returns the job; `already_queued` is true when a copy was already waiting or
      running.
      """

      run {Enqueue, job: :card_sync}
    end

    action :enqueue_exchange_rate_fetch, :map do
      description """
      Queues a background fetch of one currency's latest NBP rate to PLN (also run daily at
      15:00 UTC). Shops abroad are priced with it; their fetch fails while the currency has no
      recent rate (a week past its next NBP publication). Returns the job; `already_queued` is true when one was already
      waiting or running.
      """

      argument :currency, :string,
        allow_nil?: false,
        description: "The ISO code (#{Enum.join(Market.currencies(), ", ")})."

      run {Enqueue, job: :exchange_rate}
    end

    action :suggested_prices, :map do
      description """
      Suggested retail prices (SCD, gross PLN) collected from the REBEL wholesaler's public
      catalogue, every item ever seen, sorted by title, each with its matched `product` (null when
      none), `manual` (a manual decision; with no product it never matches) and `last_seen_at`
      (REBEL lists only its current range). The SCD is shown on the matched product's page.
      Automatic matching only matches English products, and items of several units only when
      named a display. Returns `total`, `limit`, `offset` and `items`.
      """

      argument :title, :string,
        description: "Only items whose title contains this text (case and accents ignored)."

      argument :unmatched, :boolean,
        default: false,
        description: "Only items with no product and no manual decision (false by default)."

      argument :limit, :integer,
        default: 50,
        constraints: [min: 1, max: 200],
        description: "Page size, 50 by default."

      argument :offset, :integer,
        default: 0,
        constraints: [min: 0],
        description: "Items to skip, for the next page."

      run {SuggestedPrices, action: :list}
    end

    action :decide_suggested_price, :map do
      description """
      Manually assigns a REBEL suggested price item to the catalogue product it is (find it with
      search_products), also correcting a wrong automatic match; without `product_id` the item
      never matches. Only assign the exact product: a display of several units belongs to a
      Cardmarket product of that many units. An assigned item's EAN then identifies the product
      for shops' offers. #{@recomputes} Returns the updated item.
      """

      argument :suggested_price_id, :uuid, allow_nil?: false
      argument :product_id, :uuid, description: "The product; null keeps the item unmatched."

      run {SuggestedPrices, action: :decide}
    end

    action :enqueue_suggested_price_fetch, :map do
      description """
      Queues a background collection of REBEL's suggested retail prices (also run daily); it stores
      the listed items and matches them again. Returns the job; `already_queued` is true when one
      was already waiting or running.
      """

      run {Enqueue, job: :suggested_prices}
    end
  end
end
