defmodule TcgCheapWeb.Format do
  @moduledoc """
  Guide formatting: prices in the current region's currency
  (`TcgCheapWeb.Region.current/0`, its symbol and decimals) and dates,
  numbers and counted phrases in the page language (`TcgCheapWeb.Language`).
  Złoty are written to the grosz ("1 299,99 zł"); forints are whole
  ("22 999 Ft"), and so are kronor from 10 kr and whole amounts below it
  ("999 kr", "8 kr", but "3,50 kr"); koruna and forint amounts below one unit
  keep their hundredths ("0,30 Kč"). Euro always keeps its cents, a delivery
  of "20,00 €" included. The separators are the page language's, so the same
  price reads "1,299.99 zł" in English.
  """
  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards.Bands
  alias TcgCheap.Cards.PullRates.Rate
  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{Market, Shops}
  alias TcgCheapWeb.{Languages, Region}

  @doc "The text with its first letter capital and the rest as written."
  @spec capitalize_first(String.t()) :: String.t()
  def capitalize_first(<<first::utf8, rest::binary>>),
    do: String.upcase(<<first::utf8>>) <> rest

  @doc ~S(The current region's currency as its prices write it: "zł", "Ft".)
  @spec currency_symbol() :: String.t()
  def currency_symbol, do: Region.current().currency_symbol

  @doc ~S(A region's currency as prices write it: "zł" for "PLN", "Ft" for "HUF".)
  @spec currency_symbol(String.t()) :: String.t()
  def currency_symbol(currency), do: symbol(currency)

  @doc """
  The country a shop ships from, as the product page words it: "z Polski"
  (Polish), "uit Polen" (Dutch), "from Poland" (English). Takes a shop key
  (`TcgCheap.Sealed.Shops.fetch/1`); `nil` for a key the guide does not
  know, so a sentence leaves the shop's origin out rather than print an ISO
  code. The phrase drops the leading noun in the languages that have one and
  keeps the country's own form, so it fits after a shop's name ("sklep z
  Niemiec", "winkel uit Polen").
  """
  @spec ships_from(String.t()) :: String.t() | nil
  def ships_from(shop) do
    case Shops.fetch(shop) do
      {:ok, %{country: country}} ->
        phrase = Countries.fetch!(country).shipped_from()
        String.replace_prefix(phrase, gettext("wysyłka") <> " ", "")

      :error ->
        nil
    end
  end

  defp currency, do: Region.current().market.currency

  defp symbol(currency),
    do: Enum.find(Region.all(), &(&1.market.currency == currency)).currency_symbol

  @doc ~S(Formats a price in the region's currency: "1 299,99 zł" with grosze, "22 999 Ft" in whole forints.)
  @spec price(Decimal.t()) :: String.t()
  def price(%Decimal{} = value), do: price(value, Region.current())

  # Below one whole unit a price keeps its hundredths, so a cheap card never
  # reads "0 Kč" or "0 Ft"; from one unit up it is whole.
  defp price(value, %Region{market: %{decimals: 0}} = region) do
    # Rounded first: 0,996 is "1 Kč", not "1,00 Kč".
    hundredths = Decimal.round(value, 2)

    if Decimal.positive?(hundredths) and Decimal.lt?(hundredths, 1),
      do: fractional_price(value, %{region | market: %{region.market | decimals: 2}}),
      else: whole_price(value)
  end

  defp price(value, %Region{whole_prices_from: %Decimal{} = from} = region) do
    # Rounded first: 9,996 is "10 kr", not "10,00 kr". Below the limit a
    # whole amount stays whole too: "8 kr" beside "12 kr", but "3,50 kr".
    rounded = Decimal.round(value, region.market.decimals)

    if Decimal.lt?(rounded, from) and not Decimal.integer?(rounded),
      do: fractional_price(value, region),
      else: whole_price(value)
  end

  defp price(value, region), do: fractional_price(value, region)

  defp fractional_price(value, region, places \\ nil)

  defp fractional_price(value, _region, 0), do: value |> Decimal.round(0) |> whole_price()

  defp fractional_price(value, region, nil),
    do: fractional_price(value, region, region.market.decimals)

  defp fractional_price(value, region, places) do
    [whole | rest] =
      value |> Decimal.round(places) |> Decimal.to_string(:normal) |> String.split(".")

    fraction =
      rest
      |> List.first("")
      |> String.pad_trailing(places, "0")

    with_currency(group(whole) <> decimal_separator() <> fraction, region.currency_symbol)
  end

  @doc """
  A wording recorded with the catalogue's facts (a contents item's name, a
  retail deal's note) in the page language. Such texts are data, so their
  translations are the hand-kept `catalogue` Gettext domain
  (`priv/gettext/catalogue.pot`); one without an entry, as a card's or a
  set's name, is shown as recorded. A wording recorded with a quantity above
  one has plural forms there, and `count` picks the form.
  """
  @spec recorded(String.t(), pos_integer()) :: String.t()
  def recorded(text, count \\ 1) when is_binary(text) do
    # Gettext gives back a text it has no plural forms of.
    case Gettext.dngettext(TcgCheapWeb.Gettext, "catalogue", text, text, count) do
      ^text -> Gettext.dgettext(TcgCheapWeb.Gettext, "catalogue", text)
      counted -> counted
    end
  end

  @doc ~S'Prices from–to: "129 zł–139 zł", one amount ("129 zł") when both ends read the same.'
  @spec price_range(Decimal.t(), Decimal.t()) :: String.t()
  def price_range(low, high) do
    case {price(low), price(high)} do
      {same, same} -> same
      {low, high} -> low <> "–" <> high
    end
  end

  @doc ~S'Formats a Cardmarket price in euro: "1 299,99 €", or whole euros with `places: 0`: "8 549 €".'
  @spec eur(Decimal.t(), non_neg_integer()) :: String.t()
  def eur(value, places \\ 2)

  def eur(%Decimal{} = value, 0),
    do: value |> Decimal.round(0) |> Decimal.to_integer() |> number() |> with_currency("€")

  def eur(%Decimal{} = value, _places) do
    [whole, fraction] =
      value |> Decimal.round(2) |> Decimal.to_string(:normal) |> String.split(".")

    with_currency(group(whole) <> decimal_separator() <> fraction, "€")
  end

  @doc ~S'Formats an exchange rate, to four places unless given: "4,2563", "365,64".'
  @spec rate(Decimal.t(), non_neg_integer()) :: String.t()
  def rate(%Decimal{} = value, places \\ 4),
    do:
      value
      |> Decimal.round(places)
      |> Decimal.to_string(:normal)
      |> String.replace(".", decimal_separator())

  @doc ~S(Formats a whole amount of the region's currency: "1 299 zł", "22 999 Ft".)
  @spec whole_price(integer() | Decimal.t()) :: String.t()
  def whole_price(%Decimal{} = value),
    do: value |> Decimal.round(0) |> Decimal.to_integer() |> whole_price()

  def whole_price(value) when is_integer(value),
    do: with_currency(number(value), currency_symbol())

  @doc ~S(A chart tick below one whole unit, in the currency's own fraction: "0,12 zł", "0,02 €".)
  @spec chart_price(Decimal.t(), non_neg_integer()) :: String.t()
  def chart_price(%Decimal{} = value, places) when is_integer(places),
    do: fractional_price(value, Region.current(), places)

  @doc ~S'Whole amounts from–to with one currency symbol: "9 570–12 228 zł", "€ 9.570–12.228".'
  @spec whole_price_range(integer(), integer()) :: String.t()
  def whole_price_range(low, high) when is_integer(low) and is_integer(high),
    do: with_currency(number(low) <> "–" <> number(high), currency_symbol())

  @doc ~S'The lower bound of a range whose upper bound is a whole price: bare where the symbol follows the amount ("od 10 do 20 zł"), priced where it leads ("van € 10 tot € 20").'
  @spec range_start(integer()) :: String.t()
  def range_start(value) when is_integer(value),
    do: if(currency_first?(), do: whole_price(value), else: number(value))

  @doc """
  A price band's edge: whole units, or a fraction where the edge is below one
  ("1 zł", "0,25 €", "1 000 zł").
  """
  @spec band_price(Decimal.t() | integer()) :: String.t()
  def band_price(value) when is_integer(value), do: whole_price(value)

  def band_price(%Decimal{} = value),
    do: if(Decimal.integer?(value), do: whole_price(value), else: price(value))

  @doc ~S'A price band: "0–1 zł", "0,25 €–0,50 €".'
  @spec band_range(Decimal.t() | integer(), Decimal.t() | integer()) :: String.t()
  def band_range(from, to) when is_integer(from) and is_integer(to),
    do: whole_price_range(from, to)

  def band_range(from, to) do
    if Decimal.integer?(from) and Decimal.integer?(to),
      do: whole_price_range(Decimal.to_integer(from), Decimal.to_integer(to)),
      else: band_price(from) <> "–" <> band_price(to)
  end

  @doc ~S"""
  A price band as the card list's filter names it: "poniżej 1 zł", "1–2 zł",
  "od 1 000 zł", and the cards no band holds ("Bez ceny Cardmarket").
  """
  @spec band_label(Bands.choice()) :: String.t()
  def band_label(:missing), do: gettext("Brak ceny Cardmarket")

  def band_label({from, to}) do
    cond do
      Decimal.eq?(from, 0) -> gettext("poniżej %{price}", price: band_price(to))
      is_nil(to) -> gettext("od %{price}", price: band_price(from))
      true -> band_range(from, to)
    end
  end

  @doc """
  A band range's lower bound beside its upper: bare where the currency follows
  ("od 10 do 20 zł"), priced where it leads or the edge has a fraction.
  """
  @spec band_start(Decimal.t() | integer()) :: String.t()
  def band_start(value) when is_integer(value), do: range_start(value)

  def band_start(%Decimal{} = value),
    do:
      if(Decimal.integer?(value), do: range_start(Decimal.to_integer(value)), else: price(value))

  @doc ~S'A verdict limit or reference: whole currency units, or decimals for a market with a fractional step.'
  @spec limit_price(integer() | Decimal.t()) :: String.t()
  def limit_price(value) do
    case Market.limit_step(Region.current().market) do
      1 ->
        # A Cardmarket trend below one unit keeps its hundredths, as `price/1` does.
        if is_struct(value, Decimal), do: price(value), else: whole_price(value)

      %Decimal{} ->
        price(value)
    end
  end

  @doc ~S'Whole units rounded up, for an upper bound: "do 4 zł" still holds for 3,40 zł.'
  @spec whole_price_ceiling(Decimal.t()) :: String.t()
  def whole_price_ceiling(%Decimal{} = value),
    do: value |> Decimal.round(0, :ceiling) |> whole_price()

  @doc ~S'A rough amount: whole units, with the fraction below 10 zł, where whole złoty would read "0 zł".'
  @spec rough_price(Decimal.t()) :: String.t()
  def rough_price(%Decimal{} = value),
    do: if(Decimal.lt?(value, 10), do: price(value), else: whole_price(value))

  @doc ~S'A shop price: whole units when it has no fraction, else `price/1`: "89 zł", "89,99 zł". Euro always keeps its cents: "20,00 €".'
  @spec shop_price(Decimal.t()) :: String.t()
  def shop_price(%Decimal{} = value),
    do:
      if(Decimal.integer?(value) and currency() != "EUR",
        do: whole_price(value),
        else: price(value)
      )

  @doc "A rounded estimate of a pack-opening cost."
  def about(%Decimal{} = value), do: value |> about(currency()) |> amount_unbroken()

  # A line may break after the sentence's first word alone, so the amount keeps
  # its "tys." and its currency.
  defp amount_unbroken(text) do
    [about, amount] = String.split(text, " ", parts: 2)
    about <> " " <> String.replace(amount, " ", "\u00A0")
  end

  defp about(value, currency) when currency != "PLN" do
    cond do
      Decimal.gte?(value, 1_000_000) ->
        {amount, sign} = about_parts(value, currency, 1_000_000, 1)

        # The currencies whose symbol leads the amount leave the placeholder
        # empty; a language may then need a different sentence without it.
        case sign do
          "" -> gettext("ok. %{amount} mln", amount: amount)
          sign -> gettext("ok. %{amount} mln %{currency}", amount: amount, currency: sign)
        end

      Decimal.gte?(value, 10_000) ->
        {amount, sign} = about_parts(value, currency, 1_000, 0)

        case sign do
          "" -> gettext("ok. %{amount} tys.", amount: amount)
          sign -> gettext("ok. %{amount} tys. %{currency}", amount: amount, currency: sign)
        end

      true ->
        about_rounded(value)
    end
  end

  defp about(value, _pln) do
    cond do
      Decimal.gte?(value, 1_000_000) ->
        gettext("ok. %{amount} mln zł",
          amount: value |> Decimal.div(1_000_000) |> Decimal.round(1) |> decimal()
        )

      Decimal.gte?(value, 10_000) ->
        gettext("ok. %{amount} tys. zł",
          amount: value |> Decimal.div(1_000) |> Decimal.round(0) |> decimal()
        )

      true ->
        about_rounded(value)
    end
  end

  # The pound leads its amount in every language ("£12 thousand"), so it joins
  # the number and the sentence names no currency of its own.
  defp about_parts(value, "GBP", divisor, places) do
    amount = value |> Decimal.div(divisor) |> Decimal.round(places) |> decimal()
    {"£" <> amount, ""}
  end

  defp about_parts(value, currency, divisor, places) do
    {value |> Decimal.div(divisor) |> Decimal.round(places) |> decimal(), symbol(currency)}
  end

  defp about_rounded(value) do
    step = if Decimal.gte?(value, 1_000), do: 100, else: 10
    amount = value |> Decimal.div(step) |> Decimal.round(0) |> Decimal.mult(step) |> whole_price()
    gettext("ok. %{amount}", amount: amount)
  end

  @doc "A localized number of packs."
  def packs(count),
    do: ngettext("%{packs} paczka", "%{packs} paczki", count, packs: number(count))

  @doc ~S'Formats a whole number with no-break digit grouping: "1 299".'
  @spec number(integer()) :: String.t()
  def number(value) when is_integer(value), do: group(Integer.to_string(value))

  @doc ~S'Formats a date in the page language: "17 lipca 2026", "17 July 2026", "2026. július 17.".'
  @spec date(Date.t()) :: String.t()
  def date(%Date{} = date), do: language().date(date)

  @doc """
  A sentence with a date before its full stop, with one period: a Hungarian
  or Croatian date ends with its own ("2026. november 13."), so a sentence
  that adds one after it would show two, at its end or before the next
  sentence. `VerdictComponents.euro_rate_note/1`, the product's "on
  Cardmarket since" line and the pull-rate notes rely on it.
  """
  @spec sentence(String.t()) :: String.t()
  def sentence(text), do: String.replace(text, ~r/(?<!\.)\.\.(?!\.)/, ".")

  @doc ~S'A day and month: "6 listopada", "6 November", "november 6.".'
  @spec day_month(Date.t()) :: String.t()
  def day_month(%Date{} = date), do: language().day_month(date)

  @doc ~S'The days a deal runs: "2–8 listopada", "30 października – 5 listopada", "od 17 sierpnia".'
  @spec days(Date.t(), Date.t() | nil) :: String.t()
  def days(%Date{} = from, nil), do: gettext("od %{day}", day: day_month(from))
  def days(%Date{} = day, day), do: day_month(day)

  def days(%Date{month: month, year: year} = from, %Date{month: month, year: year} = to),
    do: language().days_in_month(from, to)

  def days(%Date{} = from, %Date{} = to), do: "#{day_month(from)} – #{day_month(to)}"

  @doc ~S'A short date for chart axes: "17 lip", "17 Jul", "júl. 17.".'
  @spec short_date(Date.t()) :: String.t()
  def short_date(%Date{} = date), do: language().short_date(date)

  defp language, do: Languages.get(Gettext.get_locale(TcgCheapWeb.Gettext))

  @doc ~S'How long ago a day was: "dziś", "wczoraj", "3 dni temu".'
  @spec days_ago(Date.t(), Date.t()) :: String.t()
  def days_ago(%Date{} = date, %Date{} = today) do
    case Date.diff(today, date) do
      days when days <= 0 -> gettext("dziś")
      1 -> gettext("wczoraj")
      days -> ngettext("%{count} dzień temu", "%{count} dni temu", days)
    end
  end

  @doc ~S'Days until a coming day: "dziś", "jutro", "za 4 dni".'
  @spec days_until(non_neg_integer()) :: String.t()
  def days_until(0), do: gettext("dziś")
  def days_until(1), do: gettext("jutro")
  def days_until(days), do: ngettext("za %{count} dzień", "za %{count} dni", days)

  # Gettext binds `count` to the raw integer, so the grouped number ("1 299")
  # goes in as `number`; any counted phrase with a grouped number needs it.
  @doc ~S'The count with its noun: "1 produkt", "5 produktów".'
  @spec products(integer()) :: String.t()
  def products(count),
    do: ngettext("%{number} produkt", "%{number} produkty", count, number: number(count))

  @doc ~S'The count with its noun: "1 oferta", "5 ofert".'
  @spec offers(integer()) :: String.t()
  def offers(count),
    do: ngettext("%{number} oferta", "%{number} oferty", count, number: number(count))

  @doc ~S'The count with its noun after "out of": the genitive in Polish ("z 62 ofert").'
  @spec offers_of(integer()) :: String.t()
  def offers_of(count),
    do: ngettext("%{number} oferty", "%{number} ofert", count, number: number(count))

  @doc ~S'The count with its noun: "1 dnia", "5 dni".'
  @spec days(integer()) :: String.t()
  def days(count),
    do: ngettext("%{number} dnia", "%{number} dni", count, number: number(count))

  @doc ~S'The count of a search in the language editions a filter leaves out.'
  @spec other_edition_products(integer()) :: String.t()
  def other_edition_products(count),
    do:
      ngettext(
        "%{number} produkt w innych wersjach językowych",
        "%{number} produkty w innych wersjach językowych",
        count,
        number: number(count)
      )

  @doc ~S'The count with its noun: "1 karta", "5 kart".'
  @spec cards(integer()) :: String.t()
  def cards(count),
    do: ngettext("%{number} karta", "%{number} karty", count, number: number(count))

  @doc ~S'The count with its noun after "has": the accusative in Polish ("Set liczy 1 kartę"), the form the sentence needs elsewhere ("Set ima 141 kartu", "Set ima 103 karte").'
  @spec cards_held(integer()) :: String.t()
  def cards_held(count),
    do: ngettext("%{number} kartę", "%{number} karty", count, number: number(count))

  @doc ~S'The count with its noun after "out of": the genitive in Polish ("z 141 kart"), the form the sentence needs elsewhere ("od 141 karte", "od 165 karata").'
  @spec cards_of(integer()) :: String.t()
  def cards_of(count),
    do: ngettext("%{number} karty", "%{number} kart", count, number: number(count))

  @doc ~S'The count with its noun: "1 sklepie", "5 sklepach"; follows "w". Czech changes the preposition with the numeral, so its phrase carries it: "ve 2 obchodech", "v 5 obchodech".'
  @spec in_shops(integer()) :: String.t()
  def in_shops(count) do
    shops = ngettext("%{number} sklepie", "%{number} sklepach", count, number: number(count))

    case language() do
      Languages.Czech -> czech_in(count) <> " " <> shops
      _language -> shops
    end
  end

  @doc ~S'A heading over what so many packs hold: "W 9 paczkach". In Czech the phrase carries the preposition, as in `in_shops/1`: "Ve 12 boosterech".'
  @spec in_packs(pos_integer()) :: String.t()
  def in_packs(count) do
    packs = ngettext("W %{count} paczce", "W %{count} paczkach", count)

    case language() do
      Languages.Czech -> String.capitalize(czech_in(count)) <> " " <> packs
      _language -> packs
    end
  end

  # Czech writes "ve" before the numerals whose first word starts with dv-, tř-,
  # čt- or st- ("ve dvou obchodech", "ve dvanácti", "ve dvaceti", "ve stu") and
  # "v" before the rest ("v pěti obchodech").
  defp czech_in(count) when count >= 1000 do
    thousands = div(count, 1000)
    if thousands == 1, do: "v", else: czech_in(thousands)
  end

  defp czech_in(count) when count >= 100, do: czech_hundreds(div(count, 100))
  defp czech_in(count) when count >= 20, do: czech_tens(div(count, 10))
  defp czech_in(count) when count in [2, 3, 4, 12, 13, 14], do: "ve"
  defp czech_in(_count), do: "v"

  defp czech_hundreds(hundreds) when hundreds in 1..4, do: "ve"
  defp czech_hundreds(_hundreds), do: "v"

  defp czech_tens(tens) when tens in 2..4, do: "ve"
  defp czech_tens(_tens), do: "v"

  @doc """
  The count with its noun after "at least": in the genitive in Polish ("co
  najmniej 3 sklepów"), in the form the sentence needs elsewhere ("alespoň 3
  obchody").
  """
  @spec shops(integer()) :: String.t()
  def shops(count),
    do: ngettext("%{number} sklepu", "%{number} sklepów", count, number: number(count))

  @doc ~S'The count with its noun: "1 booster", "5 boosterów".'
  @spec boosters(integer()) :: String.t()
  def boosters(count),
    do: ngettext("%{number} booster", "%{number} boostery", count, number: number(count))

  @doc ~S'The count with its noun: "1 puszkę", "5 puszek".'
  @spec tins(integer()) :: String.t()
  def tins(count),
    do: ngettext("%{number} puszkę", "%{number} puszki", count, number: number(count))

  @doc ~S'The count with its noun: "1 kolekcję", "5 kolekcji".'
  @spec collections(integer()) :: String.t()
  def collections(count),
    do: ngettext("%{number} kolekcję", "%{number} kolekcje", count, number: number(count))

  @doc ~S'How often a pull rate hits, in the page language: "1 na 5 paczek", "3 w każdej paczce".'
  @spec odds(Rate.t()) :: String.t()
  def odds(rate) do
    case Rate.odds(rate) do
      {:one_in, packs, _about?} ->
        one_in(packs)

      {:per_pack, cards} ->
        gettext("%{count} w każdej paczce", count: cards)

      {:hits, _percent, hits, packs} ->
        gettext("%{hits} z %{packs} paczek", hits: decimal(hits), packs: decimal(packs))
    end
  end

  # Whole packs from 10 up ("1 na 58 paczek"), one decimal below ("1 na 2,5
  # paczki"). No "ok.": the note above the table says these are estimates.
  defp one_in(packs) do
    packs = Decimal.round(packs, if(Decimal.lt?(packs, 10), do: 1, else: 0))

    if Decimal.integer?(packs) do
      count = Decimal.to_integer(packs)

      # "1 na 1 paczkę" is every pack.
      if count == 1,
        do: gettext("%{count} w każdej paczce", count: 1),
        else: one_in_packs(count)
    else
      gettext("1 na %{packs} paczki", packs: decimal(packs))
    end
  end

  defp one_in_packs(count),
    do: ngettext("1 na %{number} paczkę", "1 na %{number} paczki", count, number: number(count))

  @doc ~S'A decimal in the page language, grouped: "1,3" in Polish, "1.3" in English, "1 081".'
  @spec decimal(Decimal.t()) :: String.t()
  def decimal(value) do
    case value |> Decimal.normalize() |> Decimal.to_string(:normal) |> String.split(".") do
      [whole] ->
        number(String.to_integer(whole))

      [whole, fraction] ->
        number(String.to_integer(whole)) <> decimal_separator() <> fraction
    end
  end

  @doc ~S'A number already written out, with its percent sign as the page language sets it: "8,3%", "8,3 %".'
  @spec percent(String.t() | integer()) :: String.t()
  def percent(number), do: "#{number}#{language().percent_space()}%"

  defp decimal_separator, do: language().decimal_separator()

  # The currency after the amount ("1 299,99 zł") or, as Dutch writes it, before it ("€ 1.299,99").
  # The pound leads in every language the guide renders in ("£5.99"): its place
  # belongs to the currency, not to the language around it.
  defp with_currency(amount, "£"), do: "£" <> amount

  # The euro leads, with no space, only where the region writes it so
  # (the UK: "€9.34"): its place there belongs to the region, not to
  # the page language.
  defp with_currency(amount, "€") do
    if Region.current().euro_sign_first,
      do: "€" <> amount,
      else: language().with_currency(amount, "€")
  end

  defp with_currency(amount, symbol), do: language().with_currency(amount, symbol)

  defp currency_first?,
    do: String.starts_with?(with_currency("0", currency_symbol()), currency_symbol())

  defp group(digits) do
    {sign, digits} =
      case digits do
        "-" <> rest -> {"-", rest}
        rest -> {"", rest}
      end

    grouped =
      digits
      |> String.reverse()
      |> String.graphemes()
      |> Enum.chunk_every(3)
      |> Enum.map_join(language().thousands_separator(), &Enum.join/1)
      |> String.reverse()

    sign <> grouped
  end
end
