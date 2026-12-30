defmodule TcgCheap.Countries.Poland do
  @moduledoc """
  Poland: the guide's first region, `/pl/` in złoty, and the words that
  name it (`TcgCheap.Country`). Only Poland's market has the parts that
  read Polish data: singles from shops, retail chain deals, the banners
  above the lists and a set's most valuable cards.
  """

  @behaviour TcgCheap.Country
  @behaviour TcgCheapWeb.RegionText

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl TcgCheap.Country
  def code, do: "PL"

  @impl TcgCheap.Country
  def shipped_from, do: dgettext("poland", "wysyłka z Polski")

  @impl TcgCheap.Country
  def delivered_from, do: dgettext("poland", "z wysyłką z Polski")

  @impl TcgCheap.Country
  def region do
    %{
      code: "pl",
      currency: "PLN",
      currency_symbol: "zł",
      decimals: 2,
      bands: [0, 1, 2, 5, 10, 20, 50, 100, 200, 500, 1000],
      language: "pl",
      hreflang: "pl-PL",
      # Ukrainian, once the guide renders it: Poland's largest minority.
      popular_languages: ["uk"],
      # Cheaper domestic/German total Prices including packaging, checked 2026-11-20:
      # https://help.cardmarket.com/en/ShippingCosts
      # German Standardbrief through €25, then the domestic ladder; the final
      # tiers are Cardmarket's insured-courier estimates, not fixed courier quotes.
      cardmarket_letter_tiers: [
        {Decimal.new("25"), Decimal.new("1.55"), :letter},
        {Decimal.new("100"), Decimal.new("2.79"), :tracked_letter},
        {Decimal.new("300"), Decimal.new("4.80"), :tracked_parcel},
        {Decimal.new("500"), Decimal.new("17.28"), :insured_parcel},
        {Decimal.new("1000"), Decimal.new("28.89"), :insured_parcel},
        {Decimal.new("2500"), Decimal.new("35.62"), :insured_courier_estimate},
        {Decimal.new("5000"), Decimal.new("35.62"), :insured_courier_estimate},
        {Decimal.new("10000"), Decimal.new("35.62"), :insured_courier_estimate},
        {Decimal.new("20000"), Decimal.new("35.62"), :insured_courier_estimate},
        {Decimal.new("150000"), Decimal.new("35.62"), :insured_courier_estimate}
      ],
      # Cheapest tracked parcel from Germany up to 2 kg: DHL Paket Online.
      cardmarket_shipping_eur: Decimal.new("15.49"),
      slugs: %{products: "produkty", expansions: "rozszerzenia", cards: "karty"},
      # Polish articles are reachable by their slugs but stay out of the menus,
      # so the home page keeps the three guides it always had. The ones below,
      # today every article Poland has, are released to search and to the
      # sitemap; a new one stays `noindex` until it is named here.
      articles_listed: false,
      articles_indexed: [
        :where_to_buy,
        :where_to_sell,
        :buying_abroad,
        :cardmarket_guarantee,
        :second_hand,
        :grading,
        :bulk,
        :card_languages,
        :buying_safely,
        :expensive_products,
        :fakes,
        :gift_guide,
        :shipping_cards,
        :sold_out,
        :releases
      ],
      pages: %{
        booster_prices: "ile-kosztuje-booster-pokemon",
        expensive_cards: "najdrozsze-karty-pokemon",
        card_value: "jak-sprawdzic-wartosc-karty-pokemon",
        bot: "bot",
        scanner: "skaner",
        graded_cards: "karty-gradowane",
        deck_price: "cena-talii",
        shops: "sklepy"
      }
    }
  end

  @impl TcgCheapWeb.RegionText
  def name, do: dgettext("poland", "Polska")

  @impl TcgCheapWeb.RegionText
  def hint, do: dgettext("poland", "Wygląda na to, że jesteś w Polsce.")

  @impl TcgCheapWeb.RegionText
  def hint_switch, do: dgettext("poland", "Przejdź do wersji polskiej")

  @impl TcgCheapWeb.RegionText
  def location_outside,
    do: dgettext("poland", "Ta lokalizacja jest poza Polską. Wpisz miejscowość.")

  @impl TcgCheapWeb.RegionText
  def town_example, do: dgettext("poland", "np. Gdańsk")

  @impl TcgCheapWeb.RegionText
  def home_description,
    do:
      dgettext(
        "poland",
        "Porównaj ceny Pokémon TCG w sklepach wysyłających do Polski. Sprawdź oferty boosterów, ETB, boxów i angielskich kart, historię cen i czy warto kupić teraz."
      )

  @impl TcgCheapWeb.RegionText
  def social_promise,
    do:
      dgettext(
        "poland",
        "Ceny Pokémon TCG ze sklepów wysyłających do Polski, sprawdzane codziennie."
      )

  @impl TcgCheapWeb.RegionText
  def products_promise,
    do: dgettext("poland", "Najtańsze oferty Pokémon TCG w sklepach wysyłających do Polski.")

  @impl TcgCheapWeb.RegionText
  def cards_answer,
    do: dgettext("poland", "Angielskie karty Pokémon TCG w sklepach wysyłających do Polski.")

  @impl TcgCheapWeb.RegionText
  def cards_title, do: dgettext("poland", "Ceny kart Pokémon TCG w Polsce")

  @impl TcgCheapWeb.RegionText
  def card_title(card),
    do: dgettext("poland", "%{card} – cena karty Pokémon w Polsce", card: card)

  @impl TcgCheapWeb.RegionText
  def card_description(name, number, price),
    do:
      dgettext("poland", "%{name} %{number}: od %{price} z wysyłką do Polski.",
        name: name,
        number: number,
        price: price
      )

  @impl TcgCheapWeb.RegionText
  def cards_in_stock(cards),
    do:
      dgettext(
        "poland",
        "Angielskie karty Pokémon TCG w sklepach wysyłających do Polski: %{cards} na stanie.",
        cards: cards
      )

  @impl TcgCheapWeb.RegionText
  def card_unavailable, do: dgettext("poland", "Brak w sklepach wysyłających do Polski")

  @impl TcgCheapWeb.RegionText
  def card_method,
    do:
      dgettext(
        "poland",
        "Porównujemy najtańszą ofertę z ceną na Cardmarket z wysyłką: według niej sklepy wyceniają karty. Dobra cena jest co najmniej 5% niższa od niej i od samej ceny na Cardmarket bez wysyłki, normalna – najwyżej 10% wyższa od ceny z wysyłką, wyższa – drogo. Ceny polskich sklepów są bez dostawy, zagranicznych z wysyłką."
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_card_delivery, do: dgettext("poland", "z wysyłką do Polski")

  @impl TcgCheapWeb.RegionText
  def singles_prices_note,
    do:
      dgettext(
        "poland",
        "Ceny bez dostawy, poza oznaczonymi „z wysyłką”."
      )

  @impl TcgCheapWeb.RegionText
  def expansion_fallback(expansion),
    do:
      dgettext(
        "poland",
        "%{expansion}: porównaj ceny boosterów, ETB, boxów i kolekcji w sklepach wysyłających do Polski.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def booster_out_of_stock(expansion),
    do:
      dgettext(
        "poland",
        "Boostera %{expansion} żaden sklep wysyłający do Polski nie ma teraz na stanie.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def product_out_of_stock(name),
    do:
      dgettext(
        "poland",
        "%{name}: teraz żaden sklep wysyłający do Polski nie ma tego produktu na stanie.",
        name: name
      )

  # The parcel was checked for Poland.
  @impl TcgCheapWeb.RegionText
  def cardmarket_delivery, do: dgettext("poland", "z wysyłką do Polski")

  # The rows say it beside each shop abroad.
  @impl TcgCheapWeb.RegionText
  def list_prices_note, do: nil

  @impl TcgCheapWeb.RegionText
  def foreign_shops_note, do: nil

  @impl TcgCheapWeb.RegionText
  def cardmarket_price_note, do: nil

  @impl TcgCheapWeb.RegionText
  def markdown_method(window),
    do: %{
      prices:
        "Ceny pochodzą z publicznych feedów produktowych sklepów, pobieranych raz dziennie. Ceny polskich sklepów nie obejmują dostawy, a sklepów za granicą obejmują wysyłkę do Polski.",
      good_price:
        "Dobra cena to najwyżej 95% typowej, normalna najwyżej 110%, powyżej jest drogo. Dobra cena musi też być najwyżej 95% zwykłej ceny produktu z ostatnich #{window} dni i trendu Cardmarket w złotych z przesyłką z Niemiec, gdy są znane.",
      few_shops:
        "Przy mniej niż trzech sklepach do porównania oceniamy cenę względem trendu Cardmarket z wysyłką w złotych; gdy Cardmarket nie podaje ceny, oceny nie wystawiamy."
    }

  @impl TcgCheapWeb.RegionText
  def shop_prices_note(shipping),
    do:
      dgettext(
        "poland",
        "Ceny polskich sklepów są bez wysyłki, a sklepów z zagranicy – z wysyłką do Polski. Do Cardmarket doliczamy %{shipping} za paczkę z Niemiec.",
        shipping: shipping
      )

  @impl TcgCheapWeb.RegionText
  def shops_title, do: dgettext("poland", "Sklepy i dostawa w Polsce")

  @impl TcgCheapWeb.RegionText
  def shops_seo_title, do: dgettext("poland", "Sklepy z Pokémon TCG i ceny dostawy w Polsce")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_title, do: dgettext("poland", "Sklepy w Polsce")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_column,
    do: dgettext("poland", "W sklepie w Polsce (cena bez dostawy, sklep)")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_title, do: dgettext("poland", "Sklepy z zagranicy z dostawą do Polski")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_count(count),
    do: dgettext("poland", "Sklepy z zagranicy z dostawą do Polski: %{count}.", count: count)

  @impl TcgCheapWeb.RegionText
  def shops_abroad_note,
    do:
      dgettext(
        "poland",
        "Liczby to produkty z ostatniego sprawdzenia sklepu; nie wszystkie muszą być dostępne z dostawą do Polski."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_shops, do: dgettext("poland", "Nie znamy jeszcze sklepów w Polsce.")

  @impl TcgCheapWeb.RegionText
  def shops_no_stock,
    do: dgettext("poland", "Dziś żaden sklep w Polsce nie ma sealed produktu na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_no_abroad,
    do: dgettext("poland", "Żaden znany nam sklep z zagranicy nie dostarcza do Polski.")

  @impl TcgCheapWeb.RegionText
  def shops_none_in_stock,
    do: dgettext("poland", "Dziś żaden sklep w Polsce nie ma nic na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_short, do: dgettext("poland", "W Polsce")
end
