defmodule TcgCheap.Cards.Bands do
  @moduledoc """
  The price bands the guide reads a card in, as each region defines them in
  its own file, in `bands:` beside its currency: the value guide charts its
  spread in them and the card list filters by them. A band is named in whole
  units of the currency, or a fraction of one where the region has an edge
  below it ("1–2 zł", "0,25–0,50 €"): the last band is open, the first one
  holds the prices below its upper edge.

  The edges are the currency's own, not a scaled copy of Poland's: a euro
  market reads its cheap cards in cents, a forint market in hundreds, so each
  country's amounts fall between its own edges. A region that defines no
  bands has none: its card list then offers no price filter and its value
  guide no spread, rather than another currency's edges.
  """

  alias TcgCheap.Sealed.Market

  @typedoc "A band's edges in the market's currency; the last band has no upper edge."
  @type band :: {Decimal.t(), Decimal.t() | nil}

  @typedoc """
  What the card list's price filter names: a band, or the cards Cardmarket
  has no price for, which no band holds.
  """
  @type choice :: band() | :missing

  @doc """
  The band edges in the market's currency, lowest first, from zero; none for
  a market whose region defines none.
  """
  @spec edges(Market.t()) :: [Decimal.t()]
  def edges(%Market{bands: bands}), do: bands || []

  @doc "The market's bands, each `{from, to}`; the last one's `to` is nil."
  @spec all(Market.t()) :: [band()]
  def all(%Market{} = market) do
    case edges(market) do
      [] -> []
      [first | rest] -> Enum.zip([first | rest], rest ++ [nil])
    end
  end

  @doc ~S(The choice as the card list's cena parameter: "0-1", "1-2", "1000-", "brak".)
  @spec value(choice()) :: String.t()
  def value(:missing), do: "brak"
  def value({from, nil}), do: number(from) <> "-"
  def value({from, to}), do: number(from) <> "-" <> number(to)

  defp number(%Decimal{} = value), do: Decimal.to_string(value, :normal)

  @doc """
  The band a `cena` parameter names, `:missing` for the cards without a
  Cardmarket price, nil for any other value.
  """
  @spec parse(String.t() | nil, Market.t()) :: choice() | nil
  def parse("brak", %Market{}), do: :missing

  def parse(value, %Market{} = market) when is_binary(value),
    do: Enum.find(all(market), &(value(&1) == value))

  def parse(_value, _market), do: nil
end
