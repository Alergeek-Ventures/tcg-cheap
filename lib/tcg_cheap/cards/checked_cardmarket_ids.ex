defmodule TcgCheap.Cards.CheckedCardmarketIds do
  @moduledoc """
  Cardmarket product ids checked by hand for cards TCGdex links wrongly or
  not at all, from `priv/cardmarket/card_ids.tsv`: a TCGdex card id, the Cardmarket
  product it is (empty when no product can be told apart, or its trend is far
  from what it sells for) and the evidence.

  TCGdex gives some printings of a set one id (a common and its secret rare,
  a holo and non-holo rare, two trainer kit halves) and points some sets at
  another set's products, which showed one card another's price. The list
  was checked on 2026-11-12 against Cardmarket's singles catalogue (a
  product's name carries the card's attacks), the Cardmarket link and price
  Limitless TCG shows for each card number, and pokemontcg.io's Cardmarket
  prices. The Hidden Fates Shiny Vault and four older promo sets, whose cards
  TCGdex gives almost no ids, were added the same way on 2026-12-25, and both Gym
  sets, Best of Game and the remaining cards without an id in sets that have
  them on 2026-12-26.

  Limitless and TCGdex sometimes link a second product of the same card: a
  promo, a stamped copy or a later printing. The set's own product usually
  stands between its neighbours' ids, was added with them and has a reverse-holo
  price. The Sun & Moon starters are an exception, added before their set.
  `TcgCheap.Cards.Sync` applies the list over TCGdex's answers.
  """

  @path Path.expand("../../../priv/cardmarket/card_ids.tsv", __DIR__)
  @external_resource @path

  @ids @path
       |> File.read!()
       |> String.split("\n", trim: true)
       |> Enum.reject(&String.starts_with?(&1, "#"))
       |> Map.new(fn line ->
         [card, product | _evidence] = String.split(line, "\t")
         {card, if(product == "", do: nil, else: String.to_integer(product))}
       end)

  @doc "The checked product id of a TCGdex card (nil: none), or :error when it was not checked."
  @spec fetch(String.t()) :: {:ok, pos_integer() | nil} | :error
  def fetch(tcgdex_id), do: Map.fetch(@ids, tcgdex_id)

  @doc "Every checked TCGdex card id with its product id."
  @spec all() :: %{String.t() => pos_integer() | nil}
  def all, do: @ids
end
