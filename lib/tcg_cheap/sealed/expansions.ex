defmodule TcgCheap.Sealed.Expansions do
  @moduledoc """
  The expansions' names and the newest sets, read for every page of the
  site. They change with catalogue syncs and shop fetches, not with a search
  or a page, so they are shared (`TcgCheap.Sealed.Cache`).
  """

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.{Cache, Market, Product, ProductFacets}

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
    6454 => ~D[2026-06-05],
    # https://www.pokemon.com/us/pokemon-tcg/mega-evolution-flowing-fists says
    # "Release Date February 06, 2027"; read on 2026-12-25.
    6974 => ~D[2027-02-06]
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

  # The release day of a product that does not come out with its set, or has
  # none, by Cardmarket product id: read from the publisher, or from two independent sources while
  # the publisher has no page for it. Each entry states its sources and the day
  # they were read.
  @product_release_days %{
    # https://www.pokemon.com/us/pokemon-tcg/product-gallery/valentines-box says
    # "Launch: January 15, 2027"; read on 2026-12-31. Its boosters come in it.
    923_872 => ~D[2027-01-15],
    923_873 => ~D[2027-01-15],
    # https://www.pokemon.com/us/pokemon-tcg/product-gallery/pokemon-day-2027-collection
    # says "Launch: January 29, 2027"; read on 2026-12-31.
    923_874 => ~D[2027-01-29],
    # The Wonderful Waters Mini Tins:
    # https://www.pokemon.com/us/pokemon-tcg/product-gallery/wonderful-waters-mini-tin
    # says "Launch: January 29, 2027"; read on 2026-12-31.
    923_878 => ~D[2027-01-29],
    923_879 => ~D[2027-01-29],
    923_880 => ~D[2027-01-29],
    923_881 => ~D[2027-01-29],
    923_882 => ~D[2027-01-29],
    # Filed under Delta Reign, which came out three months before it:
    # https://www.pokemon.com/us/pokemon-tcg/product-gallery/mega-rayquaza-ex-premium-tournament-collection
    # says "Launch: February 12, 2027"; read on 2026-12-31.
    920_176 => ~D[2027-02-12],
    # The Heroic Charge Tins, which pokemon.com does not list yet: "February 12th"
    # at https://www.pokebeach.com/2026/12/heroic-charge-tins-revealed-for-february-featuring-pikachu-ex-eevee-ex-and-mega-rayquaza-ex
    # and at https://x.com/magicmadhouse/status/2128091145485857051, a shop; read
    # on 2026-12-31. A British shop says 13 February.
    927_186 => ~D[2027-02-12],
    927_187 => ~D[2027-02-12],
    927_188 => ~D[2027-02-12],
    # The Mega Evolution Stacking Tins and their display, which pokemon.com does
    # not list yet: "Mar 6, 2027" at the distributor's
    # https://www.acdd.com/pokemon-tcg-stacking-tin-display-q1-2027-6 and at
    # https://icv2.com/articles/news/view/64154/mega-charizard-x-y-gardevoir-showcased-new-pokemon-tcg-tins;
    # read on 2026-12-31.
    929_432 => ~D[2027-03-06],
    929_433 => ~D[2027-03-06],
    929_434 => ~D[2027-03-06],
    929_435 => ~D[2027-03-06],
    # The Mega Lucario Z ex Premium Collection, not at pokemon.com yet either:
    # https://www.acdd.com/pokemon-tcg-mega-lucario-z-premium-collection and
    # https://icv2.com/articles/news/view/64148/the-pokemon-company-unveils-mega-lucario-z-premium-collection-slated-q1-2027
    # say 6 March; read on 2026-12-31.
    929_455 => ~D[2027-03-06],
    # The Simplified Chinese Gem Pack Vol. 8 (https://www.pokemon.cn/tcg/product/25063.html)
    # and New Year gift box (https://www.pokemon.cn/tcg/product/25076.html): on sale
    # from 15 January 2027; read on 2026-12-31.
    929_428 => ~D[2027-01-15],
    929_429 => ~D[2027-01-15],
    929_430 => ~D[2027-01-15]
  }

  @doc """
  The day kept by hand for a product that does not come out with a set, or nil:
  most products do (`released_on/0`).
  """
  @spec own_release_day(Product.t()) :: Date.t() | nil
  def own_release_day(%{cardmarket_id: id}) when is_integer(id),
    do: Map.get(@product_release_days, id)

  @doc "The day a product comes out: its own, else its set's in `released_on` (`released_on/0`)."
  @spec release_day(Product.t(), %{integer() => Date.t()}) :: Date.t() | nil
  def release_day(product, released_on),
    do: own_release_day(product) || Map.get(released_on, product.cardmarket_expansion_id)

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
