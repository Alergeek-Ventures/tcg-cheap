defmodule TcgCheapWeb.SEO.Single do
  @moduledoc """
  Search metadata of a card's page. `social_image` is the designed
  link-preview card (`TcgCheapWeb.SocialImage.Single`), not the card's
  picture, which stays in the structured data.
  """

  use TcgCheapWeb, :verified_routes
  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards

  alias TcgCheapWeb.{
    Format,
    ListingComponents,
    OfferComponents,
    Paths,
    Region,
    RegionText,
    SEO,
    SocialImage,
    VerdictComponents
  }

  @doc "`page` is `TcgCheap.Cards.Guide.page/4`."
  @spec metadata(map()) :: SEO.t()
  def metadata(page) do
    card = page.card
    number = Cards.Guide.printed_number(card)
    canonical = Paths.url(page.path)
    # A search result states the card's lowest price, whichever printing has it.
    answer = Cards.Guide.cheapest_answer(page)
    description = description(page, answer, number)
    card_name = "#{card.name} #{number} #{page.expansion_name}"
    short_name = "#{card.name} #{card.number} #{page.expansion_name}"
    singles? = Region.singles?(Region.current())

    SEO.compose(
      # A long name drops the set total ("014/159" → "014"), then "Pokémon",
      # before it drops "cena karty".
      SEO.fit_title([
        RegionText.card_title(card_name),
        gettext("%{card} – cena karty Pokémon", card: card_name),
        gettext("%{card} – cena karty Pokémon", card: short_name),
        gettext("%{card} – cena karty", card: card_name),
        gettext("%{card} – cena karty", card: short_name),
        card_name
      ]),
      description,
      canonical,
      # Matches Cards.Guide.sitemap_cards/1: a card without an offer leaves the
      # index until one returns. A region without singles shops has only
      # Cardmarket's price to show, so its card pages stay out of search, with
      # the home page's link preview.
      robots: if(answer && singles?, do: "index, follow", else: "noindex, follow"),
      social_image:
        if(singles?,
          do: SEO.social_image(page.path, SocialImage.Single.version(page)),
          else: SEO.home_image()
        ),
      social_image_alt: if(singles?, do: card_name, else: SEO.home_image_alt()),
      structured_data:
        SEO.json_ld(
          List.wrap(product_node(page, answer, description, canonical)) ++
            [
              SEO.breadcrumbs([
                SEO.all_products_crumb(),
                {page.expansion_name,
                 SEO.Expansion.url(card.tcgdex_set.cardmarket_expansion_id, page.expansion_name)},
                {card.name, canonical}
              ])
            ]
        )
    )
  end

  @doc """
  The answer that opens the page's Markdown: the search description, naming
  the shop's delivery where it costs more than the card
  (`OfferComponents.dearer_delivery/1`), as the page's opening sentence does.
  """
  @spec markdown_answer(map()) :: String.t()
  def markdown_answer(page) do
    answer = Cards.Guide.cheapest_answer(page)

    description(
      page,
      answer,
      Cards.Guide.printed_number(page.card),
      answer && OfferComponents.dearer_delivery(answer.cheapest)
    )
  end

  defp description(page, answer, number, delivery \\ nil) do
    card = page.card

    cond do
      not Region.singles?(Region.current()) ->
        # Without singles shops the page shows Cardmarket's price alone.
        unoffered_card(page, number)

      answer ->
        # The price of any printing but the normal one names its printing, and
        # that of a copy in a stated condition its condition.
        note = ListingComponents.print_note(answer.cheapest, card.name)
        printed = if note, do: "#{number} (#{note})", else: number

        SEO.fit_description([
          card.name |> card_description(printed, answer) |> with_delivery(delivery),
          if(rated_print?(page, answer), do: verdict_sentence(answer.verdict)),
          trend_sentence(Cards.Guide.answer_trend(page, answer)),
          gettext("Ceny, stan i warianty karty.")
        ])

      # A shop whose delivery price here is unknown has it: its offer is on the
      # page but gives no answer, and the page's badge says the same.
      Enum.any?(page.offers, &(&1.in_stock and is_nil(&1.grading))) ->
        SEO.fit_description([
          unoffered_card(page, number),
          RegionText.card_unavailable() <> "."
        ])

      graded_in_stock(page) > 0 ->
        graded_description(page, number)

      true ->
        SEO.fit_description([
          unoffered_card(page, number),
          gettext("Teraz żaden sklep nie ma tej karty na stanie.")
        ])
    end
  end

  defp with_delivery(sentence, nil), do: sentence

  defp with_delivery(sentence, delivery),
    do: String.trim_trailing(sentence, ".") <> ", " <> delivery <> "."

  # The page rates one print alone, so the price of another one stands without
  # a verdict here too.
  defp rated_print?(page, answer) do
    answer.variant == Cards.Guide.primary(page).variant and
      not Cards.Guide.misread_unknown?(page, answer)
  end

  # Only graded copies are in stock.
  defp graded_description(page, number) do
    if cardmarket_price?(page),
      do:
        gettext(
          "%{name} %{number}: brak ofert bez gradingu na stanie w sklepach. Sprawdź referencję Cardmarket i pozostałe oferty.",
          name: page.card.name,
          number: number
        ),
      else:
        SEO.fit_description([
          "#{page.card.name} #{number}, #{page.expansion_name}.",
          gettext("Karty z oceną (PSA, CGC): %{count}", count: graded_in_stock(page)) <> "."
        ])
  end

  defp graded_in_stock(page),
    do: Enum.count(page.offers, &(&1.in_stock and not is_nil(&1.grading)))

  # A card without a Cardmarket price promises none.
  defp unoffered_card(page, number) do
    if cardmarket_price?(page),
      do:
        gettext("%{name} %{number}: cena na Cardmarket i warianty karty.",
          name: page.card.name,
          number: number
        ),
      else: "#{page.card.name} #{number}, #{page.expansion_name}."
  end

  defp cardmarket_price?(page), do: Enum.any?(page.answers, & &1.reference)

  # The description is read without the page, so a price with no delivery in it
  # says so.
  defp card_description(name, number, answer) do
    price = Format.price(answer.cheapest.price)

    cond do
      not OfferComponents.bare_card_price?(answer.cheapest) ->
        RegionText.card_description(name, number, price)

      OfferComponents.free_delivery?(answer.cheapest) ->
        gettext("%{name} %{number}: od %{price} z darmową dostawą.",
          name: name,
          number: number,
          price: price
        )

      true ->
        gettext("%{name} %{number}: od %{price} bez dostawy.",
          name: name,
          number: number,
          price: price
        )
    end
  end

  defp trend_sentence(nil), do: nil
  defp trend_sentence(trend), do: VerdictComponents.cardmarket_sentence(trend)

  defp verdict_sentence(verdict), do: VerdictComponents.single_verdict_label(verdict) <> "."

  # Like a sealed product's: only current, in-stock, ungraded offers at their
  # compared price in the region's currency (a shop only listed has none), and
  # only the answer's variant, so the price range starts at the "od"
  # price the description states. Without an answer there's no
  # Product block, as Google requires offers on one.
  defp product_node(_page, nil, _description, _canonical), do: nil

  defp product_node(page, answer, description, canonical) do
    offers =
      for offer <- page.offers,
          offer.in_stock and is_nil(offer.grading) and offer.variant == answer.variant,
          price = page.compared[offer.id],
          do: %{offer | price: price}

    product = %{
      "@type" => "Product",
      "name" =>
        "#{page.card.name} #{Cards.Guide.printed_number(page.card)} #{page.expansion_name}",
      "description" => description,
      "url" => canonical,
      "category" => gettext("Karta Pokémon TCG"),
      "offers" => SEO.aggregate_offer(offers, page.market.currency, canonical)
    }

    # The card picture the page shows, from our own mirror.
    if page.image,
      do:
        Map.put(
          product,
          "image",
          unverified_url(TcgCheapWeb.Endpoint, Cards.Image.detail_url(page.image))
        ),
      else: product
  end
end
