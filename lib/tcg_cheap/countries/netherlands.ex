defmodule TcgCheap.Countries.Netherlands do
  @moduledoc """
  The Netherlands: the guide's region `/nl/` in euro, and the words that name
  it (`TcgCheap.Country`).
  """

  @behaviour TcgCheap.Country
  @behaviour TcgCheapWeb.RegionText

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl TcgCheap.Country
  def code, do: "NL"

  @impl TcgCheap.Country
  def shipped_from, do: dgettext("netherlands", "wysyłka z Holandii")

  @impl TcgCheap.Country
  def delivered_from, do: dgettext("netherlands", "z wysyłką z Holandii")

  @impl TcgCheap.Country
  def region do
    %{
      code: "nl",
      currency: "EUR",
      currency_symbol: "€",
      decimals: 2,
      bands: [0, "0.25", "0.5", 1, 2, 5, 10, 20, 50, 100, 200, 500],
      language: "nl",
      hreflang: "nl-NL",
      popular_languages: [],
      # Cheaper domestic/German total Prices including packaging, checked 2026-11-20:
      # https://help.cardmarket.com/en/ShippingCosts
      # German Standardbrief through €25, then domestic parcel methods; the
      # final tiers are insured-courier estimates, not fixed courier quotes.
      cardmarket_letter_tiers: [
        {Decimal.new("25"), Decimal.new("1.55"), :letter},
        {Decimal.new("200"), Decimal.new("6.20"), :tracked_parcel},
        {Decimal.new("500"), Decimal.new("13.55"), :tracked_parcel},
        {Decimal.new("5500"), Decimal.new("18.15"), :insured_parcel},
        {Decimal.new("10000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("20000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("150000"), Decimal.new("150.00"), :insured_courier_estimate}
      ],
      # Cheapest tracked parcel from Germany up to 2 kg: DHL Paket Online.
      cardmarket_shipping_eur: Decimal.new("15.49"),
      slugs: %{products: "producten", expansions: "sets", cards: "kaarten"},
      pages: %{scanner: "scanner", graded_cards: "gegradeerde-kaarten", shops: "winkels"}
    }
  end

  @impl TcgCheapWeb.RegionText
  def name, do: dgettext("netherlands", "Holandia")

  @impl TcgCheapWeb.RegionText
  def hint, do: dgettext("netherlands", "Wygląda na to, że jesteś w Holandii.")

  @impl TcgCheapWeb.RegionText
  def hint_switch, do: dgettext("netherlands", "Przejdź do wersji holenderskiej")

  @impl TcgCheapWeb.RegionText
  def location_outside,
    do: dgettext("netherlands", "Ta lokalizacja jest poza Holandią. Wpisz miejscowość.")

  @impl TcgCheapWeb.RegionText
  def town_example, do: dgettext("netherlands", "np. Utrecht")

  @impl TcgCheapWeb.RegionText
  def home_description,
    do:
      dgettext(
        "netherlands",
        "Porównaj ceny Pokémon TCG w holenderskich sklepach i w sklepach wysyłających do Holandii. Sprawdź oferty boosterów, ETB i boxów, historię cen i czy warto kupić teraz."
      )

  @impl TcgCheapWeb.RegionText
  def social_promise,
    do:
      dgettext(
        "netherlands",
        "Ceny Pokémon TCG w holenderskich sklepach i w sklepach wysyłających do Holandii, sprawdzane codziennie."
      )

  @impl TcgCheapWeb.RegionText
  def products_promise,
    do:
      dgettext(
        "netherlands",
        "Najtańsze oferty Pokémon TCG w holenderskich sklepach i w sklepach wysyłających do Holandii."
      )

  @impl TcgCheapWeb.RegionText
  def cards_answer,
    do:
      dgettext(
        "netherlands",
        "Angielskie karty Pokémon TCG w holenderskich sklepach i w sklepach wysyłających do Holandii."
      )

  @impl TcgCheapWeb.RegionText
  def cards_title, do: dgettext("netherlands", "Ceny kart Pokémon TCG w Holandii")

  @impl TcgCheapWeb.RegionText
  def card_title(card),
    do: dgettext("netherlands", "%{card} – cena karty Pokémon w Holandii", card: card)

  @impl TcgCheapWeb.RegionText
  def card_description(name, number, price),
    do:
      dgettext(
        "netherlands",
        "%{name} %{number}: od %{price} w holenderskich sklepach i w sklepach wysyłających do Holandii.",
        name: name,
        number: number,
        price: price
      )

  @impl TcgCheapWeb.RegionText
  def cards_in_stock(cards),
    do:
      dgettext(
        "netherlands",
        "Angielskie karty Pokémon TCG w holenderskich sklepach i w sklepach wysyłających do Holandii: %{cards} na stanie.",
        cards: cards
      )

  @impl TcgCheapWeb.RegionText
  def card_unavailable, do: dgettext("netherlands", "Brak w holenderskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_delivering,
    do: dgettext("netherlands", "Brak w sklepach wysyłających do Holandii")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_note,
    do: dgettext("netherlands", "Brak na stanie w holenderskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_method,
    do:
      dgettext(
        "netherlands",
        "Porównujemy najtańszą ofertę z ceną na Cardmarket z wysyłką: według niej sklepy wyceniają karty. Dobra cena jest co najmniej 5% niższa od niej i od samej ceny na Cardmarket bez wysyłki, normalna – najwyżej 10% wyższa od ceny z wysyłką, wyższa – drogo. Ceny holenderskich sklepów są bez dostawy, zagranicznych – z wysyłką do Holandii."
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_card_delivery, do: dgettext("netherlands", "z wysyłką do Holandii")

  @impl TcgCheapWeb.RegionText
  def singles_prices_note,
    do:
      dgettext(
        "netherlands",
        "Ceny bez dostawy, poza oznaczonymi „z wysyłką”."
      )

  @impl TcgCheapWeb.RegionText
  def expansion_fallback(expansion),
    do:
      dgettext(
        "netherlands",
        "%{expansion}: porównaj ceny boosterów, ETB, boxów i kolekcji w holenderskich sklepach i w sklepach wysyłających do Holandii.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def booster_out_of_stock(expansion),
    do:
      dgettext(
        "netherlands",
        "Boostera %{expansion} żaden holenderski sklep ani sklep wysyłający do Holandii nie ma teraz na stanie.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def product_out_of_stock(name),
    do:
      dgettext(
        "netherlands",
        "%{name}: teraz żaden holenderski sklep ani sklep wysyłający do Holandii nie ma tego produktu na stanie.",
        name: name
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_delivery, do: dgettext("netherlands", "z wysyłką z Niemiec")

  @impl TcgCheapWeb.RegionText
  def list_prices_note,
    do: dgettext("netherlands", "Ceny ze sklepów z zagranicy są z wysyłką do Holandii.")

  @impl TcgCheapWeb.RegionText
  def foreign_shops_note,
    do:
      dgettext(
        "netherlands",
        "Cena sklepu z zagranicy to ta, którą sklep podaje kupującym z Holandii. Ceny w innej walucie niż euro przeliczamy po dziennych kursach NBP. Strona sklepu może być w innym języku."
      )

  @impl TcgCheapWeb.RegionText
  def markdown_method(window),
    do: %{
      prices:
        dgettext(
          "netherlands",
          "Ceny pochodzą z publicznych list produktów sklepów, pobieranych raz dziennie, i są w euro. Ceny holenderskich sklepów nie obejmują dostawy, a sklepów za granicą obejmują wysyłkę do Holandii."
        ),
      good_price:
        dgettext(
          "netherlands",
          "Dobra cena to najwyżej 95% typowej, normalna najwyżej 110%, powyżej jest drogo. Dobra cena musi też być najwyżej 95% zwykłej ceny produktu z ostatnich %{window} dni i trendu Cardmarket w euro z przesyłką z Niemiec, gdy są znane.",
          window: window
        ),
      few_shops:
        dgettext(
          "netherlands",
          "Przy mniej niż trzech sklepach oceniamy cenę względem trendu Cardmarket z wysyłką w euro; gdy Cardmarket nie podaje ceny, oceny nie wystawiamy."
        )
    }

  @impl TcgCheapWeb.RegionText
  def shop_prices_note(shipping),
    do:
      dgettext(
        "netherlands",
        "Ceny holenderskich sklepów są bez wysyłki, a sklepów z zagranicy – z wysyłką do Holandii. Do Cardmarket doliczamy %{shipping} za paczkę z Niemiec.",
        shipping: shipping
      )

  @impl TcgCheapWeb.RegionText
  def shops_title, do: dgettext("netherlands", "Sklepy i dostawa w Holandii")

  @impl TcgCheapWeb.RegionText
  def shops_seo_title,
    do: dgettext("netherlands", "Sklepy z Pokémon TCG i ceny dostawy w Holandii")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_title, do: dgettext("netherlands", "Sklepy w Holandii")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_column,
    do: dgettext("netherlands", "W sklepie w Holandii (cena bez dostawy, sklep)")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_title, do: dgettext("netherlands", "Sklepy z zagranicy z dostawą do Holandii")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_count(count),
    do:
      dgettext("netherlands", "Sklepy z zagranicy z dostawą do Holandii: %{count}.", count: count)

  @impl TcgCheapWeb.RegionText
  def shops_abroad_note,
    do:
      dgettext(
        "netherlands",
        "Liczby to produkty z ostatniego sprawdzenia sklepu; nie wszystkie muszą być dostępne z dostawą do Holandii."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_shops, do: dgettext("netherlands", "Nie znamy jeszcze sklepów w Holandii.")

  @impl TcgCheapWeb.RegionText
  def shops_no_stock,
    do: dgettext("netherlands", "Dziś żaden sklep w Holandii nie ma sealed produktu na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_no_abroad,
    do: dgettext("netherlands", "Żaden znany nam sklep z zagranicy nie dostarcza do Holandii.")

  @impl TcgCheapWeb.RegionText
  def shops_none_in_stock,
    do: dgettext("netherlands", "Dziś żaden sklep w Holandii nie ma nic na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_short, do: dgettext("netherlands", "W Holandii")
end
