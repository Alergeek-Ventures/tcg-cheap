defmodule TcgCheapWeb.SEO.Expansion do
  @moduledoc """
  Search metadata of a set's page, which is what people search for by name:
  "<set> cena", "<set> drop rate", "<set> lista kart". Its list narrowed by
  a search or a filter stays out of search.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Sealed.Catalogue

  alias TcgCheapWeb.{
    Format,
    OfferComponents,
    Paths,
    Region,
    RegionText,
    SEO,
    ShopsText,
    SocialImage
  }

  @doc "The set page's path: the expansion's name plus its Cardmarket id, like a product's."
  @spec path(integer(), String.t()) :: String.t()
  def path(id, name), do: Paths.expansion(Catalogue.slug(name, id))

  @doc "The set page's full URL."
  @spec url(integer(), String.t()) :: String.t()
  def url(id, name), do: Paths.url(path(id, name))

  @doc "`page` is `TcgCheap.Sealed.SetPage.read/3`."
  @spec metadata(
          map(),
          %{:id => integer(), :name => String.t(), optional(atom()) => any()},
          map()
        ) ::
          SEO.t()
  def metadata(params, %{id: id, name: name}, page) do
    canonical = url(id, name)

    SEO.compose(
      SEO.fit_title(titles(name, page)),
      SEO.fit_description(snippet(name, page)),
      canonical,
      social_image:
        if(Region.singles?(Region.current()),
          do: SEO.social_image(path(id, name), SocialImage.Expansion.version(name, page)),
          else: SEO.home_image()
        ),
      social_image_alt:
        if(Region.singles?(Region.current()),
          do: gettext("%{expansion}: najcenniejsze karty i ceny", expansion: name),
          else: SEO.home_image_alt()
        ),
      alternates: SEO.alternates({:expansion, Catalogue.slug(name, id)}),
      robots:
        if(Enum.any?(~w(q rodzaj wersja sort), &Map.has_key?(params, &1)),
          do: "noindex, follow",
          else: "index, follow"
        ),
      structured_data: SEO.json_ld(SEO.breadcrumbs([SEO.all_products_crumb(), {name, canonical}]))
    )
  end

  # A set whose cards Polish shops sell is searched for its card prices too,
  # and for its boosters' when it has one.
  defp titles(name, %{set: %{singles: %{in_stock: in_stock}} = set, booster: nil})
       when in_stock > 0,
       do:
         Enum.filter(
           [
             set.pull_rates && gettext("%{expansion} – ceny kart i drop rate", expansion: name),
             gettext("%{expansion} – ceny kart Pokémon TCG", expansion: name),
             gettext("%{expansion} – ceny kart", expansion: name),
             name
           ],
           &is_binary/1
         )

  defp titles(name, %{set: %{singles: %{in_stock: in_stock}} = set})
       when in_stock > 0,
       do:
         Enum.filter(
           [
             set.pull_rates &&
               gettext("%{expansion} – ceny kart i boosterów, drop rate", expansion: name),
             gettext("%{expansion} – ceny kart i boosterów Pokémon TCG", expansion: name),
             gettext("%{expansion} – ceny kart i boosterów", expansion: name),
             gettext("%{expansion} – ceny kart", expansion: name),
             name
           ],
           &is_binary/1
         )

  defp titles(name, %{set: %{pull_rates: %{}}}),
    do: [
      gettext("%{expansion} – ceny, drop rate i lista kart Pokémon TCG", expansion: name),
      gettext("%{expansion} – ceny, drop rate i lista kart", expansion: name),
      name
    ]

  defp titles(name, %{set: %{rarities: [_ | _]}}),
    do: [
      gettext("%{expansion} – ceny i lista kart Pokémon TCG", expansion: name),
      gettext("%{expansion} – ceny i lista kart", expansion: name),
      name
    ]

  defp titles(name, _page),
    do: [
      gettext("%{expansion} – ceny boosterów, ETB i boxów Pokémon TCG", expansion: name),
      gettext("%{expansion} – ceny boosterów, ETB i boxów", expansion: name),
      name
    ]

  @doc """
  The set page's answer, in sentences, for its top and its search snippet:
  the single booster's cheapest price, or a coming set's cheapest pre-order
  and release day, the rarest pull rates, the number of cards and the dearest
  one.
  """
  @spec answer(String.t(), %{
          :set => map() | nil,
          :booster => map() | nil,
          optional(atom()) => any()
        }) :: [String.t()]
  def answer(name, page),
    do: Enum.map(snippet(name, page), &(&1 |> List.wrap() |> hd()))

  # The answer's sentences as `SEO.fit_description/1` takes them: the pull rates
  # in two wordings, the longer first.
  defp snippet(name, %{set: set, booster: booster} = page) do
    [
      preorder_sentence(page[:preorder]) || booster_sentence(name, booster),
      release_sentence(page),
      set && pull_rates_wordings(set.pull_rates),
      set && cards_sentence(set)
    ]
    |> Enum.reject(&is_nil/1)
    |> case do
      [] ->
        [RegionText.expansion_fallback(name)]

      sentences ->
        sentences
    end
  end

  # Said with the booster nobody has yet, as the page's banner says it.
  defp release_sentence(%{booster: %{verdict: %{premiere: _date}}, preorder: nil}), do: nil

  defp release_sentence(page),
    do: page[:releases_on] && ShopsText.set_release(%{released_on: page.releases_on})

  defp preorder_sentence(nil), do: nil

  defp preorder_sentence(%{product: product, verdict: %{cheapest: cheapest}}),
    do:
      gettext("%{product}: przedsprzedaż od %{price} – %{shop}.",
        product: product.name,
        price: Format.price(cheapest.price),
        shop: OfferComponents.quoted_shop_name(cheapest, OfferComponents.delivered_term(cheapest))
      )

  defp booster_sentence(_name, nil), do: nil
  defp booster_sentence(_name, %{verdict: %{premiere: date}}), do: ShopsText.not_released(date)

  defp booster_sentence(name, %{verdict: %{cheapest: nil}}),
    do: RegionText.booster_out_of_stock(name)

  defp booster_sentence(name, %{verdict: %{cheapest: cheapest}, preorder?: true}),
    do:
      gettext("Booster %{expansion}: przedsprzedaż od %{price} – %{shop}.",
        expansion: name,
        price: Format.price(cheapest.price),
        shop: OfferComponents.quoted_shop_name(cheapest, OfferComponents.delivered_term(cheapest))
      )

  defp booster_sentence(name, %{verdict: %{cheapest: cheapest}}),
    do:
      gettext("Booster %{expansion}: najtaniej teraz %{price} – %{shop}.",
        expansion: name,
        price: Format.price(cheapest.price),
        shop: OfferComponents.quoted_shop_name(cheapest, OfferComponents.delivered_term(cheapest))
      )

  @doc """
  The two rarest pull rates, as the page's table states them, and the rarest
  alone, for a snippet with less room (`SEO.fit_description/1`); nil without
  rates, and for another set's rates standing in: a snippet has no room for
  the table's caveat.
  """
  @spec pull_rates_wordings(map() | nil) :: [String.t(), ...] | nil
  def pull_rates_wordings(%{borrowed_from: borrowed}) when not is_nil(borrowed), do: nil

  def pull_rates_wordings(%{rates: [_ | _] = rates}) do
    for count <- [2, 1] do
      odds =
        Enum.map_join(Enum.take(rates, count), ", ", &"#{&1.rarity} #{Format.odds(&1.rate)}")

      gettext("Szansa na drop (pull rates): %{odds}.", odds: odds)
    end
  end

  def pull_rates_wordings(_pull_rates), do: nil

  defp cards_sentence(%{card_count: 0}), do: nil

  defp cards_sentence(%{card_count: count, top_cards: []}),
    do: gettext("Set liczy %{cards}.", cards: Format.cards_held(count))

  # The dearest card's price is its Cardmarket one in the region's currency,
  # where shops sell singles.
  defp cards_sentence(%{card_count: count, top_cards: [top | _]}) when top != nil do
    if Region.singles?(Region.current()),
      do: dearest_card_sentence(count, top),
      else: cards_sentence(%{card_count: count, top_cards: []})
  end

  defp dearest_card_sentence(count, top),
    do:
      gettext("Set liczy %{cards}, najdroższa to %{card} (%{price}, bez dostawy).",
        cards: Format.cards_held(count),
        card: top.card.name,
        price: Format.price(top.price)
      )
end
