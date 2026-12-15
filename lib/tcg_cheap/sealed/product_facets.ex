defmodule TcgCheap.Sealed.ProductFacets do
  @moduledoc """
  What the language, kind and expansion filters of the product list offer
  under the other filters (`TcgCheap.Sealed.ProductList`).
  """

  alias TcgCheap.Sealed

  alias TcgCheap.Sealed.{
    Editions,
    ExpansionLogo,
    Expansions,
    Kinds,
    Market,
    ProductList,
    Stock
  }

  @doc """
  Product counts per language edition and per kind (the chosen kind stays,
  with none), and the named expansions (English ones first, then the other
  language editions in turn; within each, those with a product in stock
  first, then newest first by the set's release date, else the day its
  first product joined the catalogue) with their logo when one is
  mirrored: the English TCGdex logo, else the one set for the expansion.
  The sets with stock first are those with stock in `market`'s shops: for
  Poland the availability stored on each product, for another market whether
  one of the products left by the other filters is among the products its
  shops have in stock now (`TcgCheap.Sealed.Stock`), whose
  expansions lead the same way.
  """
  @spec read(ProductList.filters(), Market.t()) :: %{
          editions: [{atom(), pos_integer()}],
          kinds: [{atom(), non_neg_integer()}],
          expansions: [
            %{
              id: integer(),
              name: String.t(),
              edition: atom(),
              logo_url: String.t() | nil,
              count: non_neg_integer()
            }
          ]
        }
  def read(filters, %Market{} = market) do
    # One grouped read for all three: each count leaves out its own filter.
    groups = Sealed.count_product_facets!(filters.query)

    editions =
      groups
      |> on_shelf(filters.kind)
      |> matching(cardmarket_expansion_id: filters.expansion)
      |> sum_by(& &1.edition)

    kinds =
      groups
      |> matching(edition: filters.edition, cardmarket_expansion_id: filters.expansion)
      |> sum_by(& &1.kind)

    %{
      editions: for(edition <- Editions.all(), count = editions[edition], do: {edition, count}),
      kinds:
        for(
          kind <- Kinds.all(),
          count = kinds[kind] || (filters.kind && kind in Kinds.members(filters.kind) && 0),
          do: {kind, count}
        ),
      expansions:
        groups
        |> on_shelf(filters.kind)
        |> matching(edition: filters.edition)
        |> expansions(filters, market_in_stock(market))
    }
  end

  @doc """
  How many products a search finds in the language editions the chosen one
  leaves out: the facet counts are the same search with the edition filter
  dropped.
  """
  @spec other_edition_count(map(), [{atom(), pos_integer()}]) :: non_neg_integer()
  def other_edition_count(%{query: query, edition: chosen}, editions)
      when query != "" and not is_nil(chosen) do
    for {edition, count} <- editions, edition != chosen, reduce: 0 do
      sum -> sum + count
    end
  end

  def other_edition_count(_filters, _editions), do: 0

  defp on_shelf(groups, nil), do: groups
  defp on_shelf(groups, kind), do: Enum.filter(groups, &(&1.kind in Kinds.members(kind)))

  defp matching(groups, filters) do
    Enum.filter(groups, fn group ->
      Enum.all?(filters, fn {field, value} ->
        is_nil(value) or Map.fetch!(group, field) == value
      end)
    end)
  end

  # Products per key, summed over the groups.
  defp sum_by(groups, key) do
    Enum.reduce(
      groups,
      %{},
      &Map.update(&2, key.(&1), &1.count, fn count -> count + &1.count end)
    )
  end

  # The products in stock in the market, for another market than Poland,
  # whose stored availability counts Polish shops: the ids Stock already
  # reads for the market. A group of the filtered read counts as stocked
  # when one of its own products is among them, as Poland's flag counts
  # the availability stored on those same products. Poland keeps its flag.
  @spec market_in_stock(Market.t()) :: MapSet.t(Ecto.UUID.t()) | nil
  defp market_in_stock(%Market{code: "pl"}), do: nil

  defp market_in_stock(%Market{} = market),
    do: Stock.in_stock_ids(market, DateTime.utc_now())

  defp expansions(groups, filters, in_stock) do
    logos = ExpansionLogo.mirrored_urls()
    released = Expansions.released_on()

    expansions =
      groups
      |> named_expansions(logos, released, in_stock)
      |> Enum.sort_by(&(&1.newest || ~D[1990-01-01]), {:desc, Date})
      |> Enum.sort_by(&(!&1.available?))
      |> Enum.sort_by(&Enum.find_index(Editions.all(), fn edition -> edition == &1.edition end))
      |> Enum.map(&Map.drop(&1, [:available?, :newest]))

    expansions ++ chosen_elsewhere(filters.expansion, expansions, logos)
  end

  # The chosen expansion stays listed, with no products, when the other
  # filters leave none of it.
  defp chosen_elsewhere(nil, _expansions, _logos), do: []

  defp chosen_elsewhere(id, expansions, logos) do
    if Enum.any?(expansions, &(&1.id == id)) do
      []
    else
      Sealed.count_product_facets!()
      |> Enum.filter(&(&1.cardmarket_expansion_id == id))
      |> named_expansions(logos, Expansions.released_on(), nil)
      |> Enum.map(&(&1 |> Map.drop([:available?, :newest]) |> Map.put(:count, 0)))
    end
  end

  defp named_expansions(groups, logos, released, in_stock) do
    groups
    |> Enum.filter(&(&1.cardmarket_expansion_id && &1.set_name))
    |> Enum.group_by(& &1.cardmarket_expansion_id)
    |> Enum.map(fn {id, groups} ->
      %{
        id: id,
        name: most_common(groups, & &1.set_name),
        edition: most_common(groups, & &1.edition),
        logo_url: Map.get(logos, id),
        count: Enum.sum_by(groups, & &1.count),
        available?:
          case in_stock do
            nil -> Enum.any?(groups, & &1.available?)
            stocked -> Enum.any?(groups, &group_stocked?(&1, stocked))
          end,
        # A product Cardmarket adds to an old set later must not make it new.
        newest: Map.get(released, id) || first_added(groups)
      }
    end)
  end

  # One filtered group's products against the market's in-stock ids: the
  # same products Poland's stored flag was read from, for this market.
  @spec group_stocked?(map(), MapSet.t(Ecto.UUID.t())) :: boolean()
  defp group_stocked?(group, stocked),
    do: Enum.any?(group.product_ids, &MapSet.member?(stocked, &1))

  defp first_added(groups) do
    groups
    |> Enum.map(& &1.first_added)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(Date, fn -> nil end)
  end

  defp most_common(groups, field),
    do: groups |> sum_by(field) |> Enum.max_by(&elem(&1, 1)) |> elem(0)
end
