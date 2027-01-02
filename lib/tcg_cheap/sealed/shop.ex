defmodule TcgCheap.Sealed.Shop do
  @moduledoc """
  A configured shop: how to read its product feed and what a buyer pays and
  can do beyond the item price.

    * `source` – the `TcgCheap.Sealed.ShopFeed` client that reads the feed;
    * WooCommerce: `category` (Pokémon category ids to request, required),
      `sealed_categories` (category slugs that count as sealed; nil when the
      title decides), `product_path` (the permalink path shape) and
      `singles_attribute` (`{attribute taxonomy, term id}` every single must
      have, for a shop whose singles mix languages; nil for none) and
      `bundle_only_text` (the add-to-cart button text with which the shop's
      bundle plugin marks a product it sells only inside a bundle, though
      the Store API calls it in stock and purchasable; nil for none) and
      `normal_variant_terms` (names of the undamaged variant of a product
      the shop also sells in damaged variants; the Store API reports one
      variant's price and stock for the product, so such a product is not
      read; nil for none) and
      `store_only_term` (`{attribute taxonomy, term slug}` with which the shop
      marks a product it sells only in its store; the Store API calls such a
      product in stock and purchasable, so it is not in stock online; nil for
      none);
    * Shopify: `collection` (the Pokémon collection handle; nil reads the
      whole shop), `excluded_markers` (vendors, product types or tags, each
      compared whole and case-insensitively, that take a product out of the
      sealed ones: graded cards, discontinued products; nil for none),
      `excluded_phrases` (normalized phrases such as "one piece" or "oppnas
      live", which take a product out when its title, handle or description contains them
      as whole words: other games, packs opened live on stream; nil for none),
      `excluded_title_phrases` (the same, looked for in the title and handle
      (a WooCommerce shop's permalink slug) only, for a phrase that ordinary descriptions also use; nil for none;
      every reader also drops an offer whose title holds one, see
      `TcgCheap.Sealed.ShopFeed.offers/3`, and Shoptet never prices a product
      by a variant whose name holds one)
      and
      `singles_markers` (the same kind of values; a shop with them reads its
      whole list for singles, and a product is a single when it says Pokémon
      in its title or vendor and carries one of them; nil to read
      `singles_categories`) and
      `path_prefix` (the language and country part, such as "/en-si", of a
      shop that redirects every address without it; nil for none) and
      `backorders` (true for a shop that sells products it does not have while
      its list calls them available; which ones is then asked for apart);
    * WooCommerce and Shopify: `category_languages` (the language word added to
      the title of a sealed product, by category slug or, for Shopify, by tag
      in lower case, for a shop that names a product's language only there; nil
      for none);
    * a product's description, where its reader gets one (WooCommerce Store
      API and export, Shopify, and the product page of a shop that states a
      condition only there): `excluded_description_phrases` (the shop's own
      marker sentences, such as "box is beschadigd", with which it states in a
      product's description that the copy is damaged, opened or B-stock; a
      sealed offer whose description holds one is dropped like an excluded
      title; nil for none) and `preorder_description_phrases` (the same, for
      the marker sentence with which it states that a product is a pre-order,
      which is stored as such and never in stock; nil for none) and
      `store_only_description_phrases` (the same, for the marker sentence with
      which it states that a product is available only in its store, stored
      as not in stock online like a `store_only_term` product; nil for none).
      Matching is
      `TcgCheap.Sealed.ShopFeed.description_mark/2`; a shop's description HTML
      is read only where it has one of the three lists;
    * `singles_categories` – where the shop lists single cards; nil disables
      singles (unless a Shopify shop has `singles_markers`). Google Merchant and Ceneo feeds: category path prefixes;
      WooCommerce: category ids (subcategories included); Shopify:
      collection handles; Shoper listings and PrestaShop: the paths of the
      singles listings, each read to its last page (at most 40 pages each,
      `TcgCheap.Sealed.ShopFeed.HtmlListing.read_singles/2`); nopCommerce:
      `"<category page path>:<option id>"`, a singles category page and the shop's
      specification option meaning "In Stock"; Shoptet and ShopRenter: category
      listing paths; Chasedex and Pokemonki: not read (the shop's own index
      decides), any list enables singles;
    * `currency` – the ISO code of the shop's prices, PLN unless the shop is
      abroad; each offer keeps the shop's price in it (`shop_price`), and other
      prices are also converted to PLN at the latest NBP rate
      (`TcgCheap.Sealed.Market.currencies/0`) when fetched;
    * `singles_only` – true for a shop read only for its singles; its sealed
      products are ignored;
    * `country` – the ISO code of the shop's home country, "PL" for a Polish
      shop; a shop abroad shows it with its delivery;
    * `home_market` – false for a shop that does not sell to its own country,
      whose buyers there have another of its shops (Bangerpack's bangerpack.com
      beside bangerpack.se): it takes part only in the markets it delivers to;
    * `deliveries` – the shop's known deliveries abroad, by the ISO code of
      the country delivered to: `shipping_from` (the price of the cheapest
      delivery method, nil when unknown; where that method's price rises with
      the parcel's weight, the rate a single boxed product can reach, so a
      price with delivery is never under what its buyer pays),
      `free_shipping_from` (the order value from which it
      is free, nil for none) and the `currency` both are in. A shop takes
      part in a market (`TcgCheap.Sealed.Market`) in its home country at its
      own price, and abroad at its price with this delivery; with no known
      delivery price it is only listed there, and without an entry it is not
      in that market at all. Deliveries are listed in the file of the
      country they go to (`TcgCheap.Sealed.Shops`); one to Poland is stated
      in PLN: the Polish pages show it in złoty. A delivery with a
      `price_currency` is to a country whose buyers the shop charges prices
      of their own, in that currency (another VAT, its own exchange rate and
      rounding): its client reads them for that country with every fetch
      (`TcgCheap.Sealed.ShopFeed.Shopify`, `TcgCheap.Sealed.ShopFeed.Chasedex`), and an offer counts there at that
      price instead of a converted one. Each such country is one more read
      of the shop's whole list, so only countries where the price was seen
      to differ from the shop's own carry it;
    * `sold_out_price` – the price a Google Merchant feed gives a product the
      shop has sold out and not priced; such an entry is not read (nil for none);
    * Google Merchant, Ceneo and Zboží feeds: `feed_path` (the export, which may
      cover the whole shop) and `feed_host` (the shop's own host serving the
      export, such as its CDN, when it is not `host`); WooCommerce:
      `feed_path` (the Store API products path, nil for the usual one);
      WooCommerce exports: `feed_path` (the published products file) and
      `sealed_paths` (the permalink path prefixes under which the shop lists
      its sealed Pokémon products; its export gives each product's direct
      categories only, so a set category says nothing of the game);
      IdoSell: `feed_path` (a Pokémon category or search listing, query
      included);
    * shops read from their HTML listings: `feed_path` (the one listing) or,
      for PrestaShop, shopGold, Sellaio, Selly, SOTE, Shoptet, ShopRenter, Storeborn, Unas, Jumpseller, WooCommerceListing, DavidPtcg and Empik (beside its `feed_path` read with a licence filter),
      `listing_paths` (the Pokémon category listings, each read to its last
      page); Shoper listings, Jumpseller, WooCommerce and Shopify: `mixed_listing` (true when the
      category also lists other games, so a title must say Pokémon;
      WooCommerceListing asks that of every title unless it is false); Shoper
      listings: `preorder_path` (the shop's own listing of pre-orders, which
      never count as in stock);
    * `shipping_from` – the cheapest delivery price within the shop's home
      country, in its `currency`, `free_shipping_from` – the order value from
      which that delivery is free, `pickup_city` – the city of the shop's own
      store where orders can be picked up in person; each nil when the shop
      does not publish it (deliveries abroad are in `deliveries`);
    * `edition` – the language edition (`TcgCheap.Sealed.Editions`) of everything
      the shop sells, nil for a shop of several or unknown ones. Its offers
      match products of that edition only, whatever their titles say
      (`TcgCheap.Sealed.Matcher.index/3`); manual decisions are not limited;
    * `images` – false when the shop's images cannot be shown elsewhere (its
      bot check answers them with a page, or they carry its watermark): its
      offers get none (`TcgCheap.Sealed.ShopFeed.offers/3`);
    * `pickup_location` – `{latitude, longitude}` of that store, for distances
      to visitors; nil when the shop has no pickup. Without it, `Shops` sets
      the place of the `pickup_city` in its country's list
      (`TcgCheap.Geo.Towns`), which must have exactly one town of that name.
  """
  @enforce_keys [
    :key,
    :name,
    :host,
    :source,
    :max_pages,
    :shipping_from,
    :free_shipping_from,
    :pickup_city
  ]
  defstruct @enforce_keys ++
              [
                :category,
                :sealed_categories,
                :singles_categories,
                :singles_attribute,
                :bundle_only_text,
                :normal_variant_terms,
                :store_only_term,
                :category_languages,
                :product_path,
                :collection,
                :path_prefix,
                :excluded_markers,
                :excluded_phrases,
                :excluded_title_phrases,
                :excluded_description_phrases,
                :preorder_description_phrases,
                :store_only_description_phrases,
                :singles_markers,
                :feed_path,
                :feed_host,
                :sealed_paths,
                :listing_paths,
                :mixed_listing,
                :preorder_path,
                :sold_out_price,
                :pickup_location,
                :edition,
                country: "PL",
                home_market: true,
                deliveries: %{},
                currency: "PLN",
                singles_only: false,
                backorders: false,
                eu_duties_prepaid: false,
                images: true
              ]

  @type delivery :: %{
          required(:shipping_from) => Decimal.t() | nil,
          required(:free_shipping_from) => Decimal.t() | nil,
          required(:currency) => String.t(),
          optional(:price_currency) => String.t()
        }

  @type t :: %__MODULE__{
          key: String.t(),
          name: String.t(),
          host: String.t(),
          source: module(),
          max_pages: pos_integer(),
          category: String.t() | nil,
          sealed_categories: [String.t()] | nil,
          singles_categories: [String.t()] | nil,
          singles_attribute: {String.t(), pos_integer()} | nil,
          bundle_only_text: String.t() | nil,
          normal_variant_terms: [String.t()] | nil,
          store_only_term: {String.t(), String.t()} | nil,
          category_languages: %{String.t() => String.t()} | nil,
          product_path: Regex.t() | nil,
          collection: String.t() | nil,
          path_prefix: String.t() | nil,
          excluded_markers: [String.t()] | nil,
          excluded_phrases: [String.t()] | nil,
          excluded_title_phrases: [String.t()] | nil,
          excluded_description_phrases: [String.t()] | nil,
          preorder_description_phrases: [String.t()] | nil,
          store_only_description_phrases: [String.t()] | nil,
          singles_markers: [String.t()] | nil,
          feed_path: String.t() | nil,
          feed_host: String.t() | nil,
          sealed_paths: [String.t()] | nil,
          listing_paths: [String.t()] | nil,
          mixed_listing: boolean() | nil,
          preorder_path: String.t() | nil,
          edition: atom() | nil,
          currency: String.t(),
          singles_only: boolean(),
          backorders: boolean(),
          eu_duties_prepaid: boolean(),
          country: String.t(),
          home_market: boolean(),
          deliveries: %{String.t() => delivery()},
          images: boolean(),
          shipping_from: Decimal.t() | nil,
          free_shipping_from: Decimal.t() | nil,
          pickup_city: String.t() | nil,
          pickup_location: TcgCheap.Geo.coords() | nil
        }
end
