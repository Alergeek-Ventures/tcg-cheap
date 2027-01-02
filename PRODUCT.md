# Product

<!-- impeccable:product-schema 1 -->

> Product owner direction, 2026-10-30.

## Platform

web

## Users

- Pokémon TCG fans in Poland, Hungary, Sweden, Croatia, Slovenia, Portugal, the Netherlands, Czechia and the United Kingdom (players, collectors,
  parents buying gifts) who want to buy sealed products (boosters, bundles, booster boxes,
  Elite Trainer Boxes, tins, collections) without overpaying.
- The same fans when trading single cards with friends or in a local shop.

## Product Purpose

A deliberately simple guide with two parts:

1. **Zakupy (buying guide, live):** for any sealed Pokémon product, show where
   it is cheapest in shops delivering to the buyer's country right now and
   whether that price is good, normal or expensive compared with what other
   shops ask today, with the product's recent prices as context.
2. **Wymiany (trading guide, next phase):** check whether a trade of single
   cards is fair.

## Positioning

An honest, independent price check in the buyer's language. Verdicts are
based only on prices you can actually buy at (in-stock offers in the
country's shops, and in shops abroad with their delivery to that country,
falling back to the Cardmarket trend), never on MSRP. Missing data is shown
as missing.

## Operating Context

- On a phone in a shop or at a fair: "is this price OK?" in seconds.
- On desktop before buying online: compare shops and see the price history.
- No accounts. Domestic shops' prices exclude shipping; shops abroad count with
  their cheapest delivery to the buyer's country (owner decision, 2026-11-10:
  "liczyć jak polskie, ale z przesyłką"), and their price says so. Where that
  delivery's price rises with the parcel's weight, it is the rate a single
  boxed product can reach, never the lightest parcel's (owner decision,
  2026-12-09): a price with delivery is not under what the buyer pays. A shop
  abroad whose delivery price is unknown is only listed.

## Regions

- A region is a country: its shops (domestic ones, and shops abroad with a
  delivery there), its currency and its own URLs – Poland under `/pl/` in
  złoty, Hungary under `/hu/` in forints, Sweden under `/se/` in kronor,
  Czechia under `/cz/` in koruna, Croatia under `/hr/`, Slovenia under `/si/`, Portugal under `/pt/` and the Netherlands under `/nl/` in euro, and the United Kingdom under `/uk/` in pounds sterling. The root redirects to the visitor's region
  (their choice, else their location; Bosnia and Herzegovina to Croatia's,
  Poland for any other country). Polish URLs from before regions, including
  old home links with list filters, redirect permanently to their Polish page
  in one hop.
- Language is separate from region: Polish, Hungarian, Swedish, Croatian,
  Slovenian, European Portuguese, Dutch, Czech or English, by default the region's own, switchable on every page.
- Every region applies the same rules: the same verdicts and limits in its own
  currency, the price a shop abroad charges buyers in that country (converted
  at the NBP rate only when the shop states it in another currency) with its
  delivery there, the Cardmarket trend converted at the NBP rate. In a euro region the
  trend is taken as is, without conversion.
- Not every part exists everywhere yet. Polish only: articles and retail chain
  deals. Singles from shops, judged against
  Cardmarket (see the set pages below), and a set's most valuable cards are in every region where a
  shop selling singles is at home or has a delivery there (shops abroad with
  their delivery, in the region's currency); a region without one gives a
  card's Cardmarket trend in its currency, and its set page opens with the
  single booster. A card that no shop selling singles at home has in stock
  (every card, where no such shop is at home) is priced at the item price the
  shop charges buyers of that country, without delivery (a buyer takes many
  cards in one parcel); the shop's delivery stands beside it, and the
  Cardmarket trend it is compared with has none either. A card a shop at home
  has in stock keeps the delivery in the offers of shops abroad. A card page is indexed, with its sitemap entry and link
  preview, in every region where shops sell singles and one has the card in
  stock; the card pages of a region without such shops stay out of search.
- Text in each language reads as written for its buyers, never as a
  word-for-word translation.

## Capabilities and Constraints

- Catalogue: every sealed Pokémon product listed on Cardmarket (≈4,400),
  imported daily; images come from matched Polish shop offers.
- Offers: shops of every region with public product lists (feeds, store APIs
  or listing pages), fetched once a day and matched to products
  automatically; an administrator can assign the rest by hand. An automatic
  match in stock under 65% of the median lowest price of the other shops of
  its country (at least 3 of them) is held out of every price until an
  administrator checks the shop's page and photo and assigns or excludes it:
  such a price is far more often another edition or product than a deal
  (owner decision, 2026-12-02). A title that names no edition takes an Asian
  one its photo's file name names ("…-chn-booster.png"). Each offer shows the shop's cheapest delivery,
  free-delivery threshold and pickup city where the shop publishes them.
- Verdict: the cheapest in-stock price against today's market. Typical price =
  median of the shops' lowest in-stock prices (one per shop, at least 3 shops),
  each without delivery; when the cheapest offer is a shop abroad's, its price
  has the delivery to the region in it, so the typical price is the median of
  the shops' prices with delivery (free above a shop's threshold, where it
  offers that), and the page says so: a price with delivery is never compared
  with one without. A shop of the region that publishes no delivery price is
  left out of that median, never counted with a guessed one. Then a price is
  never rated good when its delivery costs more than the product itself (the
  page says that instead and draws no good range). Good ≤ 95%, normal ≤ 110%, expensive above; a good price must also be ≤ 95% of
  the 30-day usual price and of the Cardmarket trend in the region's currency
  plus a tracked parcel from Germany, when they are known (the page says which
  one lowered the limit). The limits are rounded down to whole units of the
  region's currency, or 0.10 euro in a euro region and 0.10 pound in the
  United Kingdom, so a price seen in a physical shop can be judged too. With fewer than 3 shops to
  compare the price is instead rated against the Cardmarket trend in the region's currency plus
  a tracked parcel from Germany, with the same 95%/110% limits and the 30-day
  bound on a good price, and never rated good when that parcel costs more
  than the bare Cardmarket price; the product page and the list badge say the
  verdict is against Cardmarket with delivery and how few shops have the
  product (owner decision, 2026-12-21), or in how few its price with delivery
  is known. With no Cardmarket price known there is no verdict: the list row and the product page say "Za mało sklepów",
  which opens a short note on why and how many shops have the product now
  (owner decision, 2026-11-16), and the product page gives the Cardmarket
  trend in the region's currency as context. Pre-orders are the exception:
  before the premiere the Cardmarket trend is rare and unreliable, so a
  pre-order still needs at least 3 shops for a verdict (owner decision,
  2026-12-21).
- History bounds a good price only: the same price against the median
  daily lowest price of the last 30 days (≥ 7 days with stock), shown as one
  line ("Taniej niż / Podobnie jak / Drożej niż zwykle", with that median)
  and a chart behind a click. A price with delivery is never compared with one without:
  only the days of today's kind count, those on which a shop at home was the
  cheapest (without delivery) or those on which a shop abroad was (with it),
  and the line is shown when they are at least half of the days with stock; with
  nothing in stock the last day with stock stands for today. A
  stored day does not say which; the product's offers of that time do, and
  where they leave a doubt that could change the usual price, the line is not
  shown. The good limit takes the lowest of that usual price, when the line is
  shown, the median of all days with stock and that median without the days known to
  have delivery that today's price lacks (each from 7 days), so a price dearer
  than usual in any of these ways is never good. When that decides the limit
  and the line is not shown, the page gives the median as the reason, with the
  number of days it is of.
- Pre-orders (owner decision, 2026-11-02) never count as in stock. A
  product with nothing in stock but pre-orders is rated the same way on its
  pre-order offers and clearly marked as a pre-order, with the days until
  the expansion's premiere (the same street date for every shop) when it is
  known; otherwise pre-orders are listed in their own group.
- Set pages (owner decision, 2026-11-03, banner revised 2026-11-04): every named
  expansion has a page (`/pl/rozszerzenia/<name>-<id>`, `/hu/szettek/…`, `/se/set/…`,
  `/hr/setovi/…`, `/si/seti/…`, `/pt/expansoes/…`, `/nl/sets/…`, `/cz/sety/…`) that answers first with a banner under the set's logo: in
  a region with singles shops its most valuable card and what pulling it from
  packs costs on average against buying it, then the next three cards the same
  way (a set without card prices, and every set of a region without singles
  shops, shows its single booster instead). The page then lists the set's
  products with their verdicts, its pull rates and its cards. One card price is
  used everywhere (card lists and search, the scanner, set banners and set
  totals, the most valuable cards): the Cardmarket trend, without delivery,
  in the region's currency, beside Cardmarket's logo (owner decision,
  2026-12-10). A trend at Cardmarket's lowest listing price (0.02 euro) while
  every copy on sale costs more is a placeholder, not a price: that card has no
  Cardmarket price. Shops price singles after Cardmarket, so it is the source of
  truth: the strongest signal, the main metric and the basis of the guide's
  card calculations. The card page keeps its answer, the cheapest shop offer
  and its verdict, but the verdict always compares that offer with
  Cardmarket (with delivery where a shop at home has the card, without it
  where only shops abroad do): good up to 95% of it and of the bare
  Cardmarket price (so a cheap card's shipping never makes a shop price
  look good, owner decision, 2026-12-10), normal up to 110% of the
  reference, expensive above, without the shops' median or "Za mało
  sklepów". The verdict is about one print (the normal one when a shop has
  it); when another print in stock costs less, the page names both prints and
  that offer. A condition the shop states stands beside the price it is for, and
  a shop's repeated offer of one print is listed once, at its cheapest. Search
  texts keep their wording. A card search also
  finds cards no shop has in stock, after those that are. Pages state the answer in
  search metadata, so search engines and AI assistants can quote it: a card's or product's description names the
  lowest price, its shop and the delivery. On the page itself the verdict panel gives the price and the shop, right under the name, and
  the heading of the offers says when the price was checked today (an older one's row names its day).
- The card list (`/pl/karty`, `/hu/kartyak`, `/se/kort`, `/hr/karte`, `/si/karte`, `/pt/cartas`, `/nl/kaarten`, `/cz/karty`) filters by expansion like the
  product list; where shops sell singles a chosen expansion opens with a
  singles banner in the same style: the set's best deal (a shop price furthest
  under the Cardmarket price, with delivery or without it as the card's price
  has it), its cards in stock in the region's shops, the whole set at its
  cards' Cardmarket prices (a sum that needs every card priced) and its most valuable card. Only a normal print's offer
  is compared with the Cardmarket price, as on the card's page. Where shops sell singles, the list shows every card of the catalogue by
  default, in stock or not, dearest first unless another order is chosen, with price bands and counts over the same scope; a
  "Tylko w sklepach" toggle (`?dostepne=1`) narrows it to the cards those shops have in stock, the counter then saying so, and a search
  with the toggle on likewise stays with the cards in stock (owner decision, 2026-12-21). It also
  filters by a Cardmarket price band and orders by that price, cheapest or
  dearest first (a search orders by relevance, equal matches dearest first,
  unless another order is chosen); each region's own currency sets its bands, and a region that
  defines none offers no price filter. Where the region's shops have graded
  cards, the list links to their page (`/pl/karty-gradowane`, …), which
  prices every slab beside the cheapest ungraded offer of the same print and
  its Cardmarket trend, and says nothing about what grading adds.
- A card page also gives the Cardmarket trend of the card's stamped versions
  (a Pokémon Center, Staff or set logo stamp), each named, beside the ordinary
  card's: the same picture with a stamp can cost many times more. Only a version
  whose own Cardmarket product a source names is shown, and only with a real
  trend. That price feeds no verdict, list, set total or history.
- A card's verdict panel lists its Cardmarket prices without delivery, one line
  each: the version's name, then its price. A card without
  such versions has one line; an ordinary card without a price, beside a version
  that has one, says so.
  The price with delivery stands under the first only where the verdict needs it:
  a shop asks more than the bare price and is still not called expensive. What the
  prices are (the trend, all languages and conditions) is under "Jak liczymy?".
  Where a shop's delivery costs more than the card, the panel says so under the
  shop's name.
- A card page charts the Cardmarket trend of the print it answers for: the
  stored days of the last 90, converted at the same rate as the card's price,
  with a line from seven stored days; fewer show their own sentence, and a
  missing NBP rate says so instead. The section names the print, the rate and
  the lowest and highest price.
- The home page (`/pl/`, owner decision, 2026-11-16) leads to the two lists
  rather than being one, with no heading shown (its `h1` stays in the
  markup for assistive technology only): in a region with singles shops it
  opens with the most valuable cards the region's shops have in stock
  right now that can also be pulled — from sets stating their own odds
  whose booster a shop of the region sells, dearest Cardmarket trend first
  as the shops-only card list orders them, narrowed to those sets and to cards
  worth at least 20 zł, or as much in the region's currency, so fewer than ten
  where the shops have fewer — the set
  banner's shape, each card at its cheapest shop price beside its
  Cardmarket price and what pulling it costs, every card so priced; without
  such a card in stock, with the search (owner decision, 2026-12-21). Then one search
  across products and cards, their first results right under it, narrowed
  to one kind only when the visitor chooses it; then today's deals in the
  region's market in one row, shops' and,
  in Poland, retail chains' alike (a product furthest under its typical shop price; a chain's
  price only when it is a good price against the same typical price, which
  needs its exact product and enough shops); then the articles, each with a
  cover drawn from what it tells. A
  deal more than 40% under its reference is skipped as a likely wrong match.
- The products list lives at `/pl/produkty` (`/hu/termekek`, …), the card
  list's equal; old home links with the list's filters redirect there. The
  lists without an expansion open with our title and promise, then the search
  (owner decision, 2026-11-16): the home page carries the deals and numbers. A
  chosen expansion's list keeps its set banner.
- The search bar holds the query and Produkty/Karty, two tabs of equal width
  that keep a chosen set (owner decision, 2026-11-04, set dropped from the bar
  2026-11-05). Sets are chosen in one place: a column beside the list on a
  wide screen, a shelf above it on a narrow one. "Produkty" opens the kind and
  language menu; kinds come as six shelves (Boostery, Booster Boxy, Elite
  Trainer Box, Kolekcje i puszki, Talie, Zestawy kart), each shelf's exact
  kinds one step further. The tab keeps its name; a badge counts the chosen
  kind and language (owner decision, 2026-11-05). The tabs are slim on a
  desktop and wider on a phone, where the query takes the whole bar while it
  is typed.
- Public pages read only the local database; shops and Cardmarket are fetched
  by background jobs.
- The legacy singles catalogue, valuation and trade pages have been removed.
  Singles and trades will be rebuilt on the buying-guide domain; the former
  `/cards/:tcgdex_id` and `/trade` URLs redirect permanently to the Polish
  home page, or with their old filters to the Polish list they named.

## Evidence on Hand

- Application code and tests in `lib/` and `test/`.
- Real daily feeds from the shops and Cardmarket's public product and
  price files.
- No testimonials or customer proof yet. The site is unofficial and not
  affiliated with The Pokémon Company or the shops.

## Product Principles

- Simple over complete: every screen and feature must earn its place.
- Realistic over official: what you can buy it for, not the catalogue price.
- Honest gaps over invented numbers.
- Local first: copy, number and date formats for each region's buyers.

## Accessibility & Inclusion

- Interface in Polish, Hungarian, Swedish, Croatian, European Portuguese, Dutch, Czech and English; mobile-first and responsive.
- Semantic markup, keyboard access, visible focus, sufficient contrast,
  48px touch targets, no horizontal overflow at 390px.
- Verdicts never rely on colour alone (text label plus icon).
