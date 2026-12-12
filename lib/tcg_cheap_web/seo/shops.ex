defmodule TcgCheapWeb.SEO.Shops do
  @moduledoc """
  Search metadata of the shops page: which shops sell sealed Pokémon products
  in the region, what each charges for delivery, and which sets they have.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{Paths, Region, RegionText, SEO, ShopsText}

  @doc "`page` is `TcgCheap.Sealed.ShopDirectory.directory/1`."
  @spec metadata(map()) :: SEO.t()
  def metadata(page) do
    canonical = Paths.url(Paths.page(:shops))

    title = RegionText.shops_seo_title()

    # A region without a single shop has no page, so its alternates name only
    # the regions that do.
    indexed = Enum.filter(Region.all(), &ShopDirectory.available?(&1.market))

    SEO.compose(
      SEO.fit_title([title, RegionText.shops_title()]),
      SEO.fit_description([
        ShopsText.answer(page),
        ShopsText.basis()
      ]),
      canonical,
      alternates: SEO.alternates(:shops, indexed),
      social_image: SEO.home_image(),
      social_image_alt: SEO.home_image_alt(),
      structured_data:
        SEO.json_ld([
          %{"@type" => "CollectionPage", "name" => title, "url" => canonical},
          SEO.breadcrumbs([SEO.home_crumb(), {gettext("Sklepy i dostawa"), canonical}])
        ])
    )
  end
end
