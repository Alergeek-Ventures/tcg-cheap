defmodule TcgCheapWeb.RegionText do
  @moduledoc """
  Sentences that name the current region's country, its shops or its
  currency (`TcgCheapWeb.Region.current/0`), one whole sentence per region.
  Languages inflect a country's name ("do Polski", "na Węgry",
  "Magyarországra"), so a country is never a placeholder in a sentence.

  Each region writes its own, as the callbacks below, in its country's
  module (`TcgCheap.Country`) and Gettext domain; these functions read the
  current region's.

  The card sentences speak of the region's shops where shops sell singles
  there (`TcgCheapWeb.Region.singles?/1`); elsewhere the card list's speak of
  Cardmarket prices alone, in sentences of every region. Pages only Poland
  has (the articles, the bot page) keep their Polish sentences in place.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.Region

  @doc ~S(The country's name in the page language, for the region control: "Węgry".)
  @callback name() :: String.t()

  @doc "The region hint's sentence, in the region's language (`TcgCheapWeb.Locale`)."
  @callback hint() :: String.t()

  @doc "The region hint's link to the region."
  @callback hint_switch() :: String.t()

  @doc ~S(The location control's error for a point outside the country: "…outside Hungary. Enter a town.")
  @callback location_outside() :: String.t()

  @doc ~S(The location control's example of a town to type, with its "e.g.", in the page language.)
  @callback town_example() :: String.t()

  @doc "The home page's search description."
  @callback home_description() :: String.t()

  @doc "The promise under the home link-preview card's headline."
  @callback social_promise() :: String.t()

  @doc "The promise under the products list's title."
  @callback products_promise() :: String.t()

  @doc "What the card list holds: under its title, and its search answer without figures."
  @callback cards_answer() :: String.t()

  @doc "The card list's title."
  @callback cards_title() :: String.t()

  @doc "A card page's full title, before the shorter ones without the country."
  @callback card_title(card :: String.t()) :: String.t()

  @doc "A card page's search description with its cheapest offer."
  @callback card_description(name :: String.t(), number :: String.t(), price :: String.t()) ::
              String.t()

  @doc "The card list's search answer with the number of cards in stock."
  @callback cards_in_stock(cards :: String.t()) :: String.t()

  @doc "A card page's verdict when no shop has the card in stock."
  @callback card_unavailable() :: String.t()

  @doc """
  The same where no shop selling singles is at home (`Region.own_singles?/1`):
  the card is in no shop that delivers to the country.
  """
  @callback card_unavailable_delivering() :: String.t()

  @doc "The same for screen readers, under the verdict."
  @callback card_unavailable_note() :: String.t()

  @doc "How a card's verdict is reached: its cheapest offer against Cardmarket with delivery."
  @callback card_method() :: String.t()

  @doc "A Cardmarket card price with delivery to the country, in a set's singles banner."
  @callback cardmarket_card_delivery() :: String.t()

  @doc "The foot of a set's singles banner: which prices include delivery."
  @callback singles_prices_note() :: String.t()

  @doc "A set page's search answer when it knows nothing else of the set."
  @callback expansion_fallback(expansion :: String.t()) :: String.t()

  @doc "A set's search answer when no shop has its booster in stock."
  @callback booster_out_of_stock(expansion :: String.t()) :: String.t()

  @doc "A product's search answer when no shop has it in stock."
  @callback product_out_of_stock(name :: String.t()) :: String.t()

  @doc """
  What a Cardmarket price with delivery includes: the region's tracked
  parcel (`TcgCheap.Country.region/0`).
  """
  @callback cardmarket_delivery() :: String.t()

  @doc """
  The line above a product list where shops abroad are compared with their
  delivery and the rows name only the shop; nil where the rows say it.
  """
  @callback list_prices_note() :: String.t() | nil

  @doc "How prices abroad reach the region's currency, under a product's verdict; nil for none."
  @callback foreign_shops_note() :: String.t() | nil

  @doc "Which shop prices include delivery, under a product's verdict, with the Cardmarket parcel."
  @callback shop_prices_note(shipping :: String.t()) :: String.t()

  @doc """
  The region's sentences in the Markdown pages' method (`TcgCheapWeb.PageMarkdown`,
  in the region's language like the rest of it): where prices come from, what
  bounds a good price over the history `window` (days) and what stands in with fewer shops.
  """
  @callback markdown_method(window :: pos_integer()) :: %{
              prices: String.t(),
              good_price: String.t(),
              few_shops: String.t()
            }

  @doc ~S(The shops page's title: "Sklepy i dostawa w Polsce".)
  @callback shops_title() :: String.t()

  @doc ~S(The shops page's search title: "Sklepy z Pokémon TCG i ceny dostawy w Polsce".)
  @callback shops_seo_title() :: String.t()

  @doc ~S(The heading over the region's shops: "Sklepy w Polsce".)
  @callback shops_domestic_title() :: String.t()

  @doc ~S|The first column of the sets table: "W sklepie w Polsce (cena bez dostawy, sklep)".|
  @callback shops_domestic_column() :: String.t()

  @doc ~S(The same column on a phone, where it repeats above every price: "W Polsce".)
  @callback shops_domestic_short() :: String.t()

  @doc ~S(The heading over the shops abroad: "Sklepy z zagranicy z dostawą do Polski".)
  @callback shops_abroad_title() :: String.t()

  @doc """
  Under the shops abroad's table: its counts are the shop's own products, not
  all of them deliverable there ("… nie wszystkie muszą być dostępne z
  dostawą do Polski").
  """
  @callback shops_abroad_note() :: String.t()

  @doc "The same heading with how many shops abroad deliver there."
  @callback shops_abroad_count(count :: String.t()) :: String.t()

  @doc "The lead's first sentence where the guide knows no shop in the country."
  @callback shops_no_shops() :: String.t()

  @doc "The lead's first sentence where no shop in the country has a sealed product in stock."
  @callback shops_no_stock() :: String.t()

  @doc "The lead's second sentence where no shop abroad delivers to the country."
  @callback shops_no_abroad() :: String.t()

  @doc "Said over an empty stock table where no shop in the country has anything in stock."
  @callback shops_none_in_stock() :: String.t()

  @optional_callbacks card_unavailable_delivering: 0

  defp country, do: Region.current().country
  defp singles?, do: Region.singles?(Region.current())
  defp own_singles?, do: Region.own_singles?(Region.current())

  @doc """
  Whether a shop abroad delivers to the current region's market at a price the
  guide knows (`TcgCheapWeb.Region.abroad?/2`), so a price from abroad there
  includes its delivery. `:sealed` (the default) asks about sealed products,
  `:singles` about single cards. A region without one says nothing about
  delivery from abroad.
  """
  @spec delivers_abroad?(:sealed | :singles) :: boolean()
  def delivers_abroad?(kind \\ :sealed), do: Region.abroad?(Region.current(), kind)

  def location_outside, do: country().location_outside()
  def town_example, do: country().town_example()
  def home_description, do: country().home_description()
  def social_promise, do: country().social_promise()
  def products_promise, do: country().products_promise()
  # Without singles shops the card list has only Cardmarket's prices.
  def cards_answer,
    do:
      if(singles?(),
        do: country().cards_answer(),
        else: gettext("Angielskie karty Pokémon TCG z ceną z Cardmarket.")
      )

  def cards_title,
    do:
      if(singles?(),
        do: country().cards_title(),
        else: gettext("Ceny kart Pokémon TCG na Cardmarket")
      )

  def card_title(card),
    do:
      if(singles?(),
        do: country().card_title(card),
        else: gettext("%{card} – cena karty Pokémon na Cardmarket", card: card)
      )

  def card_description(name, number, price), do: country().card_description(name, number, price)
  def cards_in_stock(cards), do: country().cards_in_stock(cards)

  def card_unavailable,
    do:
      if(own_singles?(),
        do: country().card_unavailable(),
        else: country().card_unavailable_delivering()
      )

  def card_unavailable_note, do: country().card_unavailable_note()
  def card_method, do: country().card_method()

  def cardmarket_card_delivery(abroad_only? \\ !own_singles?()),
    do: if(abroad_only?, do: gettext("bez dostawy"), else: country().cardmarket_card_delivery())

  # `bare_list?`: every card of the list is priced without delivery, as where no
  # singles shop is at home (`SinglesBanner.of_set/3`).
  def singles_prices_note(bare_list? \\ false),
    do:
      if(own_singles?() and not bare_list?,
        do: country().singles_prices_note(),
        else: gettext("Ceny bez dostawy.")
      )

  def expansion_fallback(expansion), do: country().expansion_fallback(expansion)
  def booster_out_of_stock(expansion), do: country().booster_out_of_stock(expansion)
  def product_out_of_stock(name), do: country().product_out_of_stock(name)
  def cardmarket_delivery, do: country().cardmarket_delivery()
  def list_prices_note, do: country().list_prices_note()
  def foreign_shops_note, do: country().foreign_shops_note()
  def shop_prices_note(shipping), do: country().shop_prices_note(shipping)
  def markdown_method(window), do: country().markdown_method(window)

  def shops_title, do: country().shops_title()
  def shops_seo_title, do: country().shops_seo_title()
  def shops_domestic_title, do: country().shops_domestic_title()
  def shops_domestic_column, do: country().shops_domestic_column()
  def shops_domestic_short, do: country().shops_domestic_short()
  def shops_abroad_title, do: country().shops_abroad_title()
  def shops_abroad_note, do: country().shops_abroad_note()
  def shops_abroad_count(count), do: country().shops_abroad_count(count)
  def shops_no_shops, do: country().shops_no_shops()
  def shops_no_stock, do: country().shops_no_stock()
  def shops_no_abroad, do: country().shops_no_abroad()
  def shops_none_in_stock, do: country().shops_none_in_stock()
end
