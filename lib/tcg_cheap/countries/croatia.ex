defmodule TcgCheap.Countries.Croatia do
  @moduledoc """
  Croatia: the guide's region `/hr/` in euro, and the words that name it
  (`TcgCheap.Country`). Visitors from Bosnia and Herzegovina land here too
  (`visitors_from`), though no shop's delivery there is counted.
  """

  @behaviour TcgCheap.Country
  @behaviour TcgCheapWeb.RegionText

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl TcgCheap.Country
  def code, do: "HR"

  @impl TcgCheap.Country
  def shipped_from, do: dgettext("croatia", "wysyłka z Chorwacji")

  @impl TcgCheap.Country
  def delivered_from, do: dgettext("croatia", "z wysyłką z Chorwacji")

  @impl TcgCheap.Country
  def region do
    %{
      code: "hr",
      currency: "EUR",
      currency_symbol: "€",
      decimals: 2,
      bands: [0, "0.25", "0.5", 1, 2, 5, 10, 20, 50, 100, 200, 500],
      language: "hr",
      hreflang: "hr-HR",
      popular_languages: [],
      # Cheaper domestic/German total Prices including packaging, checked 2026-11-20:
      # https://help.cardmarket.com/en/ShippingCosts
      # Domestic letters except €300–€500 and above €1,500, where the German
      # insured parcel is cheaper; the final tiers are estimates, not fixed quotes.
      cardmarket_letter_tiers: [
        {Decimal.new("25"), Decimal.new("1.02"), :letter},
        {Decimal.new("75"), Decimal.new("2.75"), :tracked_letter},
        {Decimal.new("300"), Decimal.new("11.18"), :insured_letter},
        {Decimal.new("500"), Decimal.new("15.49"), :tracked_parcel},
        {Decimal.new("1000"), Decimal.new("19.18"), :insured_letter},
        {Decimal.new("1500"), Decimal.new("19.18"), :insured_letter},
        {Decimal.new("2000"), Decimal.new("46.49"), :insured_parcel},
        {Decimal.new("2500"), Decimal.new("88.20"), :insured_parcel},
        {Decimal.new("5000"), Decimal.new("122.00"), :insured_parcel},
        {Decimal.new("10000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("20000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("150000"), Decimal.new("150.00"), :insured_courier_estimate}
      ],
      # Cheapest tracked parcel from Germany up to 2 kg: DHL Paket Online.
      cardmarket_shipping_eur: Decimal.new("15.49"),
      slugs: %{products: "proizvodi", expansions: "setovi", cards: "karte"},
      pages: %{scanner: "skener", graded_cards: "ocijenjene-karte", shops: "trgovine"},
      # Bosnian visitors read Croatian; their own country has no region.
      visitors_from: ["BA"]
    }
  end

  @impl TcgCheapWeb.RegionText
  def name, do: dgettext("croatia", "Chorwacja")

  @impl TcgCheapWeb.RegionText
  def hint, do: dgettext("croatia", "Wygląda na to, że jesteś w Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def hint_switch, do: dgettext("croatia", "Przejdź do wersji chorwackiej")

  @impl TcgCheapWeb.RegionText
  def location_outside,
    do: dgettext("croatia", "Ta lokalizacja jest poza Chorwacją. Wpisz miejscowość.")

  @impl TcgCheapWeb.RegionText
  def town_example, do: dgettext("croatia", "np. Split")

  @impl TcgCheapWeb.RegionText
  def home_description,
    do:
      dgettext(
        "croatia",
        "Porównaj ceny Pokémon TCG w sklepach wysyłających do Chorwacji. Sprawdź oferty boosterów, ETB i boxów, historię cen i czy warto kupić teraz."
      )

  @impl TcgCheapWeb.RegionText
  def social_promise,
    do:
      dgettext(
        "croatia",
        "Ceny Pokémon TCG ze sklepów wysyłających do Chorwacji, sprawdzane codziennie."
      )

  @impl TcgCheapWeb.RegionText
  def products_promise,
    do: dgettext("croatia", "Najtańsze oferty Pokémon TCG w sklepach wysyłających do Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def cards_answer,
    do: dgettext("croatia", "Angielskie karty Pokémon TCG w sklepach wysyłających do Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def cards_title, do: dgettext("croatia", "Ceny kart Pokémon TCG w Chorwacji")

  @impl TcgCheapWeb.RegionText
  def card_title(card),
    do: dgettext("croatia", "%{card} – cena karty Pokémon w Chorwacji", card: card)

  @impl TcgCheapWeb.RegionText
  def card_description(name, number, price),
    do:
      dgettext("croatia", "%{name} %{number}: od %{price} w sklepach wysyłających do Chorwacji.",
        name: name,
        number: number,
        price: price
      )

  @impl TcgCheapWeb.RegionText
  def cards_in_stock(cards),
    do:
      dgettext(
        "croatia",
        "Angielskie karty Pokémon TCG w sklepach wysyłających do Chorwacji: %{cards} na stanie.",
        cards: cards
      )

  @impl TcgCheapWeb.RegionText
  def card_unavailable, do: dgettext("croatia", "Brak w chorwackich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_delivering,
    do: dgettext("croatia", "Brak w sklepach wysyłających do Chorwacji")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_note, do: dgettext("croatia", "Brak na stanie w chorwackich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_method,
    do:
      dgettext(
        "croatia",
        "Porównujemy najtańszą ofertę z ceną na Cardmarket z wysyłką: według niej sklepy wyceniają karty. Dobra cena jest co najmniej 5% niższa od niej i od samej ceny na Cardmarket bez wysyłki, normalna – najwyżej 10% wyższa od ceny z wysyłką, wyższa – drogo. Ceny chorwackich sklepów są bez dostawy, zagranicznych – z wysyłką do Chorwacji."
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_card_delivery, do: dgettext("croatia", "z wysyłką do Chorwacji")

  @impl TcgCheapWeb.RegionText
  def singles_prices_note,
    do: dgettext("croatia", "Ceny bez dostawy. Z zagranicy: z wysyłką do Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def expansion_fallback(expansion),
    do:
      dgettext(
        "croatia",
        "%{expansion}: porównaj ceny boosterów, ETB, boxów i kolekcji w sklepach wysyłających do Chorwacji.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def booster_out_of_stock(expansion),
    do:
      dgettext(
        "croatia",
        "Boostera %{expansion} żaden sklep wysyłający do Chorwacji nie ma teraz na stanie.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def product_out_of_stock(name),
    do:
      dgettext(
        "croatia",
        "%{name}: teraz żaden sklep wysyłający do Chorwacji nie ma tego produktu na stanie.",
        name: name
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_delivery, do: dgettext("croatia", "z wysyłką z Niemiec")

  @impl TcgCheapWeb.RegionText
  def list_prices_note,
    do: dgettext("croatia", "Ceny ze sklepów z zagranicy są z wysyłką do Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def foreign_shops_note,
    do:
      dgettext(
        "croatia",
        "Cena sklepu z zagranicy to ta, którą sklep podaje kupującym z Chorwacji. Ceny w innej walucie niż euro przeliczamy po dziennych kursach NBP. Strona sklepu może być w innym języku."
      )

  @impl TcgCheapWeb.RegionText
  def markdown_method(window),
    do: %{
      prices:
        dgettext(
          "croatia",
          "Ceny pochodzą z publicznych feedów produktowych sklepów, pobieranych raz dziennie, i są w euro. Ceny chorwackich sklepów nie obejmują dostawy, a sklepów za granicą obejmują wysyłkę do Chorwacji."
        ),
      good_price:
        dgettext(
          "croatia",
          "Dobra cena to najwyżej 95% typowej, normalna najwyżej 110%, powyżej jest drogo. Dobra cena musi też być najwyżej 95% zwykłej ceny produktu z ostatnich %{window} dni i trendu Cardmarket w euro z przesyłką z Niemiec, gdy są znane.",
          window: window
        ),
      few_shops:
        dgettext(
          "croatia",
          "Przy mniej niż trzech sklepach oceniamy cenę względem trendu Cardmarket z wysyłką w euro; gdy Cardmarket nie podaje ceny, oceny nie wystawiamy."
        )
    }

  @impl TcgCheapWeb.RegionText
  def shop_prices_note(shipping),
    do:
      dgettext(
        "croatia",
        "Ceny chorwackich sklepów są bez wysyłki, a sklepów z zagranicy – z wysyłką do Chorwacji. Do Cardmarket doliczamy %{shipping} za paczkę z Niemiec.",
        shipping: shipping
      )

  @impl TcgCheapWeb.RegionText
  def shops_title, do: dgettext("croatia", "Sklepy i dostawa w Chorwacji")

  @impl TcgCheapWeb.RegionText
  def shops_seo_title, do: dgettext("croatia", "Sklepy z Pokémon TCG i ceny dostawy w Chorwacji")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_title, do: dgettext("croatia", "Sklepy w Chorwacji")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_column,
    do: dgettext("croatia", "W sklepie w Chorwacji (cena bez dostawy, sklep)")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_title, do: dgettext("croatia", "Sklepy z zagranicy z dostawą do Chorwacji")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_count(count),
    do: dgettext("croatia", "Sklepy z zagranicy z dostawą do Chorwacji: %{count}.", count: count)

  @impl TcgCheapWeb.RegionText
  def shops_abroad_note,
    do:
      dgettext(
        "croatia",
        "Liczby to produkty z ostatniego sprawdzenia sklepu; nie wszystkie muszą być dostępne z dostawą do Chorwacji."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_shops, do: dgettext("croatia", "Nie znamy jeszcze sklepów w Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def shops_no_stock,
    do: dgettext("croatia", "Dziś żaden sklep w Chorwacji nie ma sealed produktu na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_no_abroad,
    do: dgettext("croatia", "Żaden znany nam sklep z zagranicy nie dostarcza do Chorwacji.")

  @impl TcgCheapWeb.RegionText
  def shops_none_in_stock,
    do: dgettext("croatia", "Dziś żaden sklep w Chorwacji nie ma nic na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_short, do: dgettext("croatia", "W Chorwacji")
end
