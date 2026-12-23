defmodule TcgCheapWeb.SEO.Cards do
  @moduledoc """
  Search metadata of the card list. It stands beside the products list as
  its equal: people search for card prices as much as for boosters. Narrowed
  by a search or an expansion it stays out of search, as the products list
  does.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Format, Paths, RegionText, SEO, SocialImage}

  @doc """
  `market` is the region's singles market (`TcgCheap.Cards.SinglesBanner.market/1`);
  nil for a chosen expansion's list, which has no market of its own, and in
  a region without singles shops. `count` is the list's own counter.
  """
  @spec metadata(map(), map() | nil, non_neg_integer()) :: SEO.t()
  def metadata(params, market, count) do
    canonical = Paths.url(Paths.cards())

    SEO.compose(
      RegionText.cards_title(),
      SEO.fit_description(answer(market, count)),
      canonical,
      social_image:
        if(market,
          do: SEO.social_image(Paths.cards(), SocialImage.Cards.version(market)),
          else: SEO.home_image()
        ),
      social_image_alt: if(market, do: RegionText.cards_title(), else: SEO.home_image_alt()),
      alternates: SEO.alternates(:cards),
      robots:
        if(Enum.any?(~w(q rozszerzenie cena sort dostepne), &Map.has_key?(params, &1)),
          do: "noindex, follow",
          else: "index, follow"
        ),
      structured_data:
        SEO.json_ld(%{
          "@type" => "CollectionPage",
          "name" => RegionText.cards_title(),
          "url" => canonical
        })
    )
  end

  @doc """
  A filtered list's description: its cards in stock, never the whole site's,
  with the list's standing sentence. Only a region with singles shops states
  such a count (see `TcgCheapWeb.PageMarkdown`); the others keep the page's
  own Cardmarket sentence.
  """
  @spec filtered_description(non_neg_integer(), boolean()) :: String.t()
  def filtered_description(count, shops_only \\ true)

  def filtered_description(in_stock, true),
    do: SEO.fit_description(in_stock_answer(in_stock))

  def filtered_description(count, false),
    do:
      SEO.fit_description([
        gettext("Karty na liście: %{cards}.", cards: Format.cards(count)),
        gettext("Cena: trend Cardmarket, bez wysyłki.")
      ])

  # A list without a market of its own still prices each card with the
  # Cardmarket trend, so its description says that too.
  defp answer(nil, _count),
    do:
      [RegionText.cards_answer(), gettext("Cena: trend Cardmarket, bez wysyłki.")]
      |> Enum.filter(&is_binary/1)

  # The list shows every card, so it counts them beside those in stock.
  defp answer(market, count) do
    [
      RegionText.cards_in_stock(Format.cards(market.in_stock)),
      gettext("Karty na liście: %{cards}.", cards: Format.cards(count)),
      gettext("Cena: trend Cardmarket, bez wysyłki.")
    ]
    |> Enum.filter(&is_binary/1)
  end

  # The page's count of the cards in stock and what its rows price each card
  # with: the Cardmarket trend, as the page states it above the list. The
  # price basis is worded shortly here, as the count alone can fill the
  # description's length (`SEO.fit_description/1`).
  defp in_stock_answer(in_stock) do
    [
      RegionText.cards_in_stock(Format.cards(in_stock)),
      gettext("Cena: trend Cardmarket, bez wysyłki.")
    ]
    |> Enum.filter(&is_binary/1)
  end
end
