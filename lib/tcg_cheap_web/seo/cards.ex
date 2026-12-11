defmodule TcgCheapWeb.SEO.Cards do
  @moduledoc """
  Search metadata of the card list. It stands beside the products list as
  its equal: people search for card prices as much as for boosters. Narrowed
  by a search or an expansion it stays out of search, as the products list
  does.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Format, Paths, Region, RegionText, SEO, SocialImage}

  @doc """
  `market` is the region's singles market (`TcgCheap.Cards.SinglesBanner.market/1`);
  nil for a chosen expansion's list, which has no market of its own, and in
  a region without singles shops.
  """
  @spec metadata(map(), map() | nil) :: SEO.t()
  def metadata(params, market) do
    canonical = Paths.url(Paths.cards())

    SEO.compose(
      RegionText.cards_title(),
      SEO.fit_description(answer(market)),
      canonical,
      social_image:
        if(market,
          do: SEO.social_image(Paths.cards(), SocialImage.Cards.version(market)),
          else: SEO.home_image()
        ),
      social_image_alt: if(market, do: RegionText.cards_title(), else: SEO.home_image_alt()),
      alternates: SEO.alternates(:cards),
      robots:
        if(Enum.any?(~w(q rozszerzenie cena sort), &Map.has_key?(params, &1)),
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
  @spec filtered_description(non_neg_integer()) :: String.t()
  def filtered_description(in_stock), do: SEO.fit_description(in_stock_answer(in_stock))

  defp answer(nil),
    do: [RegionText.cards_answer()]

  defp answer(market), do: in_stock_answer(market.in_stock, market.cheaper)

  # The page's count of the cards in stock, the share undercutting Cardmarket
  # when it has one, and what the list prices each card with.
  defp in_stock_answer(in_stock, cheaper \\ 0) do
    [
      RegionText.cards_in_stock(Format.cards(in_stock)),
      cheaper > 0 && cheaper_than_cardmarket(cheaper),
      gettext("Najniższa cena i ocena każdej karty.")
    ]
    |> Enum.filter(&is_binary/1)
  end

  # A card's price and its Cardmarket reference are both with or both without
  # delivery (`Guide.for_card/2`), so a list may mix the two: the count says
  # nothing of delivery where a shop is at home.
  defp cheaper_than_cardmarket(count) do
    if Region.own_singles?(Region.current()),
      do: gettext("%{count} z nich taniej niż na Cardmarket.", count: Format.number(count)),
      else:
        gettext("%{count} z nich taniej niż na Cardmarket, bez dostawy.",
          count: Format.number(count)
        )
  end
end
