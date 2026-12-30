defmodule TcgCheapWeb.DeckText do
  @moduledoc "The words the deck page shares with its search metadata and its Markdown version."

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Format, RegionText}

  @spec title() :: String.t()
  def title, do: gettext("Ile kosztuje twoja talia")

  @spec lead() :: String.t()
  def lead,
    do:
      gettext(
        "Wklej listę z Pokémon TCG Live lub Limitless. Policzymy, w których sklepach kupisz talię najtaniej razem z dostawą i ile kosztuje na Cardmarket."
      )

  @spec examples_title() :: String.t()
  def examples_title, do: gettext("Najtańsze talie turniejowe")

  @doc "Where the decks come from; the link to their lists follows it."
  @spec tournament(map()) :: String.t()
  def tournament(%{name: name, date: date}),
    do:
      gettext("%{tournament}, %{date}, top 64. Ceny w sklepach z dostawą, listy:",
        tournament: name,
        date: Format.day_month(date)
      )

  @doc "How much the deck asks of its player (`TcgCheap.Cards.DeckExamples`)."
  @spec difficulty(0..3) :: String.t()
  def difficulty(0), do: gettext("na początek")
  def difficulty(1), do: gettext("łatwa")
  def difficulty(2), do: gettext("średnia")
  def difficulty(3), do: gettext("trudna")

  @spec difficulty_note() :: String.t()
  def difficulty_note,
    do:
      gettext(
        "Trudność to nasza ocena w skali od 0 do 3: im więcej kropek, tym więcej decyzji w każdej turze."
      )

  @doc "The note on difficulty where the page has its words and no dots."
  @spec difficulty_words_note() :: String.t()
  def difficulty_words_note,
    do:
      gettext("Trudność to nasza ocena: im trudniejsza talia, tym więcej decyzji w każdej turze.")

  @doc "What the Cardmarket cards in the examples' prices leave out for the region's buyers; nil for nothing."
  @spec cardmarket_note(map()) :: String.t() | nil
  def cardmarket_note(%{decks: decks}) do
    if Enum.any?(decks, &(&1.from_cardmarket > 0 or &1.whole_order)),
      do: RegionText.cardmarket_price_note()
  end

  @doc "What an example costs in one order at Cardmarket; nil when not every card has a price there."
  @spec whole_order(map()) :: String.t() | nil
  def whole_order(%{whole_order: nil}), do: nil

  def whole_order(%{whole_order: price}),
    do: gettext("całość na Cardmarket ok. %{price}", price: Format.shop_price(price))

  @doc ~S'What a price is for: "w tym 5 kart z Cardmarket", "cała talia" or "43 z 46 kart".'
  @spec priced_cards(map()) :: String.t()
  def priced_cards(%{from_cardmarket: count, found: total, total: total}) when count > 0,
    do:
      ngettext(
        "w tym %{number} karta z Cardmarket",
        "w tym %{number} karty z Cardmarket",
        count,
        number: Format.number(count)
      )

  def priced_cards(%{found: found, total: total}), do: found(found, total)

  @spec place(pos_integer()) :: String.t()
  def place(place), do: gettext("%{place}. miejsce", place: place)

  @doc ~S'"cała talia" or "43 z 46 kart".'
  @spec found(non_neg_integer(), pos_integer()) :: String.t()
  def found(total, total), do: gettext("cała talia")

  def found(found, total),
    do: gettext("%{found} z %{cards}", found: found, cards: Format.cards_of(total))
end
