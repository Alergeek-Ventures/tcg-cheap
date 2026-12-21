defmodule TcgCheap.Countries.Hungary do
  @moduledoc """
  Hungary: the guide's region `/hu/` in forints, and the words that name it
  (`TcgCheap.Country`).
  """

  @behaviour TcgCheap.Country
  @behaviour TcgCheapWeb.RegionText

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl TcgCheap.Country
  def code, do: "HU"

  @impl TcgCheap.Country
  def shipped_from, do: dgettext("hungary", "wysyłka z Węgier")

  @impl TcgCheap.Country
  def delivered_from, do: dgettext("hungary", "z wysyłką z Węgier")

  @impl TcgCheap.Country
  def region do
    %{
      code: "hu",
      currency: "HUF",
      currency_symbol: "Ft",
      decimals: 0,
      bands: [0, 100, 200, 500, 1000, 2000, 5000, 10_000, 20_000, 50_000],
      language: "hu",
      hreflang: "hu-HU",
      popular_languages: [],
      # Cheaper domestic/German total Prices including packaging, checked 2026-11-20:
      # https://help.cardmarket.com/en/ShippingCosts
      # Domestic tracked letter/parcel through €500, German insured parcels to
      # €1,000, the domestic insured parcel to €2,400, then German methods.
      cardmarket_letter_tiers: [
        {Decimal.new("25"), Decimal.new("1.53"), :letter},
        {Decimal.new("200"), Decimal.new("4.23"), :tracked_letter},
        {Decimal.new("500"), Decimal.new("8.58"), :tracked_parcel},
        {Decimal.new("1000"), Decimal.new("32.49"), :insured_parcel},
        {Decimal.new("1200"), Decimal.new("45.12"), :insured_parcel},
        {Decimal.new("2000"), Decimal.new("46.49"), :insured_parcel},
        {Decimal.new("2400"), Decimal.new("81.67"), :insured_parcel},
        {Decimal.new("2500"), Decimal.new("88.20"), :insured_parcel},
        {Decimal.new("5000"), Decimal.new("122.00"), :insured_parcel},
        {Decimal.new("10000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("20000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("150000"), Decimal.new("150.00"), :insured_courier_estimate}
      ],
      # Cheapest tracked parcel from Germany up to 2 kg: DHL Paket Online.
      cardmarket_shipping_eur: Decimal.new("15.49"),
      slugs: %{products: "termekek", expansions: "szettek", cards: "kartyak"},
      pages: %{scanner: "szkenner", graded_cards: "gradelt-kartyak", shops: "uzletek"}
    }
  end

  @impl TcgCheapWeb.RegionText
  def name, do: dgettext("hungary", "Węgry")

  @impl TcgCheapWeb.RegionText
  def hint, do: dgettext("hungary", "Wygląda na to, że jesteś na Węgrzech.")

  @impl TcgCheapWeb.RegionText
  def hint_switch, do: dgettext("hungary", "Przejdź do wersji węgierskiej")

  @impl TcgCheapWeb.RegionText
  def location_outside,
    do: dgettext("hungary", "Ta lokalizacja jest poza Węgrami. Wpisz miejscowość.")

  @impl TcgCheapWeb.RegionText
  def town_example, do: dgettext("hungary", "np. Debrecen")

  @impl TcgCheapWeb.RegionText
  def home_description,
    do:
      dgettext(
        "hungary",
        "Porównaj ceny Pokémon TCG w sklepach wysyłających na Węgry. Sprawdź oferty boosterów, ETB i boxów, historię cen i czy warto kupić teraz."
      )

  @impl TcgCheapWeb.RegionText
  def social_promise,
    do:
      dgettext(
        "hungary",
        "Ceny Pokémon TCG ze sklepów wysyłających na Węgry, sprawdzane codziennie."
      )

  @impl TcgCheapWeb.RegionText
  def products_promise,
    do: dgettext("hungary", "Najtańsze oferty Pokémon TCG w sklepach wysyłających na Węgry.")

  @impl TcgCheapWeb.RegionText
  def cards_answer,
    do: dgettext("hungary", "Angielskie karty Pokémon TCG w sklepach wysyłających na Węgry.")

  @impl TcgCheapWeb.RegionText
  def cards_title, do: dgettext("hungary", "Ceny kart Pokémon TCG na Węgrzech")

  @impl TcgCheapWeb.RegionText
  def card_title(card),
    do: dgettext("hungary", "%{card} – cena karty Pokémon na Węgrzech", card: card)

  @impl TcgCheapWeb.RegionText
  def card_description(name, number, price),
    do:
      dgettext("hungary", "%{name} %{number}: od %{price} w sklepach wysyłających na Węgry.",
        name: name,
        number: number,
        price: price
      )

  @impl TcgCheapWeb.RegionText
  def cards_in_stock(cards),
    do:
      dgettext(
        "hungary",
        "Angielskie karty Pokémon TCG w sklepach wysyłających na Węgry: %{cards} na stanie.",
        cards: cards
      )

  @impl TcgCheapWeb.RegionText
  def card_unavailable, do: dgettext("hungary", "Brak w węgierskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_delivering,
    do: dgettext("hungary", "Brak w sklepach wysyłających na Węgry")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_note, do: dgettext("hungary", "Brak na stanie w węgierskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_method,
    do:
      dgettext(
        "hungary",
        "Porównujemy najtańszą ofertę z ceną na Cardmarket z wysyłką: według niej sklepy wyceniają karty. Dobra cena jest co najmniej 5% niższa od niej i od samej ceny na Cardmarket bez wysyłki, normalna – najwyżej 10% wyższa od ceny z wysyłką, wyższa – drogo. Ceny węgierskich sklepów są bez dostawy, zagranicznych – z wysyłką na Węgry."
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_card_delivery, do: dgettext("hungary", "z wysyłką na Węgry")

  @impl TcgCheapWeb.RegionText
  def singles_prices_note,
    do: dgettext("hungary", "Ceny bez dostawy. Z zagranicy: z wysyłką na Węgry.")

  @impl TcgCheapWeb.RegionText
  def expansion_fallback(expansion),
    do:
      dgettext(
        "hungary",
        "%{expansion}: porównaj ceny boosterów, ETB, boxów i kolekcji w sklepach wysyłających na Węgry.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def booster_out_of_stock(expansion),
    do:
      dgettext(
        "hungary",
        "Boostera %{expansion} żaden sklep wysyłający na Węgry nie ma teraz na stanie.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def product_out_of_stock(name),
    do:
      dgettext(
        "hungary",
        "%{name}: teraz żaden sklep wysyłający na Węgry nie ma tego produktu na stanie.",
        name: name
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_delivery, do: dgettext("hungary", "z wysyłką z Niemiec")

  @impl TcgCheapWeb.RegionText
  def list_prices_note,
    do: dgettext("hungary", "Ceny ze sklepów z zagranicy są z wysyłką na Węgry.")

  @impl TcgCheapWeb.RegionText
  def foreign_shops_note,
    do:
      dgettext(
        "hungary",
        "Cena sklepu z zagranicy to ta, którą sklep podaje kupującym z Węgier. Gdy podaje ją tylko w swojej walucie (polskie sklepy w złotych), przeliczamy ją na forinty po dziennych kursach NBP. Strona sklepu może być po polsku albo w innym języku."
      )

  @impl TcgCheapWeb.RegionText
  def markdown_method(window),
    do: %{
      prices:
        dgettext(
          "hungary",
          "Ceny pochodzą z publicznych feedów produktowych sklepów, pobieranych raz dziennie, i są w forintach. Ceny węgierskich sklepów nie obejmują dostawy, a sklepów za granicą obejmują wysyłkę na Węgry."
        ),
      good_price:
        dgettext(
          "hungary",
          "Dobra cena to najwyżej 95% typowej, normalna najwyżej 110%, powyżej jest drogo. Dobra cena musi też być najwyżej 95% zwykłej ceny produktu z ostatnich %{window} dni i trendu Cardmarket w forintach (po kursach NBP) z przesyłką z Niemiec, gdy są znane.",
          window: window
        ),
      few_shops:
        dgettext(
          "hungary",
          "Przy mniej niż trzech sklepach oceniamy cenę względem trendu Cardmarket z wysyłką w forintach; gdy Cardmarket nie podaje ceny, oceny nie wystawiamy."
        )
    }

  @impl TcgCheapWeb.RegionText
  def shop_prices_note(shipping),
    do:
      dgettext(
        "hungary",
        "Ceny węgierskich sklepów są bez wysyłki, a sklepów z zagranicy – z wysyłką na Węgry. Do Cardmarket doliczamy %{shipping} za paczkę z Niemiec.",
        shipping: shipping
      )

  @impl TcgCheapWeb.RegionText
  def shops_title, do: dgettext("hungary", "Sklepy i dostawa na Węgrzech")

  @impl TcgCheapWeb.RegionText
  def shops_seo_title, do: dgettext("hungary", "Sklepy z Pokémon TCG i ceny dostawy na Węgrzech")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_title, do: dgettext("hungary", "Sklepy na Węgrzech")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_column,
    do: dgettext("hungary", "W sklepie na Węgrzech (cena bez dostawy, sklep)")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_title, do: dgettext("hungary", "Sklepy z zagranicy z dostawą na Węgry")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_count(count),
    do: dgettext("hungary", "Sklepy z zagranicy z dostawą na Węgry: %{count}.", count: count)

  @impl TcgCheapWeb.RegionText
  def shops_abroad_note,
    do:
      dgettext(
        "hungary",
        "Liczby to produkty z ostatniego sprawdzenia sklepu; nie wszystkie muszą być dostępne z dostawą na Węgry."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_shops, do: dgettext("hungary", "Nie znamy jeszcze sklepów na Węgrzech.")

  @impl TcgCheapWeb.RegionText
  def shops_no_stock,
    do: dgettext("hungary", "Dziś żaden sklep na Węgrzech nie ma sealed produktu na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_no_abroad,
    do: dgettext("hungary", "Żaden znany nam sklep z zagranicy nie dostarcza na Węgry.")

  @impl TcgCheapWeb.RegionText
  def shops_none_in_stock,
    do: dgettext("hungary", "Dziś żaden sklep na Węgrzech nie ma nic na stanie.")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_short, do: dgettext("hungary", "Na Węgrzech")
end
