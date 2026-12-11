defmodule TcgCheapWeb.SEO.GradedCards do
  @moduledoc """
  Search metadata of the graded cards list: cards in a grading company's
  slab, with the shop's asking price beside the cheapest ungraded offer of the
  same card. The answer states today's counts, read with the page.

  The page is indexed, with the other regions' alternates, only where shops
  have a graded card today; elsewhere it is thin and the route answers 404.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards.Graded
  alias TcgCheapWeb.{Format, Paths, Region, SEO}

  @doc """

  `result` is `TcgCheap.Cards.Graded.graded/2`.
  """
  @spec metadata(map()) :: SEO.t()
  def metadata(result) do
    canonical = Paths.url(Paths.page(:graded_cards))
    title = gettext("Gradowane karty Pokémon w sklepach")

    SEO.compose(
      title,
      SEO.fit_description(answer(result)),
      canonical,
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      robots: if(result.graded == 0, do: "noindex, follow", else: "index, follow"),
      alternates: SEO.alternates(:graded_cards, indexed()),
      structured_data:
        SEO.json_ld(%{
          "@type" => "CollectionPage",
          "name" => title,
          "url" => canonical
        })
    )
  end

  # The regions whose shops have a graded card today. A region without one is
  # noindex, so no other region may name it as this page's alternate.
  defp indexed, do: Enum.filter(Region.all(), &Graded.any?(&1.market))

  defp answer(%{graded: 0}),
    do: [gettext("Dziś żaden sklep, który sprawdzamy, nie ma karty z oceną na stanie.")]

  defp answer(%{graded: graded, graded_shops: shops, raw: raw, raw_shops: raw_shops}) do
    [
      gettext(
        "Dziś %{graded} z oceną w %{graded_shops}; %{raw} bez oceny w %{raw_shops}. Liczymy tylko angielskie karty.",
        graded: Format.offers(graded),
        graded_shops: Format.in_shops(shops),
        raw: Format.offers(raw),
        raw_shops: Format.in_shops(raw_shops)
      ),
      gettext(
        "Obok ceny gradowanej karty pokazujemy cenę tej samej karty bez gradingu i trend Cardmarket."
      )
    ]
  end
end
