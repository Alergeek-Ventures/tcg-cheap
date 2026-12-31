defmodule TcgCheapWeb.ShopsText do
  @moduledoc """
  The shops page's sentences, from a market's shop directory
  (TcgCheap.Sealed.ShopDirectory): what a shop has in stock, when the guide
  last read it, what it charges for delivery, where it can be picked up, and
  the page's answer. The HTML page, its Markdown version and its search
  description say the same things.

  A shop is described by what the guide knows: a shop never read, a shop
  whose last read is old, one whose offers are not matched and one with
  offers but no stock each say their own thing. A singles-only shop has no
  sealed line at all, and a delivery whose price is known but cannot be
  converted says so instead of "unknown".
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{Format, Region, RegionText}

  @doc """
  The page's answer: in how many shops of the market sealed products are in
  stock today, and how many shops abroad deliver there. A market with none
  says that instead of a zero. The sentences that name the country are the
  region's own (`TcgCheapWeb.RegionText`), in its grammatical form.
  """
  @spec answer(map()) :: String.t()
  def answer(%{shops: shops, abroad: abroad}) do
    # The page lists a shop with no known delivery apart, not as delivering, and
    # a shop without a current offer delivers nothing today: the guides leave it
    # out, so both give one number.
    case Enum.count(abroad, &(&1.delivery && &1.sealed.offers + &1.singles.offers > 0)) do
      0 -> domestic_answer(shops)
      count -> domestic_answer(shops) <> " " <> abroad_answer(count)
    end
  end

  defp domestic_answer([]), do: RegionText.shops_no_shops()

  defp domestic_answer(shops) do
    case Enum.count(shops, &(&1.sealed.in_stock > 0)) do
      0 ->
        RegionText.shops_no_stock()

      count ->
        gettext("%{shops} z sealed produktami na stanie: %{count}.",
          shops: RegionText.shops_domestic_title(),
          count: Format.number(count)
        )
    end
  end

  defp abroad_answer(count), do: RegionText.shops_abroad_count(Format.number(count))

  @doc "How prices and stock are read, and that delivery terms are recorded by hand."
  @spec basis() :: String.t()
  def basis,
    do:
      gettext(
        "Ceny i stan magazynowy czytamy raz dziennie ze stron sklepów. Warunki dostawy wpisujemy ręcznie, więc mogą być nieaktualne."
      )

  @doc """
  The sets section's scope: which sets are listed, only the shops this guide
  checks, and what each figure counts, so a price beside a set never reads as
  the set's own price.
  """
  @spec set_stock_note() :: String.t()
  def set_stock_note,
    do:
      gettext(
        "Tabela obejmuje najnowsze sety, których booster śledzone sklepy miały lub mają: na stanie, w przedsprzedaży albo w zapisanej historii cen. Pomijamy sety, które nie mają boostera w katalogu. Cena to najtańsza oferta boostera. Stan z ostatniego sprawdzenia tych sklepów, nie z całego rynku."
      )

  @doc "A set's premiere day, said under its name while the set is still to come."
  @spec set_release(map()) :: String.t()
  def set_release(%{released_on: date}),
    do: Format.sentence(gettext("Premiera %{date}.", date: Format.date(date)))

  @doc """
  The sets table's second column, beside the country's own column. The price
  there has its delivery in it, which the mark beside it says rather than the
  heading, since every cell repeats the heading on a phone.
  """
  @spec set_abroad_column() :: String.t()
  def set_abroad_column, do: gettext("Z zagranicy (cena, sklep, kraj)")

  @doc "The second column's name on a phone, where the full one repeats above every price."
  @spec set_abroad_short() :: String.t()
  def set_abroad_short, do: gettext("Z zagranicy")

  @doc """
  A set's cell where none of the column's shops has its booster today: true of
  a set still to come, which no shop may have listed, as of one that sold out.
  """
  @spec set_absent() :: String.t()
  def set_absent, do: gettext("brak ofert")

  @doc "An offer's shop, and abroad where that shop ships from: \"Bulbazard, z Czech\"."
  @spec set_shop(map()) :: String.t()
  def set_shop(%{shop_name: name} = offer) do
    case origin(offer) do
      nil -> name
      origin -> name <> ", " <> origin
    end
  end

  @doc ~S'A price with delivery in it: "z dostawą", said beside the price itself.'
  @spec set_delivered() :: String.t()
  def set_delivered, do: gettext("z dostawą")

  @doc "The badge on an offer that is a pre-order rather than stock."
  @spec preorder_label() :: String.t()
  def preorder_label, do: gettext("przedsprzedaż")

  @doc "What is not out yet and no shop has: its release day, not a sold-out note."
  @spec not_released(Date.t()) :: String.t()
  def not_released(date),
    do: gettext("Premiera %{date}; jeszcze nie w sklepach.", date: Format.date(date))

  @doc """
  A set no shop this guide checks has today: when the market last had it, if
  ever; a set still to come says its release day and that no shop has it yet,
  rather than reading as sold out.
  """
  @spec set_no_offer(map()) :: String.t()
  def set_no_offer(%{unreleased?: true, released_on: date}), do: not_released(date)

  def set_no_offer(%{last_stocked_on: nil}),
    do: gettext("Dziś nie ma go w żadnym sklepie, który sprawdzamy.")

  def set_no_offer(%{last_stocked_on: date}),
    do:
      Format.sentence(
        gettext(
          "Dziś nie ma go w żadnym sklepie, który sprawdzamy. Ostatnio widziany %{date}.",
          date: Format.date(date)
        )
      )

  @doc "What a shop publishes: a singles-only shop says so and has no sealed line."
  @spec label(map()) :: String.t() | nil
  def label(%{singles_only?: true}), do: gettext("Tylko karty")
  def label(_shop), do: nil

  @doc """
  What a shop has in stock of sealed products, or why the guide says nothing
  about it. A count comes first, as in the stock table: the shop has those
  products in the offers the guide reads, even before a fetch marker exists.
  """
  @spec stock(map()) :: String.t() | nil
  def stock(%{singles_only?: true}), do: nil

  def stock(%{sealed: %{in_stock: count}} = shop) when count > 0, do: sealed_count(shop, count)

  def stock(%{sealed_read: :never}),
    do: gettext("Sealed: nie sprawdzaliśmy jeszcze tego sklepu.")

  def stock(%{sealed_read: :stale, sealed_fetched_at: at}),
    do: gettext("Sealed: nie mamy świeżego sprawdzenia (ostatnie %{date}).", date: checked_on(at))

  def stock(%{sealed: %{offers: 0}, sealed_fetched_at: at}),
    do: gettext("Sealed: sprawdzone %{date}, brak dopasowanych ofert.", date: checked_on(at))

  def stock(%{sealed: %{in_stock: 0}, sealed_fetched_at: at}),
    do:
      gettext("Sealed: sprawdzone %{date}, oferty są, ale nic nie jest na stanie.",
        date: checked_on(at)
      )

  defp sealed_count(%{sealed_fetched_at: nil}, count),
    do: gettext("Sealed: na stanie %{products}.", products: Format.products(count))

  defp sealed_count(%{sealed_fetched_at: at}, count),
    do:
      gettext("Sealed: sprawdzone %{date}, na stanie %{products}.",
        date: checked_on(at),
        products: Format.products(count)
      )

  @doc "What a shop has in stock of single cards, for a shop that sells them."
  @spec singles(map()) :: String.t() | nil
  def singles(%{singles?: false}), do: nil

  def singles(%{singles_read: :never}),
    do: gettext("Karty: nie sprawdzaliśmy jeszcze tego sklepu.")

  def singles(%{singles_read: :stale, singles_fetched_at: at}),
    do: gettext("Karty: nie mamy świeżego sprawdzenia (ostatnie %{date}).", date: checked_on(at))

  def singles(%{singles: %{offers: 0}, singles_fetched_at: at}),
    do: gettext("Karty: sprawdzone %{date}, brak dopasowanych ofert.", date: checked_on(at))

  def singles(%{singles: %{in_stock: 0}, singles_fetched_at: at}),
    do:
      gettext("Karty: sprawdzone %{date}, oferty są, ale nic nie jest na stanie.",
        date: checked_on(at)
      )

  def singles(%{singles: %{in_stock: count}, singles_fetched_at: at}),
    do:
      gettext("Karty: sprawdzone %{date}, na stanie %{cards}.",
        date: checked_on(at),
        cards: Format.cards(count)
      )

  @doc "A shop's state in the stock table, in a few words."
  @spec stock_cell(map()) :: String.t()
  def stock_cell(%{singles_only?: true}), do: "–"
  # A count is a count even when the fetch marker is missing: the shop has the
  # products in the offers the guide reads.
  def stock_cell(%{sealed: %{in_stock: count}}) when count > 0, do: Format.products(count)
  def stock_cell(%{sealed_read: :never}), do: gettext("brak sprawdzenia")
  def stock_cell(%{sealed_read: :stale, sealed_fetched_at: at}), do: checked_cell(at)
  def stock_cell(%{sealed: %{offers: 0}}), do: gettext("brak dopasowanych ofert")
  def stock_cell(%{sealed: %{in_stock: 0}}), do: gettext("oferty, nic na stanie")

  @doc "A shop's singles state in the stock table, in a few words."
  @spec singles_cell(map()) :: String.t()
  def singles_cell(%{singles?: false}), do: "–"
  def singles_cell(%{singles: %{in_stock: count}}) when count > 0, do: Format.cards(count)
  def singles_cell(%{singles_read: :never}), do: gettext("brak sprawdzenia")
  def singles_cell(%{singles_read: :stale, singles_fetched_at: at}), do: checked_cell(at)
  def singles_cell(%{singles: %{offers: 0}}), do: gettext("brak dopasowanych ofert")
  def singles_cell(%{singles: %{in_stock: 0}}), do: gettext("oferty, nic na stanie")

  @doc """
  Whether these shops' table has a sealed column at all: a table of
  singles-only shops would show dashes in every row of it.
  """
  @spec sealed_column?([map()]) :: boolean()
  def sealed_column?(shops), do: Enum.any?(shops, &(not &1.singles_only?))

  @doc """
  Whether these shops' table has a cards column at all: only a shop selling
  single cards fills it.
  """
  @spec singles_column?([map()]) :: boolean()
  def singles_column?(shops), do: Enum.any?(shops, & &1.singles?)

  # The columns are narrow: a line breaks before the date, never inside it.
  defp checked_cell(at),
    do:
      gettext("ostatnie sprawdzenie: %{date}",
        date: at |> checked_on() |> String.replace(" ", "\u00A0")
      )

  @doc "The day the guide last read the shop."
  @spec checked_on(DateTime.t()) :: String.t()
  def checked_on(%DateTime{} = at), do: at |> DateTime.to_date() |> Format.date()

  @doc """
  A shop's delivery: at home its price and the order value it becomes free
  from, abroad its delivery to the market, and the reason where the guide
  cannot price it.
  """
  @spec delivery(map()) :: String.t()
  def delivery(%{delivery_reason: :no_rate}),
    do: gettext("Nie mamy teraz kursu waluty, więc nie przeliczymy ceny dostawy.")

  def delivery(%{delivery_reason: :listed}),
    do: gettext("Nie znamy ceny dostawy – sklep jest tylko wymieniony.")

  def delivery(%{delivery: nil}), do: gettext("Nie znamy ceny dostawy.")

  def delivery(%{delivery: %{shipping_from: nil, free_shipping_from: free}}),
    do: gettext("darmowa dostawa od %{amount}", amount: Format.price(free))

  def delivery(%{delivery: %{shipping_from: shipping, free_shipping_from: nil}}),
    do: gettext("Dostawa od %{price}.", price: Format.price(shipping))

  def delivery(%{delivery: %{shipping_from: shipping, free_shipping_from: free}}),
    do:
      gettext("Dostawa od %{price}, darmowa od %{free}.",
        price: Format.price(shipping),
        free: Format.price(free)
      )

  @doc "A shop's delivery in a few words, for the tables."
  @spec delivery_cell(map()) :: String.t()
  def delivery_cell(%{delivery_reason: :no_rate}), do: gettext("brak kursu waluty")
  def delivery_cell(%{delivery_reason: :listed}), do: gettext("nieznana")
  def delivery_cell(%{delivery: nil}), do: gettext("nieznana")

  def delivery_cell(%{delivery: %{shipping_from: nil, free_shipping_from: free}}),
    do: gettext("darmowa od %{amount}", amount: Format.price(free))

  def delivery_cell(%{delivery: %{shipping_from: shipping, free_shipping_from: nil}}),
    do: gettext("od %{price}", price: Format.price(shipping))

  def delivery_cell(%{delivery: %{shipping_from: shipping, free_shipping_from: free}}),
    do:
      gettext("od %{price}, darmowa od %{free}",
        price: Format.price(shipping),
        free: Format.price(free)
      )

  @doc """
  That a shop outside the EU has the import VAT and the duty in its price to the
  current region (`TcgCheap.Sealed.Shop`'s `eu_duties_prepaid`), said wherever
  its delivery is; nil for every other shop, and at the shop's own home.
  """
  @spec import_note(String.t()) :: String.t() | nil
  def import_note(key) do
    with {:ok, %{eu_duties_prepaid: true}} <- Shops.fetch(key),
         false <- Shops.domestic?(key, Region.current().market) do
      gettext("VAT i cło w cenie do 150 €")
    else
      _other_shop -> nil
    end
  end

  @doc ~S'Where a shop abroad ships from, in the page language: "z Holandii".'
  @spec origin(map()) :: String.t() | nil
  def origin(%{key: key}), do: Format.ships_from(key)
  def origin(%{shop: shop}), do: Format.ships_from(shop)

  @doc ~S'Where a shop lets a buyer collect an order: "Odbiór osobisty: Warszawa."'
  @spec pickup(map()) :: String.t()
  def pickup(%{pickup_city: city}), do: gettext("Odbiór osobisty: %{city}.", city: city)

  @doc """
  Why a shop with nothing in stock today is in that group: never checked, its
  last check too old to count, checked with no matched offers, or offers that
  are all out of stock. A singles-only shop is judged by its cards.
  """
  @spec rest_state(map()) :: :never | :stale | :no_offers | :no_stock
  def rest_state(%{singles_only?: true} = shop), do: read_state(shop.singles_read, shop.singles)
  def rest_state(shop), do: read_state(shop.sealed_read, shop.sealed)

  defp read_state(:never, _counts), do: :never
  defp read_state(:stale, _counts), do: :stale
  defp read_state(:current, %{offers: 0}), do: :no_offers
  defp read_state(:current, _counts), do: :no_stock

  @doc "The summary over the shops with nothing in stock today: how many there are."
  @spec rest_title(non_neg_integer()) :: String.t()
  def rest_title(count), do: gettext("Pozostałe sklepy (%{count})", count: Format.number(count))

  @doc "How many of the remaining shops are in one of the states `rest_state/1` names."
  @spec rest_group(atom(), non_neg_integer()) :: String.t()
  def rest_group(:never, count),
    do: gettext("Nie sprawdzaliśmy jeszcze (%{count})", count: Format.number(count))

  def rest_group(:stale, count),
    do: gettext("Ostatnie sprawdzenie jest stare (%{count})", count: Format.number(count))

  def rest_group(:no_offers, count),
    do: gettext("Sprawdzone, brak dopasowanych ofert (%{count})", count: Format.number(count))

  def rest_group(:no_stock, count),
    do: gettext("Sprawdzone, oferty bez towaru (%{count})", count: Format.number(count))

  @doc "A shop with stock today, for the first table."
  @spec has_stock?(map()) :: boolean()
  def has_stock?(shop), do: shop.sealed.in_stock > 0 or shop.singles.in_stock > 0
end
