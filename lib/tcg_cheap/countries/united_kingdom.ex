defmodule TcgCheap.Countries.UnitedKingdom do
  @moduledoc """
  The United Kingdom: the guide's region `/uk/` in pounds sterling, and the
  words that name it (`TcgCheap.Country`).
  """

  @behaviour TcgCheap.Country
  @behaviour TcgCheapWeb.RegionText

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl TcgCheap.Country
  def code, do: "GB"

  @impl TcgCheap.Country
  def shipped_from, do: dgettext("united_kingdom", "wysyłka z Wielkiej Brytanii")

  @impl TcgCheap.Country
  def delivered_from, do: dgettext("united_kingdom", "z wysyłką z Wielkiej Brytanii")

  @impl TcgCheap.Country
  def region do
    %{
      code: "uk",
      currency: "GBP",
      currency_symbol: "£",
      # Euro amounts lead with their sign, no space: "€9.34".
      euro_sign_first: true,
      decimals: 2,
      bands: [0, "0.25", "0.5", 1, 2, 5, 10, 20, 50, 100, 200, 500],
      language: "en",
      hreflang: "en-GB",
      # Polish is the most spoken language in the UK after English.
      popular_languages: ["pl"],
      # The cheaper of a UK domestic and a German delivery for each value band,
      # packaging included, read 2026-12-11 from Cardmarket's shipping costs to
      # the United Kingdom (https://help.cardmarket.com/en/ShippingCosts):
      # Royal Mail 2nd Class letter through €25, Signed For large letter
      # through €200 and small parcel through €240, Special Delivery through
      # €2,500, then Germany's insured-courier estimate (not a quote). Prices
      # are Cardmarket's, in euro.
      cardmarket_letter_tiers: [
        {Decimal.new("25"), Decimal.new("1.45"), :letter},
        {Decimal.new("200"), Decimal.new("4.91"), :tracked_letter},
        {Decimal.new("240"), Decimal.new("10.05"), :tracked_parcel},
        {Decimal.new("750"), Decimal.new("13.92"), :insured_letter},
        {Decimal.new("1000"), Decimal.new("17.62"), :insured_parcel},
        {Decimal.new("2500"), Decimal.new("26.26"), :insured_parcel},
        {Decimal.new("5000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("10000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("20000"), Decimal.new("150.00"), :insured_courier_estimate},
        {Decimal.new("150000"), Decimal.new("150.00"), :insured_courier_estimate}
      ],
      # Cheapest tracked parcel from Germany: DHL Paket up to 5 kg. Germany has
      # no 2 kg parcel to the United Kingdom.
      cardmarket_shipping_eur: Decimal.new("27.99"),
      slugs: %{products: "products", expansions: "sets", cards: "cards"},
      pages: %{scanner: "scanner", graded_cards: "graded-cards", shops: "shops"}
    }
  end

  @impl TcgCheapWeb.RegionText
  def name, do: dgettext("united_kingdom", "Wielka Brytania")

  @impl TcgCheapWeb.RegionText
  def hint, do: dgettext("united_kingdom", "Wygląda na to, że jesteś w Wielkiej Brytanii.")

  @impl TcgCheapWeb.RegionText
  def hint_switch, do: dgettext("united_kingdom", "Przejdź do wersji brytyjskiej")

  @impl TcgCheapWeb.RegionText
  def location_outside,
    do: dgettext("united_kingdom", "Ta lokalizacja jest poza Wielką Brytanią. Wpisz miejscowość.")

  @impl TcgCheapWeb.RegionText
  def town_example, do: dgettext("united_kingdom", "np. Leeds")

  @impl TcgCheapWeb.RegionText
  def home_description,
    do:
      dgettext(
        "united_kingdom",
        "Porównaj ceny Pokémon TCG w sklepach wysyłających do Wielkiej Brytanii. Sprawdź oferty boosterów, ETB, boxów i angielskich kart, historię cen i czy warto kupić teraz."
      )

  @impl TcgCheapWeb.RegionText
  def social_promise,
    do:
      dgettext(
        "united_kingdom",
        "Ceny Pokémon TCG ze sklepów wysyłających do Wielkiej Brytanii, sprawdzane codziennie."
      )

  @impl TcgCheapWeb.RegionText
  def products_promise,
    do:
      dgettext(
        "united_kingdom",
        "Najtańsze oferty Pokémon TCG w sklepach wysyłających do Wielkiej Brytanii."
      )

  @impl TcgCheapWeb.RegionText
  def cards_answer,
    do:
      dgettext(
        "united_kingdom",
        "Angielskie karty Pokémon TCG w sklepach wysyłających do Wielkiej Brytanii."
      )

  @impl TcgCheapWeb.RegionText
  def cards_title, do: dgettext("united_kingdom", "Ceny kart Pokémon TCG w Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def card_title(card),
    do: dgettext("united_kingdom", "%{card} – cena karty Pokémon w Wielkiej Brytanii", card: card)

  @impl TcgCheapWeb.RegionText
  def card_description(name, number, price),
    do:
      dgettext(
        "united_kingdom",
        "%{name} %{number}: od %{price} w sklepach wysyłających do Wielkiej Brytanii.",
        name: name,
        number: number,
        price: price
      )

  @impl TcgCheapWeb.RegionText
  def cards_in_stock(cards),
    do:
      dgettext(
        "united_kingdom",
        "Angielskie karty Pokémon TCG w sklepach wysyłających do Wielkiej Brytanii: %{cards} na stanie.",
        cards: cards
      )

  @impl TcgCheapWeb.RegionText
  def card_unavailable, do: dgettext("united_kingdom", "Brak w brytyjskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_delivering,
    do: dgettext("united_kingdom", "Brak w sklepach wysyłających do Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def card_unavailable_note,
    do: dgettext("united_kingdom", "Brak na stanie w brytyjskich sklepach")

  @impl TcgCheapWeb.RegionText
  def card_method,
    do:
      with_abroad_note(
        dgettext(
          "united_kingdom",
          "Porównujemy najtańszą ofertę z ceną na Cardmarket z wysyłką: według niej sklepy wyceniają karty. Do ceny na Cardmarket doliczamy tańszą z dwóch przesyłek: krajową Royal Mail albo z Niemiec. Dobra cena jest co najmniej 5% niższa od niej i od samej ceny na Cardmarket bez wysyłki, normalna – najwyżej 10% wyższa od ceny z wysyłką, wyższa – drogo. Ceny brytyjskich sklepów są bez dostawy. Cena Cardmarket jest bez brytyjskich opłat importowych."
        ),
        :singles
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_card_delivery,
    do:
      dgettext("united_kingdom", "z tańszą z dwóch przesyłek: krajową Royal Mail albo z Niemiec")

  @impl TcgCheapWeb.RegionText
  def singles_prices_note do
    # Beside the sentence about shops abroad the note must say whose prices
    # it scopes, or "Prices exclude delivery" reads as a contradiction.
    if TcgCheapWeb.RegionText.delivers_abroad?(:singles) do
      dgettext("united_kingdom", "Ceny brytyjskich sklepów są bez wysyłki.") <>
        " " <> abroad_note()
    else
      dgettext("united_kingdom", "Ceny bez dostawy.")
    end
  end

  @impl TcgCheapWeb.RegionText
  def expansion_fallback(expansion),
    do:
      dgettext(
        "united_kingdom",
        "%{expansion}: porównaj ceny boosterów, ETB, boxów i kolekcji w sklepach wysyłających do Wielkiej Brytanii.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def booster_out_of_stock(expansion),
    do:
      dgettext(
        "united_kingdom",
        "Boostera %{expansion} żaden sklep wysyłający do Wielkiej Brytanii nie ma teraz na stanie.",
        expansion: expansion
      )

  @impl TcgCheapWeb.RegionText
  def product_out_of_stock(name),
    do:
      dgettext(
        "united_kingdom",
        "%{name}: teraz żaden sklep wysyłający do Wielkiej Brytanii nie ma tego produktu na stanie.",
        name: name
      )

  @impl TcgCheapWeb.RegionText
  def cardmarket_delivery, do: dgettext("united_kingdom", "z wysyłką z Niemiec")

  @impl TcgCheapWeb.RegionText
  def list_prices_note,
    do:
      with_abroad_note(
        dgettext(
          "united_kingdom",
          "Ceny brytyjskich sklepów są bez wysyłki."
        )
      )

  # Only a price the guide actually shows from a shop abroad needs the note on
  # that shop's price and page; without one, the paragraph keeps what holds for
  # the Cardmarket reference the verdict compares with.
  @impl TcgCheapWeb.RegionText
  def foreign_shops_note do
    if TcgCheapWeb.RegionText.delivers_abroad?(:sealed) do
      dgettext(
        "united_kingdom",
        "Cena sklepu z zagranicy to ta, którą sklep podaje kupującym z Wielkiej Brytanii. Ceny w innej walucie niż funt przeliczamy po dziennych kursach NBP. Paczka spoza Wielkiej Brytanii może dojść z cłem, VAT-em i opłatą przewoźnika. Strona sklepu może być w innym języku."
      )
    else
      dgettext(
        "united_kingdom",
        "Ceny w innej walucie niż funt przeliczamy po dziennych kursach NBP. Paczka spoza Wielkiej Brytanii może dojść z cłem, VAT-em i opłatą przewoźnika."
      )
    end
  end

  @impl TcgCheapWeb.RegionText
  def markdown_method(window),
    do: %{
      prices:
        with_abroad_note(
          dgettext(
            "united_kingdom",
            "Ceny pochodzą z publicznych feedów produktowych sklepów, pobieranych raz dziennie; podajemy je w funtach tak, jak podają je sklepy. Ceny brytyjskich sklepów nie obejmują dostawy. Cena Cardmarket jest bez brytyjskich opłat importowych."
          )
        ),
      good_price:
        dgettext(
          "united_kingdom",
          "Dobra cena to najwyżej 95% typowej, normalna najwyżej 110%, powyżej jest drogo. Dobra cena musi też być najwyżej 95% zwykłej ceny produktu z ostatnich %{window} dni i trendu Cardmarket w funtach z przesyłką z Niemiec, gdy są znane.",
          window: window
        ),
      few_shops:
        dgettext(
          "united_kingdom",
          "Przy mniej niż trzech sklepach oceniamy cenę względem trendu Cardmarket z wysyłką w funtach; gdy Cardmarket nie podaje ceny, oceny nie wystawiamy."
        )
    }

  @impl TcgCheapWeb.RegionText
  def shop_prices_note(shipping),
    do:
      with_abroad_note(
        dgettext(
          "united_kingdom",
          "Ceny brytyjskich sklepów są bez wysyłki. Do Cardmarket doliczamy %{shipping} za paczkę z Niemiec. Cena Cardmarket jest bez brytyjskich opłat importowych.",
          shipping: shipping
        )
      )

  @impl TcgCheapWeb.RegionText
  def shops_title, do: dgettext("united_kingdom", "Sklepy i dostawa w Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def shops_seo_title,
    do: dgettext("united_kingdom", "Sklepy z Pokémon TCG i ceny dostawy w Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_title, do: dgettext("united_kingdom", "Sklepy w Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def shops_domestic_column,
    do:
      dgettext(
        "united_kingdom",
        "W sklepie w Wielkiej Brytanii (cena bez dostawy, sklep)"
      )

  @impl TcgCheapWeb.RegionText
  def shops_domestic_short, do: dgettext("united_kingdom", "W Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_title,
    do: dgettext("united_kingdom", "Sklepy z zagranicy z dostawą do Wielkiej Brytanii")

  @impl TcgCheapWeb.RegionText
  def shops_abroad_count(count),
    do:
      dgettext(
        "united_kingdom",
        "Sklepy z zagranicy z dostawą do Wielkiej Brytanii: %{count}.",
        count: count
      )

  @impl TcgCheapWeb.RegionText
  def shops_abroad_note,
    do:
      dgettext(
        "united_kingdom",
        "Liczby to produkty z ostatniego sprawdzenia sklepu; nie wszystkie muszą być dostępne z dostawą do Wielkiej Brytanii."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_shops,
    do: dgettext("united_kingdom", "Nie znamy jeszcze sklepów w Wielkiej Brytanii.")

  @impl TcgCheapWeb.RegionText
  def shops_no_stock,
    do:
      dgettext(
        "united_kingdom",
        "Dziś żaden sklep w Wielkiej Brytanii nie ma sealed produktu na stanie."
      )

  @impl TcgCheapWeb.RegionText
  def shops_no_abroad,
    do:
      dgettext(
        "united_kingdom",
        "Żaden znany nam sklep z zagranicy nie dostarcza do Wielkiej Brytanii."
      )

  @impl TcgCheapWeb.RegionText
  def shops_none_in_stock,
    do: dgettext("united_kingdom", "Dziś żaden sklep w Wielkiej Brytanii nie ma nic na stanie.")

  # Where the market has shops abroad, their prices include the delivery, as
  # every other region with them says; without one the guide names only its
  # own shops' prices. `kind` picks the offers the note is about: sealed
  # products or single cards.
  defp with_abroad_note(sentence, kind \\ :sealed) do
    if TcgCheapWeb.RegionText.delivers_abroad?(kind) do
      sentence <> " " <> abroad_note()
    else
      sentence
    end
  end

  defp abroad_note,
    do:
      dgettext(
        "united_kingdom",
        "Ceny ze sklepów z zagranicy są z wysyłką do Wielkiej Brytanii."
      )
end
