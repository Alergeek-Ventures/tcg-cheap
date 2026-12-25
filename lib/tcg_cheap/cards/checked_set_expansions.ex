defmodule TcgCheap.Cards.CheckedSetExpansions do
  @moduledoc """
  Cardmarket expansions checked by hand for English sets whose first cards
  TCGdex gives no Cardmarket product id, from
  `priv/cardmarket/set_expansions.tsv`: a TCGdex set id, the Cardmarket
  expansion holding its cards and the evidence. `TcgCheap.Cards.SetSync`
  takes it over the expansion it would derive. The cards' own product ids
  are in `TcgCheap.Cards.CheckedCardmarketIds`.
  """

  @path Path.expand("../../../priv/cardmarket/set_expansions.tsv", __DIR__)
  @external_resource @path

  @expansions @path
              |> File.read!()
              |> String.split("\n", trim: true)
              |> Enum.reject(&String.starts_with?(&1, "#"))
              |> Map.new(fn line ->
                [set, expansion | _evidence] = String.split(line, "\t")
                {set, String.to_integer(expansion)}
              end)

  @doc "The checked Cardmarket expansion of an English TCGdex set, or :error when it was not checked."
  @spec fetch(String.t()) :: {:ok, pos_integer()} | :error
  def fetch(tcgdex_set_id), do: Map.fetch(@expansions, tcgdex_set_id)
end
