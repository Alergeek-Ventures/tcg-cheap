defmodule TcgCheapWeb.Articles.Poland.WhereToBuy do
  @moduledoc """
  Poland's "Gdzie kupić karty Pokémon w Polsce?": the six places a buyer can buy
  in, the shops the guide reads for the Polish market, which of them have
  Pokémon products in stock today, what they charge for delivery, where single
  cards come from, and which shops abroad deliver to Poland.

  Every figure is today's, from the guide's own reads for the region's market:
  `TcgCheapWeb.Article.Rows.where_to_buy/2` (the shops at home and abroad),
  `TcgCheapWeb.Article.Rows.booster_prices/1` (the newest set's products and
  their price per booster), `TcgCheapWeb.Article.Rows.newest_chase/1` (one card
  and the packs that hold it) and `TcgCheapWeb.Article.Rows.retail_deals/1` (the
  chains' leaflet prices). Nothing comes from a shop's marketing page or a
  price list.

  Polish articles are not listed in the region's menus
  (`TcgCheap.Countries.Poland.region/0`): this one is reachable at its slug, in
  the language notice and in the sitemap, while the home page keeps the three
  guides it always had.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards
  alias TcgCheap.Cards.Rarities
  alias TcgCheap.Sealed.{BoosterGuide, Shops}
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @description "Sklepy internetowe i stacjonarne, Allegro, Cardmarket, sieci i sklepy z " <>
                 "zagranicy: co gdzie kupisz i jak sprawdzić sprzedawcę, dostawę i zwrot."

  # The countries whose parcels reach Poland without customs or import VAT: a
  # shop outside them is an import, and the list says so at its row.
  @eu_countries ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE)

  # Shops outside the EU whose price holds the VAT and the duty, up to the
  # 150 EUR IOSS covers: orders to the
  # EU "delivered with VAT and Import Duties prepaid under the IOSS scheme"
  # (https://unicorncards.co.uk/international_shipping, 2026-12-26).
  @import_prepaid ["unicorncards"]

  @events_locator "https://events.pokemon.com/EventLocator/"

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "gdzie-kupic-karty-pokemon"

  @impl true
  def title(_data), do: "Gdzie kupić karty Pokémon w Polsce? Sklepy, dostawa i zwrot"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region)

    %{
      today: rows.today,
      region: region,
      rows: rows,
      prices: Rows.booster_prices(region),
      chase: Rows.newest_chase(region),
      retail: Rows.retail_deals(region),
      cards_in_stock: cards_in_stock(region.market),
      basket: basket(region.market, rows.shops),
      premiere: premiere(region),
      paths: %{
        cardmarket: Paths.page_path(region, {:article, :cardmarket_guarantee}),
        abroad: Paths.page_path(region, {:article, :buying_abroad}),
        boosters: Paths.page_path(region, {:article, :booster_prices}),
        cards: Paths.page_path(region, :cards),
        shops: Paths.page_path(region, :shops)
      }
    }
  end

  # The day the newest priced set comes out, read from its English set. The
  # page dates a pre-order from it, so a date already behind us gives nil and
  # the calendar is not drawn at all: "today" before a past premiere is the
  # timeline of an order nobody can place.
  defp premiere(region) do
    with %{product: product} <- newest_booster(region),
         id when is_integer(id) <- product.cardmarket_expansion_id,
         [%{released_on: %Date{} = date} | _] <- Cards.list_english_sets_of_expansion!(id),
         :gt <- Date.compare(date, Date.utc_today()) do
      date
    else
      _none -> nil
    end
  end

  # The number the cards list prints over its first page: every card a shop of
  # the market has in stock, counted by the list's own query.
  defp cards_in_stock(market) do
    {_rows, _more?, count} = Cards.Guide.browse(%{query: "", stock: :in}, 0, market)
    count
  end

  # The basket's booster: the one that costs the least with its shop's delivery,
  # in a Polish shop whose delivery is known, so its sum always has a total. nil
  # when no such shop has one.
  defp basket(market, shops) do
    delivered = for %{delivery_from: %Decimal{}} = shop <- shops, into: %{}, do: {shop.key, shop}

    offers =
      for booster <- BoosterGuide.guide(market).boosters,
          offer <- booster.verdict.shop_prices,
          shop = delivered[offer.shop] do
        %{
          product: booster.product.name,
          price: offer.price,
          shop: shop,
          total: Decimal.add(offer.price, shop.delivery_from)
        }
      end

    Enum.min_by(offers, & &1.total, Decimal, fn -> nil end)
  end

  defp newest_booster(region) do
    region.market |> BoosterGuide.guide() |> Map.get(:boosters, []) |> List.first()
  end

  @impl true
  def blocks(data) do
    rows = data.rows

    [
      {:intro, %{lead: lead(rows), chips: chips(rows), opening: opening(data.prices)}},
      places_section(data),
      stock_section(rows, data.paths),
      chase_section(data.chase, data.paths, data.prices),
      offer_section(data),
      unknown_shop_section(),
      return_section(),
      preorder_section(data),
      {:h2, "Źródła"},
      {:sources, sources(),
       %{summary: "Źródła (#{length(sources())}) · sprawdzone #{sources_read()}"}}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer the first screen carries, in the draft's own words, and the four
  # figures under it.
  defp lead(%{cheapest: nil, domestic: 0}) do
    "Dziś nie pokazujemy żadnego polskiego sklepu. Gdziekolwiek kupujesz, przed zapłatą " <>
      "sprawdź sprzedawcę, cenę z dostawą i termin wysyłki."
  end

  defp lead(%{cheapest: nil}) do
    "Dziś żaden polski sklep nie ma towaru na stanie. Gdziekolwiek kupujesz, przed " <>
      "zapłatą sprawdź sprzedawcę, cenę z dostawą i termin wysyłki."
  end

  defp lead(_rows) do
    "Boostery i boxy kupisz w sklepach, pojedyncze karty w części sklepów, na Allegro i " <>
      "Cardmarkecie. " <>
      "Zanim zapłacisz, sprawdź sprzedawcę, cenę z dostawą i termin wysyłki."
  end

  defp chips(rows) do
    [
      stock_chip(rows),
      simple_chip("Dostawa od", rows.delivery_from, "najtańsza w polskich sklepach z towarem"),
      simple_chip("Darmowa dostawa od", rows.free_from, "najniższy próg w tych sklepach")
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp stock_chip(%{domestic: 0}), do: nil
  defp stock_chip(%{stocked: 0}), do: nil

  # The chip counts today's stock alone. "7 z 131" read as a verdict on the
  # other 124 shops, none of which this page has checked, so the total of
  # configured shops is gone from it.
  defp stock_chip(rows) do
    count = rows.stocked

    %{
      label: "Sklepy z towarem",
      value: Format.number(count),
      caption:
        ArticleText.plural(count, [
          "polski sklep ma dziś na stanie produkty sealed",
          "polskie sklepy mają dziś na stanie produkty sealed",
          "polskich sklepów ma dziś na stanie produkty sealed"
        ]),
      detail: nil
    }
  end

  defp simple_chip(_label, nil, _caption), do: nil

  defp simple_chip(label, %Decimal{} = value, caption) do
    %{label: label, value: Format.price(value), caption: caption, detail: nil}
  end

  defp basis_note(%{basis: :abroad}), do: "z dostawą do Polski"
  defp basis_note(_domestic), do: "bez dostawy"

  # The opening figure: the newest set's products from the cheapest booster to
  # the booster box, with their own packaging photos and today's prices. The
  # draft drew the same table on the site; the page shows the products
  # themselves instead of a screenshot of another page.
  defp opening(%{products: []}) do
    [{:p, "Dziś nie mamy cen produktów z najnowszego zestawu."}]
  end

  defp opening(%{products: tiles, newest: newest}) do
    [
      {:products, Enum.map(tiles, &product_tile/1)},
      {:caption,
       "#{if newest, do: "#{newest}, najnowszy zestaw", else: "Najnowszy zestaw"}: najniższe " <>
         "ceny od boostera po booster box. Ceny sklepów z zagranicy są z dostawą do Polski."}
    ]
  end

  # The shop whose offer is the cheapest, so a tile says where its price is
  # from; a product no shop sells yet says what its price is instead.
  defp product_tile(tile) do
    Map.merge(tile.photo, %{
      name: tile.name,
      price: Format.price(tile.price),
      note: if(tile.shop, do: Shops.name(tile.shop), else: basis_note(tile)),
      path: tile.path
    })
  end

  # 1. The six places as one card each: what the place is for, when it is the
  # wrong choice, and the figure its read gives today.
  defp places_section(data) do
    [
      {:h2, "Gdzie kupić karty: sześć miejsc"},
      {:compare_list,
       %{rows: place_rows(data.rows, data.retail, data.cards_in_stock, data.paths)}}
    ]
  end

  # Each row answers four things: what you buy there, why you go there rather
  # than anywhere else, when it is the wrong place, and the one figure the read
  # gives today. The reason never rests on a right every online shop owes you.
  defp place_rows(rows, retail, cards_in_stock, paths) do
    [
      %{
        icon: :shop,
        name: "Sklep internetowy",
        key: "**Boostery, boxy i ETB na stanie, z wysyłką po Polsce**",
        line: "Część sklepów sprzedaje też pojedyncze karty.",
        fact: shops_fact(rows, paths)
      },
      %{
        icon: :marketplace,
        name: "Allegro",
        logo: "/images/brands/allegro.svg",
        key: "**Pojedyncze i używane karty od wielu sprzedawców naraz**",
        line:
          "Sprawdzaj sprzedawcę i zdjęcia: zdjęcie z katalogu nie pokazuje karty, " <>
            "którą dostaniesz.",
        fact:
          "Gdy sprzedający nie rozwiąże problemu, Allegro Ochrona Kupujących może oddać " <>
            "ci **do 20 000 zł**, ale **nie zawsze całą kwotę**."
      },
      %{
        icon: :chain,
        name: "Sieć i dyskont",
        key: "**Boostery w cenie z gazetki, od ręki przy zakupach**",
        line:
          "Na półce jest to, co przyjechało w dostawie, więc konkretnego zestawu możesz " <>
            "nie znaleźć.",
        fact: retail_fact(retail)
      },
      %{
        icon: :league,
        name: "Sklep stacjonarny",
        key: "**Produkt oglądasz przed zapłatą i zabierasz od razu, bez dostawy**",
        line:
          "Ceny poznasz dopiero na miejscu, więc porównaj je wcześniej ze sklepami internetowymi.",
        fact:
          ArticleText.link("Event Locator", @events_locator) <>
            " pokaże ligi Play! Pokémon, prerelease i turnieje w sklepach blisko ciebie. " <>
            "Na lidze wymienisz się też kartami z innymi graczami."
      },
      %{
        icon: :auction,
        name: "Cardmarket",
        logo: "/images/brands/cardmarket.png",
        key: "**Pojedyncze karty: wybierasz stan, język i sprzedawcę**",
        line: "Boostery i boxy kupuj w sklepie; tu szukasz kart na sztuki.",
        fact: cards_fact(cards_in_stock, paths)
      },
      %{
        icon: :abroad,
        name: "Sklep z zagranicy",
        key: "**Produkty wyprzedane w Polsce i wydania, których tu nie ma**",
        line: "Nie na ostatnią chwilę: paczka i zwrot idą dłużej.",
        fact: abroad_fact(rows, paths)
      }
    ]
  end

  # The specialist shops' figure: the cheapest booster a Polish shop sells and
  # the delivery floor under it. The count of stocked shops is the chip above
  # and does not need saying twice in one screen.
  defp shops_fact(%{domestic: 0}, _paths),
    do: "Dziś nie pokazujemy żadnego polskiego sklepu."

  defp shops_fact(%{stocked: 0}, _paths),
    do: "Dziś żaden polski sklep nie ma towaru na stanie."

  defp shops_fact(%{cheapest_booster: nil} = rows, _paths) do
    "Towar ma dziś **#{Format.number(rows.stocked)} " <>
      ArticleText.plural(rows.stocked, ["sklep", "sklepy", "sklepów"]) <>
      "**, ale żaden nie ma pojedynczego boostera."
  end

  defp shops_fact(%{cheapest_booster: booster} = rows, paths) do
    "Booster od **#{Format.price(booster.price)}** w #{shop_label(rows, booster.shop)}" <>
      delivery_clause(rows.delivery_from) <>
      ". Pozostałe sklepy znajdziesz na " <>
      ArticleText.link("liście sklepów", paths.shops) <> "."
  end

  defp delivery_clause(%Decimal{} = price),
    do: "; dostawa w polskich sklepach kosztuje od #{Format.price(price)}"

  defp delivery_clause(_unknown), do: ""

  defp shop_label(rows, key) do
    case Enum.find(rows.shops, &(&1.key == key)) do
      %{name: name} -> name
      nil -> Shops.name(key)
    end
  end

  # The chains' figure: today's leaflet deals. A day without one says what the
  # channel does owe the reader instead of advertising the gap: the shelf is
  # whatever the delivery brought, and the return right is the chain's own.
  defp retail_fact([]) do
    "Zwrot w sklepie zależy od sieci, nie od ustawy."
  end

  defp retail_fact(deals) do
    count = length(deals)

    "W gazetkach sieci jest dziś **#{Format.number(count)} " <>
      ArticleText.plural(count, ["oferta", "oferty", "ofert"]) <>
      "**; ceny obowiązują do końca promocji."
  end

  # The single cards' figure: every card a shop has in stock today, counted by
  # the cards list, and the Trustee guide those cards' platform uses.
  defp cards_fact(count, paths) do
    "Zanim kupisz, porównaj cenę ze sklepami: mają dziś na stanie " <>
      ArticleText.link(
        Format.number(count) <> " " <> ArticleText.plural(count, ["kartę", "karty", "kart"]),
        paths.cards
      ) <>
      ". **Przy śledzonej przesyłce** pieniądze czekają w Trustee, aż potwierdzisz " <>
      "odbiór (" <> ArticleText.link("co chroni kupującego", paths.cardmarket) <> ")."
  end

  # The shops abroad: how many deliver to Poland and the lowest delivery among
  # them.
  defp abroad_fact(%{abroad: 0}, _paths) do
    "Dziś żaden sklep z zagranicy nie podaje ceny dostawy do Polski."
  end

  defp abroad_fact(%{abroad_shops: []} = rows, _paths) do
    "Do Polski wysyła **#{Format.number(rows.abroad)}** " <>
      abroad_noun(rows.abroad) <> ", ale ceny dostawy nie znamy."
  end

  defp abroad_fact(%{abroad: count, abroad_shops: [%{delivery: delivery} | _]} = rows, paths) do
    "Do Polski wysyła **#{Format.number(count)}** #{abroad_noun(count)}, " <>
      "dostawa od **#{Format.price(delivery)}** (" <>
      ArticleText.link("sklepy z zagranicy", paths.shops) <>
      ")." <>
      import_sentence(rows.abroad_shops, paths)
  end

  # A shop outside the EU sends a parcel through customs: the row says which
  # one, and the figure names the duty and the VAT it brings, unless the shop
  # has them in its price.
  defp import_sentence(shops, paths) do
    if Enum.any?(shops, &(&1.country not in @eu_countries and &1.key not in @import_prepaid)) do
      " Do zamówienia ze sklepu spoza UE doliczysz " <>
        ArticleText.link("cło i VAT", paths.abroad) <> "."
    else
      ""
    end
  end

  # 2. What is in stock today: the shops at home, the shops abroad, the singles.
  defp stock_section(rows, paths) do
    [
      {:h2, "Które sklepy mają dziś towar"},
      stock_lead(rows),
      shop_list(rows, paths),
      {:p, abroad_lead(rows)},
      abroad_list(rows, paths),
      {:note,
       "Polskie sklepy układamy według liczby produktów na stanie, zagraniczne od " <>
         "najtańszej dostawy do Polski."},
      singles(rows)
    ]
  end

  # The chip above the section names the shops that have stock, so the sentence
  # only appears when there is none to name.
  defp stock_lead(%{cheapest: nil, domestic: 0}) do
    {:p, "Dziś nie pokazujemy żadnego polskiego sklepu."}
  end

  defp stock_lead(%{cheapest: nil}) do
    {:p, "Dziś żaden polski sklep nie ma towaru na stanie."}
  end

  defp stock_lead(_rows), do: nil

  defp abroad_noun(count), do: ArticleText.plural(count, ["sklep", "sklepy", "sklepów"])

  @shown_shops 5

  # The shops with stock as table rows: a few fit a phone, and the rest wait
  # behind one link to the shops page. A row links its name to the shop.
  defp shop_list(rows, paths) do
    shown = Enum.take(rows.shops, @shown_shops)

    [
      {:compare_list,
       %{
         columns: ["Na stanie", "Dostawa"],
         rows:
           Enum.map(shown, fn row ->
             %{
               icon: :shop,
               name: row.name,
               url: row.url,
               line: free_line(row.free_from),
               cells: [stock_cell(row.in_stock), delivery_cell(row.delivery_from)]
             }
           end)
       }},
      more_shops(length(rows.shops) - length(shown), paths)
    ]
  end

  defp abroad_list(rows, paths) do
    shown = Enum.take(rows.abroad_shops, @shown_shops)

    [
      {:compare_list,
       %{
         columns: ["Dostawa do Polski"],
         rows:
           Enum.map(shown, fn row ->
             %{
               icon: :abroad,
               name: row.name,
               url: row.url,
               line: import_line(row),
               cells: [delivery_cell(row.delivery)]
             }
           end)
       }},
      more_shops(length(rows.abroad_shops) - length(shown), paths)
    ]
  end

  defp import_line(%{country: country}) when country in @eu_countries, do: nil
  defp import_line(%{key: key}) when key in @import_prepaid, do: "VAT i cło w cenie do 150 €"
  defp import_line(_shop), do: "spoza UE: cło i VAT"

  defp more_shops(0, _paths), do: nil

  defp more_shops(count, paths) do
    {:p,
     "Jeszcze #{Format.number(count)} #{abroad_noun(count)} znajdziesz na " <>
       ArticleText.link("liście wszystkich sklepów", paths.shops) <> "."}
  end

  defp stock_cell(count) do
    Format.number(count) <>
      " " <> ArticleText.plural(count, ["produkt", "produkty", "produktów"])
  end

  defp delivery_cell(nil), do: "ceny nie znamy"
  defp delivery_cell(%Decimal{} = price), do: "od " <> Format.price(price)

  defp free_line(nil), do: "progu darmowej dostawy nie znamy"
  defp free_line(%Decimal{} = price), do: "darmowa dostawa od " <> Format.price(price)

  defp abroad_lead(%{abroad_total: 0}) do
    "Dziś żaden sklep z zagranicy nie wysyła do Polski."
  end

  defp abroad_lead(%{abroad_shops: []} = rows) do
    "Do Polski " <>
      ArticleText.plural(rows.abroad_total, ["wysyła", "wysyłają", "wysyła"]) <>
      " " <>
      Format.number(rows.abroad_total) <>
      " " <>
      abroad_noun(rows.abroad_total) <>
      " z zagranicy, ale ich cen dostawy nie znamy albo nie umiemy przeliczyć na " <>
      "złote, więc ich nie porównujemy."
  end

  defp abroad_lead(rows) do
    "Do Polski " <>
      ArticleText.plural(rows.abroad, ["wysyła", "wysyłają", "wysyła"]) <>
      " też " <>
      Format.number(rows.abroad) <>
      " " <>
      abroad_noun(rows.abroad) <>
      " z zagranicy." <> abroad_unpriced(rows.unpriced_abroad)
  end

  defp abroad_unpriced(0), do: ""

  defp abroad_unpriced(1) do
    " U jednego z nich nie znamy ceny dostawy albo nie umiemy jej przeliczyć."
  end

  defp abroad_unpriced(count) do
    " U #{Format.number(count)} z nich nie znamy cen dostawy albo nie umiemy ich przeliczyć."
  end

  # No shop prices a single card today: the used-cards guide carries that
  # empty state and its answer, so this page adds nothing to it.
  defp singles(%{singles_count: 0}), do: nil

  defp singles(%{singles_names: [name]}) do
    {:p,
     "Z polskich sklepów **pojedyncze karty** ma dziś tylko " <>
       name <> ". Ceny zobaczysz na stronie każdej karty."}
  end

  defp singles(%{singles_names: names}) do
    {:p,
     "Z polskich sklepów **pojedyncze karty** mają dziś " <>
       Enum.join(names, ", ") <> ". Ceny zobaczysz na stronie każdej karty."}
  end

  # 3. One card against the packs that hold it, on the read's own example: the
  # newest set whose own pull rates are recorded, so the odds and the cost are
  # real. A page whose read has no such set renders no section at all.
  defp chase_section(nil, _paths, _prices), do: nil

  defp chase_section(chase, paths, prices) do
    [
      {:h2, "Kupić kartę czy szukać jej w boosterach"},
      {:p,
       "**Zanim kupisz box dla jednej karty, sprawdź, ile kosztuje ona sama.** Przykład " <>
         "z #{chase.set}, najnowszego zestawu, dla którego znamy szanse: " <>
         "#{chase.card.name} (#{Rarities.label(chase.card.rarity)}) trafia się średnio " <>
         "raz na **#{packs_count(chase.packs)}**."},
      chase_compare(chase),
      {:p, chase_note(chase)},
      booster_sentence(prices, paths)
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp chase_compare(%{card: card, booster: booster, packs: packs, cost: cost}) do
    {:compare,
     %{
       columns: ["Karta", "Booster", "Otwierasz, aż trafisz"],
       rows: [
         ["Co kupujesz", card_link(card), booster_link(booster), packs_sentence(packs)],
         [
           price_label(booster.basis),
           Format.price(card.price),
           Format.price(booster.price),
           Format.price(cost)
         ]
       ]
     }}
  end

  defp price_label(:abroad), do: "Cena"
  defp price_label(_domestic), do: "Cena bez dostawy"

  defp card_link(card) do
    ArticleText.link(card.name <> ", " <> card.number, card.path)
  end

  defp booster_link(booster), do: ArticleText.link(booster.name, booster.path)

  defp packs_sentence(packs), do: "średnio " <> packs_count(packs)

  defp packs_count(packs) do
    Format.number(packs) <> " " <> ArticleText.plural(packs, ["booster", "boostery", "boosterów"])
  end

  # The cost in words: on average the reader opens the stated number of packs
  # before the card comes, at a sum rounded the way a person says it; the
  # table above keeps the exact figure. Twice the average still misses the card
  # about one time in seven, so the sentence says so.
  defp chase_note(chase) do
    "Przy takich szansach otworzysz średnio #{packs_count(chase.packs)}, zanim ją " <>
      "trafisz, czyli po dzisiejszej cenie boostera około **#{spoken_price(chase.cost)}**. " <>
      "Możesz trafić ją w pierwszym boosterze, a możesz nie mieć jej nawet po " <>
      "#{Format.number(chase.packs * 2)} boosterach. Sama karta kosztuje " <>
      "**#{Format.price(chase.card.price)}**: jeśli chcesz właśnie ją, kup ją, a boostery " <>
      "otwieraj dla samego otwierania. " <> prices_basis(chase.booster.basis)
  end

  defp prices_basis(:abroad) do
    "Cena karty to trend Cardmarketu bez dostawy, boostera — najtańsza oferta sklepu " <>
      "z zagranicy, z dostawą do Polski."
  end

  defp prices_basis(_domestic) do
    "Cena karty to trend Cardmarketu, boostera — najtańsza oferta polskiego sklepu; " <>
      "obie bez dostawy."
  end

  defp spoken_price(%Decimal{} = price) do
    step =
      cond do
        Decimal.compare(price, 1000) != :lt -> 100
        Decimal.compare(price, 100) != :lt -> 10
        true -> 1
      end

    rounded = price |> Decimal.div(step) |> Decimal.round(0) |> Decimal.mult(step)
    Format.number(Decimal.to_integer(rounded)) <> " zł"
  end

  # The price per booster of every kind whose contents the catalogue knows, as
  # one sentence under the chase comparison: a section of its own drew bars for
  # numbers the catalogue does not have yet, so the sentence carries them.
  defp booster_sentence(%{products: tiles}, paths) do
    priced = Enum.filter(tiles, &(&1.boosters && &1.boosters > 0))

    case per_booster_text(priced) do
      nil ->
        nil

      text ->
        {:p,
         text <>
           " Czym się różnią te produkty, przeczytasz w " <>
           ArticleText.link("Ile kosztuje booster Pokémon", paths.boosters) <> "."}
    end
  end

  # Only a kind whose contents the catalogue knows gives a per-booster price
  # worth comparing: a page that knows nothing but the booster's own price has
  # no comparison to make, so nothing is printed.
  defp per_booster_text([]), do: nil

  defp per_booster_text([%{kind: :booster}]), do: nil

  defp per_booster_text([tile]) do
    "W #{kind_label(tile.kind, tile.name)} za #{Format.price(tile.price)} jeden booster " <>
      "wychodzi #{Format.price(per_booster(tile))}."
  end

  defp per_booster_text(tiles) do
    "Tyle wychodzi jeden booster w większym produkcie: " <>
      Enum.map_join(tiles, ", ", fn tile ->
        "#{kind_label(tile.kind, tile.name)} #{Format.price(per_booster(tile))}"
      end) <> "."
  end

  defp per_booster(tile), do: Decimal.div(tile.price, Decimal.new(tile.boosters))

  defp kind_label(kind, name) do
    case kind do
      :booster -> "Booster"
      :booster_bundle -> "Booster Bundle"
      :elite_trainer_box -> "Elite Trainer Box"
      :booster_box -> "Booster Box"
      _other -> name
    end
  end

  # 4. How to compare an offer: four steps and the basket they add up to.
  defp offer_section(%{rows: rows, basket: basket}) do
    [
      {:h2, "Jak porównać ofertę, żeby nie przepłacić na dostawie"},
      {:marks,
       [
         %{
           icon: :price,
           title: "Porównuj ceny z dostawą",
           text: "Sklep musi podać koszt dostawy, zanim zapłacisz."
         },
         %{icon: :truck, title: "Sprawdź próg darmowej dostawy", text: free_step(rows)},
         %{
           icon: :basket,
           title: "Policz oba koszyki",
           text:
             "Zamówienie z dwóch sklepów to dwie dostawy. Jeden sklep może wyjść taniej, " <>
               "nawet jeśli produkt jest w nim o kilka złotych droższy."
         },
         %{
           icon: :calendar,
           title: "Przedsprzedaż licz osobno",
           text:
             "W przedsprzedaży płacisz za towar, którego sklep jeszcze nie ma, więc nie " <>
               "porównuj tej ceny z towarem na stanie."
         }
       ]}
    ] ++ basket_blocks(basket, rows.today) ++ delivery_lessons(basket)
  end

  # The basket as the sum a reader pays: the booster, its own shop's delivery
  # and the total.
  defp basket_blocks(nil, _today), do: []

  defp basket_blocks(%{product: product, price: price, shop: shop, total: total}, today) do
    [
      {:basket,
       %{
         rows: [
           %{
             label: "Booster",
             value: Format.price(price),
             note: "#{product} — #{shop.name}"
           },
           %{
             label: "Dostawa",
             value: Format.price(shop.delivery_from),
             note: "najtańsza wysyłka z cennika sklepu"
           }
         ],
         total: %{label: "Razem", value: Format.price(total)},
         caption:
           "Ceny z #{Format.date(today)}: najtańszy z dostawą booster z nowych zestawów " <>
             "w polskim sklepie, którego cenę dostawy znamy."
       }}
    ]
  end

  # The basket's payoff, and only when the arithmetic earns it: a delivery
  # above half the product's price doubles what one booster costs.
  defp delivery_lessons(nil), do: []

  defp delivery_lessons(%{price: price, shop: %{delivery_from: delivery}}) do
    if Decimal.compare(delivery, Decimal.div(price, 2)) == :gt do
      [
        {:p,
         "W tym koszyku sama dostawa kosztuje ponad pół boostera. Pojedynczy booster kup " <>
           "więc na miejscu, a przez internet zamawiaj tyle, żeby dobić do darmowej dostawy."}
      ]
    else
      []
    end
  end

  defp free_step(%{free_from: nil}) do
    "Próg znajdziesz w cenniku dostawy sklepu."
  end

  defp free_step(%{free_from: %Decimal{} = free}) do
    "Najniższy w polskich sklepach to dziś #{Format.price(free)}. Jeśli do progu " <>
      "brakuje ci kilku złotych, dorzuć coś, co i tak kupisz."
  end

  # 5. A shop nobody knows: the four checks before the first transfer.
  defp unknown_shop_section do
    [
      {:h2, "Nieznany sklep: co sprawdzić przed zapłatą"},
      {:marks,
       [
         %{
           icon: :document,
           title: "Firma i rejestr",
           text:
             "Sklep musi podać nazwę firmy i numer, pod którym jest zarejestrowana, w " <>
               "praktyce NIP albo KRS. Jednoosobową działalność sprawdzisz w CEIDG, spółkę " <>
               "w KRS."
         },
         %{
           icon: :calendar,
           title: "Termin realizacji",
           text:
             "Sklep musi go podać, zanim złożysz zamówienie. Szukaj konkretnego terminu, " <>
               "nie słowa „szybko”."
         },
         %{
           icon: :card,
           title: "Płatność",
           text:
             "**Nasza rada: płać przez platformę, która chroni kupującego.** Allegro może " <>
               "oddać ci do 20 000 zł, gdy sprzedający nie rozwiąże problemu, a Cardmarket " <>
               "przy śledzonej przesyłce trzyma pieniądze do potwierdzenia odbioru. Zwykły " <>
               "przelew do nieznanego sklepu takiej ochrony nie ma."
         },
         %{
           icon: :parcel,
           title: "Gdy paczka nie przyjdzie",
           text:
             "Sklep ma 30 dni od zawarcia umowy, żeby wydać ci towar, chyba że umówiliście " <>
               "się inaczej. Jeśli nie zdąży, wyznacz mu dodatkowy termin; gdy i ten minie, " <>
               "możesz odstąpić od umowy. Na reklamację musi odpowiedzieć w 14 dni, a jeśli " <>
               "milczy, reklamacja jest uznana. Za paczkę w drodze odpowiada sklep, chyba że " <>
               "przewoźnika wybrałeś sam."
         }
       ]}
    ]
  end

  # 6. A sealed box and an opened one: the same right, a different amount back.
  defp return_section do
    [
      {:h2, "Zwrot boxa: zafoliowanego i otwartego"},
      {:p,
       "**Box kupiony przez internet możesz zwrócić bez podawania przyczyny.** Na " <>
         "odstąpienie od umowy masz 14 dni od otrzymania paczki, a od złożenia oświadczenia " <>
         "kolejne 14 dni na odesłanie. Odesłanie opłacasz ty, chyba że sklep zgodził się za " <>
         "nie zapłacić albo nie uprzedził cię, że to twój koszt."},
      {:diagram,
       %{
         kind: :sealed_pair,
         numbered: false,
         title: "Box zafoliowany i otwarty",
         description: "Po lewej box w folii, po prawej otwarty, z wyjętymi boosterami.",
         callouts: [],
         labels: ["zafoliowany", "otwarty"]
       }},
      {:p,
       "**Otwarty box też zwrócisz, ale sklep może obniżyć kwotę zwrotu.** Towar wolno ci " <>
         "obejrzeć tak, jak w sklepie stacjonarnym. Otwarcie boosterów to już korzystanie " <>
         "z towaru i za spadek jego wartości odpowiadasz ty, więc zanim otworzysz, przeczytaj, " <>
         "co sklep pisze o otwartych produktach. Ustawa wyłącza zwrot towaru, którego po " <>
         "otwarciu nie można oddać ze względu na zdrowie lub higienę: UOKiK podaje przykład " <>
         "soczewek kontaktowych, a kart nie wymienia. Sklep musi uprzedzić, kiedy zwrot nie " <>
         "przysługuje. Jeśli nie poinformował cię o prawie odstąpienia, nie odpowiadasz za " <>
         "spadek wartości towaru."}
    ]
  end

  # 7. A pre-order's calendar (only while a premiere is still ahead), the
  # reprint note, and today's leaflets when there are any.
  defp preorder_section(data) do
    [
      {:h2, preorder_title(data.retail)},
      {:p,
       "**W przedsprzedaży płacisz za towar, którego sklep jeszcze nie ma.** Jeśli karty " <>
         "są ci potrzebne na konkretny dzień, sprawdź datę premiery i termin realizacji. " <>
         "Data podana w przedsprzedaży to termin, na który się umówiliście: gdy minie, wyznacz sklepowi " <>
         "dodatkowy, a jeśli i wtedy nic nie przyjdzie, możesz odstąpić od umowy."},
      timeline(%{set: data.prices.newest, premiere: data.premiere}),
      {:p,
       "**Dodruki.** W notatce zaktualizowanej 26 maja 2026 wydawca pisze, że przez bardzo " <>
         "duży popyt części produktów brakuje, i że dodrukowuje je „tak szybko, jak to " <>
         "możliwe i z maksymalną wydajnością”. To zapowiedź, nie termin. Zanim przepłacisz, " <>
         "sprawdź na stronie produktu, jak zmieniała się jego cena przez ostatnie 30 dni."},
      retail(data.retail)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp preorder_title([]), do: "Przedsprzedaż i dodruki"
  defp preorder_title(_deals), do: "Przedsprzedaż, dodruki i gazetki"

  defp timeline(%{premiere: nil}), do: nil

  defp timeline(%{set: set, premiere: %Date{} = premiere}) do
    {:timeline,
     %{
       title: "Przedsprzedaż krok po kroku",
       legend: [
         %{state: :pay, label: "płacisz"},
         %{state: :hold, label: "pieniądze czekają"},
         %{state: :back, label: "możesz zwrócić"}
       ],
       paths: [
         %{
           label: "#{set || "Nowy zestaw"} w przedsprzedaży",
           steps: [
             %{
               when: "Dziś",
               text: "Zamawiasz i płacisz, choć kart jeszcze nie ma w sprzedaży.",
               state: :pay
             },
             %{
               when: premiere_label(premiere),
               text: "Premiera zestawu.",
               state: :hold
             },
             %{
               when: "Wysyłka",
               text: "Sklep wysyła zamówienie w terminie, który podał przed zakupem.",
               state: :hold
             },
             %{
               when: "14 dni",
               text: "Od otrzymania paczki masz 14 dni na odstąpienie.",
               state: :back
             }
           ]
         }
       ]
     }}
  end

  defp premiere_label(%Date{} = date), do: Format.date(date)

  # No current leaflet deal means no leaflet block: the heading loses the word
  # rather than the section advertising a gap.
  defp retail([]), do: nil

  defp retail(deals) do
    [
      {:p, "**Gazetki sieci.** Te ceny obowiązują tylko do końca promocji."},
      {:cases,
       %{
         cases:
           Enum.map(deals, fn deal ->
             %{
               title: deal.chain,
               tone: :b,
               lines: [
                 %{label: "Produkt", text: deal.title, literal?: true},
                 %{label: "Cena", text: "**#{Format.price(deal.price)}**"},
                 %{label: "Kiedy", text: until_sentence(deal)},
                 %{label: "Gazetka", text: ArticleText.link("zobacz gazetkę", deal.source_url)}
               ]
             }
           end)
       }}
    ]
  end

  defp until_sentence(%{starts_on: starts, ends_on: nil}), do: "od #{Format.date(starts)}"

  defp until_sentence(%{starts_on: starts, ends_on: ends}) do
    "od #{Format.date(starts)} do #{Format.date(ends)}"
  end

  # The day every source below was read, so the list names its own date
  # rather than the day the page happens to render.
  defp sources_read, do: "14 grudnia 2026"

  defp sources do
    [
      {"Ustawa o prawach konsumenta, Dz.U. 2026 poz. 1244",
       "https://isap.sejm.gov.pl/isap.nsf/download.xsp/WDU20260001244/T/D20261244L.pdf"},
      {"UOKiK, Prawo odstąpienia od umowy",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/"},
      {"UOKiK, Wyłączenia prawa do odstąpienia",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/wylaczenia-prawa-do-odstapienia/"},
      {"UOKiK, Koszty odstąpienia",
       "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/koszty/"},
      {"UOKiK, Wydanie towaru",
       "https://prawakonsumenta.uokik.gov.pl/prawa-ogolne/wydanie-towaru/"},
      {"UOKiK, Odpowiedzialność za przesyłkę",
       "https://prawakonsumenta.uokik.gov.pl/prawa-ogolne/odpowiedzialnosc-sprzedawcy-za-przesylke/"},
      {"UOKiK, Sprzedaż poza lokalem i na odległość",
       "https://prawakonsumenta.uokik.gov.pl/prawo-do-informacji/sprzedaz-poza-lokalem-i-na-odleglosc/"},
      {"Allegro, Jak działa Allegro Ochrona Kupujących",
       "https://allegro.pl/pomoc/dla-kupujacych/allegro-ochrona-kupujacych/jak-dziala-allegro-ochrona-kupujacych-qzdAg2Klbsl"},
      {"CEIDG, przeglądanie wpisów",
       "https://aplikacja.ceidg.gov.pl/CEIDG/CEIDG.Public.UI/Search.aspx"},
      {"Ministerstwo Sprawiedliwości, Krajowy Rejestr Sądowy",
       "https://www.gov.pl/web/sprawiedliwosc/krajowy-rejestr-sadowy"},
      {"Biznes.gov.pl, wpis do CEIDG czy KRS", "https://www.biznes.gov.pl/pl/portal/00116"},
      {"Play! Pokémon", "https://play.pokemon.com/en-us/"},
      {"Play! Pokémon, lokalne turnieje TCG",
       "https://play.pokemon.com/en-us/local-tournaments/tcg/"},
      {"Your Europe, Zwrot towarów i prawo do odstąpienia od umowy",
       "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_pl.htm"},
      {"Pokémon Support, Update on Pokémon TCG Product Availability",
       "https://support.pokemon.com/hc/en-us/articles/360056644571-Update-on-Pok%C3%A9mon-Trading-Card-Game-Product-Availability"}
    ]
  end
end
