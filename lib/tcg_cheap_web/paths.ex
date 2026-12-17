defmodule TcgCheapWeb.Paths do
  @moduledoc """
  The guide's public paths. Each region has its own path segments in its
  language (`/pl/produkty/…`, `/hu/termekek/…`, `TcgCheap.Country.region/0`)
  under the same product, set and card slugs. A topic's page is the region's
  own article (`TcgCheapWeb.Article`) or, for the three Poland already had, the
  page it lists in `pages`; the bot page and the scanner exist only in the
  regions that list them.

  Poland's home page is the root (`/`), the page visitors from countries
  without a region of their own get too; its other pages keep the `/pl`
  prefix.

  A page is named by `parse/1` and built by `page_path/2`, which give the same
  page in another region (`switch/2`). The one-argument helpers build in the
  current region (`TcgCheapWeb.Region.current/0`). The router declares the
  same paths from the same regions.
  """

  use TcgCheapWeb, :verified_routes

  alias TcgCheap.Cards.{Bands, Graded}
  alias TcgCheapWeb.Region

  @type page ::
          :home
          | :products
          | :cards
          | {:product, String.t()}
          | {:expansion, String.t()}
          | {:card, String.t(), String.t()}
          | :booster_prices
          | :expensive_cards
          | :card_value
          | :graded_cards
          | {:article, atom()}
          | :bot
          | :scanner
          | :shops

  @doc "A page's path in a region, nil when the region does not have it."
  @spec page_path(Region.t(), page()) :: String.t() | nil
  # The home page ends with a slash, like the region's directory.
  def page_path(%Region{code: code} = region, :home),
    do: if(Region.poland?(region), do: "/", else: "/" <> code <> "/")

  def page_path(%Region{} = region, :products), do: join(region, [region.slugs.products])
  def page_path(%Region{} = region, :cards), do: join(region, [region.slugs.cards])

  def page_path(%Region{} = region, {:product, slug}),
    do: join(region, [region.slugs.products, slug])

  def page_path(%Region{} = region, {:expansion, slug}),
    do: join(region, [region.slugs.expansions, slug])

  def page_path(%Region{slugs: slugs} = region, {:card, set, card}),
    do: join(region, [slugs.expansions, set, slugs.cards, card])

  # A built-in page by its atom: the atoms the `page()` type names beside
  # the clauses above. Where the region lists no page on it, its own article
  # on the same topic answers (the three Poland pages are articles in the
  # other regions). Any other article topic goes as `{:article, topic}`
  # below, so a bare topic atom matches no clause here.
  def page_path(%Region{pages: pages} = region, page)
      when page in [
             :booster_prices,
             :expensive_cards,
             :card_value,
             :graded_cards,
             :bot,
             :scanner,
             :shops
           ] do
    case pages do
      %{^page => slug} ->
        join(region, [slug])

      %{} ->
        case TcgCheapWeb.Article.slug(region, page) do
          nil -> nil
          slug -> join(region, [slug])
        end
    end
  end

  # An article topic, or a built-in page a parsed path named by its topic:
  # the region's page for it where it lists one (Poland's three), else its
  # own article on the topic, else nil.
  def page_path(%Region{pages: pages} = region, {:article, topic}) do
    case pages do
      %{^topic => slug} ->
        join(region, [slug])

      %{} ->
        case TcgCheapWeb.Article.slug(region, topic) do
          nil -> nil
          slug -> join(region, [slug])
        end
    end
  end

  # Each segment encoded as a verified route encodes an interpolated one.
  defp join(%Region{code: code}, segments),
    do: "/" <> Enum.map_join([code | segments], "/", &encode/1)

  defp encode(segment), do: URI.encode(segment, &URI.char_unreserved?/1)

  @doc "The region and page of a guide path, :error for any other path."
  @spec parse(String.t()) :: {:ok, Region.t(), page()} | :error
  def parse("/"), do: {:ok, Region.poland(), :home}

  def parse(path) do
    with [code | segments] <- String.split(path, "/", trim: true),
         {:ok, region} <- Region.fetch(code),
         {:ok, page} <- parse_page(region, segments) do
      {:ok, region, page}
    else
      _other -> :error
    end
  end

  defp parse_page(_region, []), do: {:ok, :home}

  defp parse_page(%Region{slugs: slugs}, [segment]) when segment == slugs.products,
    do: {:ok, :products}

  defp parse_page(%Region{slugs: slugs}, [segment]) when segment == slugs.cards,
    do: {:ok, :cards}

  defp parse_page(%Region{slugs: slugs}, [segment, slug]) when segment == slugs.products,
    do: {:ok, {:product, slug}}

  defp parse_page(%Region{slugs: slugs}, [segment, slug]) when segment == slugs.expansions,
    do: {:ok, {:expansion, slug}}

  defp parse_page(%Region{slugs: slugs}, [segment, set, cards, card])
       when segment == slugs.expansions and cards == slugs.cards,
       do: {:ok, {:card, set, card}}

  defp parse_page(%Region{pages: pages} = region, [slug]) do
    case Enum.find(pages, fn {_page, page_slug} -> page_slug == slug end) do
      {page, ^slug} -> {:ok, page}
      nil -> parse_article(region, slug)
    end
  end

  defp parse_page(_region, _segments), do: :error

  defp parse_article(region, slug) do
    case TcgCheapWeb.Article.topic_for_slug(region, slug) do
      nil -> :error
      topic -> {:ok, {:article, topic}}
    end
  end

  @doc """
  The same page in another region, without its query (filters are the
  region's own), that region's card list when the page is the graded list and
  the region's shops have no slab (the page would answer 404 there), or its
  home page when it has no such page.
  """
  @spec switch(String.t(), Region.t()) :: String.t()
  def switch(path, %Region{} = to) do
    case parse(path) do
      {:ok, _from, :graded_cards} -> graded_or_cards(to)
      {:ok, _from, page} -> page_path(to, page) || page_path(to, :home)
      :error -> page_path(to, :home)
    end
  end

  defp graded_or_cards(%Region{} = to) do
    if Graded.any?(to.market),
      do: page_path(to, :graded_cards),
      else: page_path(to, :cards)
  end

  @doc """
  A path the domain gives in the Polish form without a region prefix
  (`/rozszerzenia/<set>/karty/<card>`, `/produkty/<slug>`), in the given
  region (by default the current one).
  """
  @spec localize(Region.t(), String.t()) :: String.t()
  def localize(region \\ Region.current(), "/" <> _rest = path) do
    {:ok, _region, page} = parse("/pl" <> path)
    page_path(region, page)
  end

  @spec home() :: String.t()
  def home, do: page_path(Region.current(), :home)

  @doc "The home page with its search (`q`)."
  @spec home(Enumerable.t()) :: String.t()
  def home(params), do: with_query(home(), params)

  @doc "The products list, the cards list's equal."
  @spec products() :: String.t()
  def products, do: page_path(Region.current(), :products)

  @doc "The products list with a query, as its filters write it."
  @spec products(Enumerable.t()) :: String.t()
  def products(params), do: with_query(products(), params)

  @spec cards() :: String.t()
  def cards, do: page_path(Region.current(), :cards)

  @spec cards(Enumerable.t()) :: String.t()
  def cards(params), do: with_query(cards(), params)

  @doc """
  The card list from the cheapest card first (`:asc`) or the dearest
  (`:desc`), by the Cardmarket trend each row shows.
  """
  @spec cards_sorted(:asc | :desc) :: String.t()
  def cards_sorted(direction) when direction in [:asc, :desc],
    do: cards(sort: Atom.to_string(direction))

  @doc """
  The card list of one of the market's price bands
  (`TcgCheap.Cards.Bands.all/1`): the first band holds the cheapest cards,
  and an index past the last band gives the whole list.
  """
  @spec cards_in_band(non_neg_integer()) :: String.t()
  def cards_in_band(index) when is_integer(index) and index >= 0 do
    case Enum.at(Bands.all(Region.current().market), index) do
      {_from, _to} = band -> cards(cena: Bands.value(band))
      nil -> cards()
    end
  end

  @doc """
  The graded cards list's path in the current region. The page answers 404
  where the shops have no slab today (`TcgCheap.Cards.Graded.any?/1`), which
  is why a link to it asks first.
  """
  @spec graded_cards() :: String.t() | nil
  def graded_cards, do: page_path(Region.current(), :graded_cards)

  @doc "The card scanner, a tool page, nil where the region has none."
  @spec scanner() :: String.t() | nil
  def scanner, do: page_path(Region.current(), :scanner)

  @spec product(String.t()) :: String.t()
  def product(slug), do: page_path(Region.current(), {:product, slug})

  @spec expansion(String.t()) :: String.t()
  def expansion(slug), do: page_path(Region.current(), {:expansion, slug})

  @spec expansion(String.t(), Enumerable.t()) :: String.t()
  def expansion(slug, params), do: with_query(expansion(slug), params)

  @doc """
  The Cardmarket expansion id a set page's slug ends in (`"obsidian-flames-5234"`),
  or `:error` for a slug without one.
  """
  @spec expansion_id(String.t()) :: {:ok, pos_integer()} | :error
  def expansion_id(slug) do
    case Regex.run(~r/-(\d+)\z/, slug) do
      [_, id] -> expansion_id_param(id)
      nil -> :error
    end
  end

  @doc "An expansion id written as a bare number, as the list's `rozszerzenie` filter has it."
  @spec expansion_id_param(String.t()) :: {:ok, pos_integer()} | :error
  def expansion_id_param(value) do
    case Integer.parse(value) do
      {id, ""} when id in 1..9_999_999 -> {:ok, id}
      _ -> :error
    end
  end

  @doc "An article's or the bot page's path in the current region, nil where it has none."
  @spec page(page()) :: String.t() | nil
  def page(page), do: page_path(Region.current(), page)

  @doc "A path's full URL on the site."
  @spec url(String.t()) :: String.t()
  def url(path), do: unverified_url(TcgCheapWeb.Endpoint, path)

  defp with_query(path, params) do
    case URI.encode_query(params) do
      "" -> path
      query -> path <> "?" <> query
    end
  end
end
