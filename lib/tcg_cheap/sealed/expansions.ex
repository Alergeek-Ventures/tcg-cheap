defmodule TcgCheap.Sealed.Expansions do
  @moduledoc """
  The expansions' names and the newest sets, read for every page of the
  site. They change with catalogue syncs and shop fetches, not with a search
  or a page, so they are shared (`TcgCheap.Sealed.Cache`).
  """

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{Cache, Market, ProductFacets}

  # How soon after the expansion names were read an unknown expansion id may
  # read them again: ids come from URLs, so crawlers ask for ones that do not
  # exist, and each replaced entry makes the VM scan every process.
  @names_refresh_gap_ms :timer.minutes(1)

  @doc """
  Every expansion's name by Cardmarket expansion id: the English TCGdex
  sets' and the sealed products' (which win). A catalogue sync can add an
  expansion while the names are cached: when one of `required_ids` is not
  among them they are read again, unless that was done a minute ago.
  """
  @spec names([integer()]) :: %{integer() => String.t()}
  def names(required_ids \\ []) do
    Cache.fetch_covering(
      :expansion_names,
      &read_names/0,
      fn names -> Enum.all?(required_ids, &Map.has_key?(names, &1)) end,
      @names_refresh_gap_ms
    )
  end

  # A release day the synced source does not have, for a set it does not list:
  # read from the publisher. It is used only where TCGdex has no day, so a set
  # it learns to date is not kept on this one. Each entry states its source and
  # the day it was read.
  @release_days %{
    # The 2025 World Championships decks, which TCGdex does not list:
    # https://www.pokemon.com/us/pokemon-tcg/product-gallery/2025-pokemon-tcg-world-championships-decks
    # says "Launch: June 05, 2026"; read on 2026-12-13.
    6454 => ~D[2026-06-05]
  }

  @doc """
  The release day of each expansion's TCGdex set that has one, else the day
  kept by hand for it, by Cardmarket expansion id. Shared like the names.
  """
  @spec released_on() :: %{integer() => Date.t()}
  def released_on do
    Cache.fetch(:expansion_release_dates, fn ->
      synced =
        Cards.list_sets!(
          query: [
            filter: [not: [is_nil: :cardmarket_expansion_id]],
            select: [:cardmarket_expansion_id, :language, :name, :released_on]
          ]
        )
        |> Cards.Set.by_expansion()
        |> Map.new(fn {id, set} -> {id, set.released_on} end)
        |> Map.reject(fn {_id, released_on} -> is_nil(released_on) end)

      Map.merge(@release_days, synced)
    end)
  end

  @doc """
  The English sets in the products list's set order for the market (sets
  with stock in its shops first, then newest first by release day, as
  `ProductFacets.read/2` orders them): the sets every page's footer
  links, first `count` of them. It orders, it does not filter. Shared.
  """
  @spec newest(pos_integer(), Market.t()) :: [%{id: integer(), name: String.t()}]
  def newest(count, %Market{} = market) do
    {:newest_expansions, market.code}
    |> Cache.fetch(fn ->
      %{query: "", kind: nil, edition: :en, expansion: nil}
      |> ProductFacets.read(market)
      |> Map.fetch!(:expansions)
      |> Enum.map(&Map.take(&1, [:id, :name]))
    end)
    |> Enum.take(count)
  end

  @doc """
  The English sets, latest release first whether or not in stock (the
  TCGdex set's `released_on`; sets without one last), with their logo, as
  the home page announces them. Shared for a few minutes.
  """
  @spec latest(pos_integer()) :: [
          %{
            id: integer(),
            name: String.t(),
            logo_url: String.t() | nil,
            released_on: Date.t() | nil
          }
        ]
  def latest(count) do
    :latest_expansions
    |> Cache.fetch(fn ->
      expansions =
        %{query: "", kind: nil, edition: :en, expansion: nil}
        |> ProductFacets.read(Market.poland())
        |> Map.fetch!(:expansions)

      released = released_on()

      expansions
      |> Enum.map(fn expansion ->
        expansion
        |> Map.take([:id, :name, :logo_url])
        |> Map.put(:released_on, released[expansion.id])
      end)
      |> Enum.sort_by(&(&1.released_on || ~D[0000-01-01]), {:desc, Date})
    end)
    |> Enum.take(count)
  end

  defp read_names do
    catalogue =
      Cards.list_sets!(query: [filter: [language: "en"]])
      |> Cards.Set.by_expansion()
      |> Map.new(fn {id, set} -> {id, set.name} end)

    sealed =
      ProductFacets.read(
        %{query: "", kind: nil, edition: nil, expansion: nil},
        Market.poland()
      ).expansions
      |> Map.new(&{&1.id, &1.name})

    Map.merge(catalogue, sealed)
  end
end
