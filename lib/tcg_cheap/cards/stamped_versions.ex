defmodule TcgCheap.Cards.StampedVersions do
  @moduledoc """
  The stamped versions of a card that Cardmarket sells as products of their own,
  from `priv/cardmarket/stamped_ids.tsv`: a TCGdex card id, the Cardmarket
  product of the version and its stamp. The same picture with a stamp can cost
  many times the ordinary card.

  The list holds only versions whose product a source names: TCGdex gives each
  version of a card (`variants_detailed`) its stamp and its Cardmarket product.
  Two products that merely share a name are not enough. `scripts/stamped_ids.py`
  builds it, says what it leaves out and is run again for a new set.

  `TcgCheap.Cards.Card`'s own `cardmarket_id` stays the ordinary version's. The
  catalogue import stores the price of every single of the price guide, so these
  products' prices are in `TcgCheap.Cards.Price` already.
  """

  @path Path.expand("../../../priv/cardmarket/stamped_ids.tsv", __DIR__)
  @external_resource @path

  @versions @path
            |> File.read!()
            |> String.split("\n", trim: true)
            |> Enum.reject(&String.starts_with?(&1, "#"))
            |> Enum.map(fn line ->
              [card, product, stamp] = String.split(line, "\t")
              {card, %{cardmarket_id: String.to_integer(product), stamp: stamp}}
            end)
            |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))

  @type t :: %{cardmarket_id: pos_integer(), stamp: String.t()}

  @doc "The stamped versions of a TCGdex card, in the list's order; none for most cards."
  @spec of(String.t()) :: [t()]
  def of(tcgdex_id), do: Map.get(@versions, tcgdex_id, [])
end
