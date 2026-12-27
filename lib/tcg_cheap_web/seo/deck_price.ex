defmodule TcgCheapWeb.SEO.DeckPrice do
  @moduledoc "Search metadata of the deck page, one address for the question and every answer."

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{DeckText, Paths, Region, SEO}

  @spec metadata() :: SEO.t()
  def metadata do
    canonical = Paths.url(Paths.page(:deck_price))
    title = gettext("Ile kosztuje talia Pokémon TCG")

    SEO.compose(
      title,
      SEO.fit_description([DeckText.lead()]),
      canonical,
      alternates: SEO.alternates(:deck_price, Region.all()),
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      structured_data:
        SEO.json_ld([
          %{
            "@type" => "WebApplication",
            "name" => title,
            "url" => canonical,
            "applicationCategory" => "ShoppingApplication",
            "operatingSystem" => "Any",
            "isAccessibleForFree" => true
          },
          SEO.breadcrumbs([SEO.home_crumb(), {title, canonical}])
        ])
    )
  end
end
