defmodule TcgCheapWeb.SocialImage.Single do
  @moduledoc """
  A card's preview: the scan on the left, the name and the answer beside it.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.Cards
  alias TcgCheap.Sealed.Market

  alias TcgCheapWeb.{
    Format,
    ListingComponents,
    OfferComponents,
    Region,
    SocialImage
  }

  alias TcgCheapWeb.SocialImage.{Answer, Picture, Text}

  # Versions hash what a preview draws, as drawn: a price to the unit of the
  # currency it shows, not the day's exact conversion, so a preview is drawn
  # again only when it would look different.

  @doc "A version of what the preview shows (`TcgCheap.Cards.Guide.page/4`)."
  @spec version(map()) :: String.t()
  def version(page) do
    %{cheapest: cheapest} = answer_row(page)
    badge = ListingComponents.card_badge(page)

    price =
      if cheapest,
        do: {Format.price(cheapest.price), cheapest.shop},
        else: (answer = cardmarket_answer(page)) && elem(answer, 0)

    drawn =
      {page.card.name, page.card.number, page.expansion_name, page.image, badge.status,
       badge.label, price, page.abroad_only?}

    cheaper = ListingComponents.cheaper_printing_line(page)

    SocialImage.version(
      cond do
        cheaper -> {drawn, cheaper}
        Cards.Guide.lower_print?(page) -> {drawn, :lower_print}
        true -> drawn
      end
    )
  end

  @doc """
  The preview from its guide page (`TcgCheap.Cards.Guide.page/4`).
  `{:partial, jpeg}` is a preview drawn without a scan that could not be
  fetched.
  """
  @spec draw(map()) :: SocialImage.result()
  def draw(page) do
    margin = SocialImage.margin()

    SocialImage.with_slot(fn ->
      scan = Picture.scan(page.image)
      scan_width = Picture.scan_width()

      {column, art} =
        case scan do
          {:ok, png} -> {72 + scan_width + 56, Picture.draw_scan(png, 72, margin, scan_width, 0)}
          _none -> {margin + 16, nil}
        end

      width = SocialImage.width() - margin - column
      {answer, answer_height} = answer(page, column, width)

      logo_height = 48
      title_top = margin + logo_height + 40
      facts = Text.wrap("#{page.card.number} · #{page.expansion_name}", 22, :mono, width, 1)
      room = SocialImage.height() - margin - answer_height - 32 - title_top - 44

      {size, title} =
        Text.fit_title(Text.normalize(page.card.name), width, room, 2, [
          96,
          84 | Text.title_sizes()
        ])

      line = round(size * 0.96)

      preview =
        SocialImage.render([
          SocialImage.background(),
          art,
          SocialImage.logo(column, margin, logo_height),
          Text.lines(title, column, title_top, size, line, :display, :ink),
          Text.lines(facts, column, title_top + length(title) * line + 14, 22, 30, :mono, :muted),
          answer
        ])

      Picture.partial(preview, [scan])
    end)
  end

  # The normal print's answer, or the first print a shop has in stock.
  defp answer_row(page),
    do: Enum.find(page.answers, & &1.cheapest) || hd(page.answers)

  defp answer(page, x, width) do
    %{cheapest: cheapest} = answer_row(page)

    # The badge the card's page shows, worded by the page itself.
    badge = ListingComponents.card_badge(page)

    cheaper = ListingComponents.cheaper_printing_line(page)

    {price, line} =
      case {cheapest, cardmarket_answer(page)} do
        {%{price: price}, _cardmarket} ->
          {{Format.price(price), 104, :ink}, shop_line(cheapest, Cards.Guide.lower_print?(page))}

        {nil, {value, label}} ->
          {{value, 68, :muted}, label}

        {nil, nil} ->
          {nil, gettext("Teraz żaden sklep nie ma tej karty na stanie.")}
      end

    # One note, as two would push the answer into the title. A card without a
    # shop at home has no delivery in its shop price; its shop line says so too.
    notes =
      cond do
        cheaper ->
          [cheaper]

        cheapest && page.abroad_only? && !OfferComponents.free_delivery?(cheapest) ->
          [gettext("Cena bez dostawy")]

        true ->
          []
      end

    Answer.stack(badge, price, line, notes, x, width)
  end

  # Where another print has the lowest price, this one is not called the
  # cheapest, as on the page.
  defp shop_line(offer, false),
    do: gettext("najtaniej teraz: %{shop}", shop: OfferComponents.card_shop_name(offer))

  defp shop_line(offer, true), do: OfferComponents.card_shop_name(offer)

  # What the page answers for a card no shop has: its Cardmarket trend, the
  # amount and its label as the page writes them.
  defp cardmarket_answer(page) do
    if Region.singles?(Region.current()) do
      with %Decimal{} = reference <- answer_row(page).reference do
        {Format.limit_price(reference),
         gettext("trend na Cardmarket, bez dostawy · wszystkie języki i stany kart")}
      end
    else
      with %Decimal{} = value <- cardmarket_price(page) do
        {Format.limit_price(value), gettext("cena na Cardmarket")}
      end
    end
  end

  # The Cardmarket trend in the page's market currency.
  defp cardmarket_price(%{price: %{trend: trend}, rate: rate, market: market}),
    do: Market.in_market(trend, rate, market)

  defp cardmarket_price(_page), do: nil
end
