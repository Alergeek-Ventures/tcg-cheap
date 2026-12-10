defmodule TcgCheapWeb.SEO.Scanner do
  @moduledoc """
  Search metadata of the card scanner: a tool whose answer depends on what the
  visitor points the camera at, so it stays out of the index (its links do
  not) and it has no Markdown version.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Paths, SEO}

  @spec metadata() :: SEO.t()
  def metadata do
    canonical = Paths.url(Paths.page(:scanner))

    SEO.compose(
      gettext("Skaner kart Pokémon – rozpoznaj kartę aparatem"),
      gettext(
        "Skieruj aparat na kartę Pokémon: rozpoznamy ją w twojej przeglądarce i pokażemy, ile kosztuje w sklepach."
      ),
      canonical,
      robots: "noindex, follow",
      markdown: nil,
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      structured_data:
        SEO.json_ld(
          SEO.breadcrumbs([
            SEO.all_products_crumb(),
            {gettext("Skaner kart"), canonical}
          ])
        )
    )
  end
end
