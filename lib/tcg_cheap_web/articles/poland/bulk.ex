defmodule TcgCheapWeb.Articles.Poland.Bulk do
  @moduledoc """
  Poland's "Bulk kart Pokémon: ile to daje i co z tym zrobić": what a stack of
  cards that are not sold one by one is worth at a buy-back, how many cards sit
  in the two lowest price bands, how those bands are counted, and how to check
  on a card's page whether one card is worth more than the whole stack.

  The buy-back rate and its conditions are Card Gallery's own page, read on
  `@facts_checked_on`. `TcgCheapWeb.Articles.Poland.WhereToSell` reads the
  same page for its shop row, so a change to the rate, the conditions or the
  date must touch both articles; no other shop's rate is quoted or collected.

  The bands, their labels, their counts and the example cards come at render
  time from `TcgCheap.Cards.Guide.browse/3`, on one basis: the Cardmarket
  trend without delivery. The bands are the region's own in
  `TcgCheap.Countries.Poland`.

  The page opens on a mosaic of the lowest band's own cards, then draws what it
  prices: the two lowest bands as one bar, split between them, and the rate
  times a hundred cards as one line beside a drawn stack. The bar's colours
  only tell the two bands apart and its legend names both, so no colour has to
  be remembered.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Bands, Guide}
  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Card Gallery's bulk rate and the day its page was read: the same page, the
  # same value and the same date as `WhereToSell`'s shop row.
  @facts_checked_on ~D[2026-12-12]
  @bulk_rate Decimal.new("0.10")
  @bulk_example 100

  # The tile row under the answer prices four cards of the lowest band; the
  # page opens on twelve of them, six of them enough for a phone's two rows.
  @tiles 4
  @mosaic 12
  @mosaic_least 6

  @impl true
  def topic, do: :bulk

  @impl true
  def slug, do: "bulk-kart-pokemon"

  @impl true
  def title(_data), do: "Bulk kart Pokémon: ile to daje i co z tym zrobić"

  @impl true
  def description(%{total: total, under: under}) when total > 0 do
    "Card Gallery płaci " <>
      Format.price(@bulk_rate) <>
      " za kartę w bulku. Dziś w dwóch najniższych przedziałach cenowych jest " <>
      Format.cards_held(total) <> " z trendem Cardmarket " <> under <> "."
  end

  def description(_no_prices) do
    "Co to jest bulk, ile płaci za niego skup i jak sprawdzić, czy pojedyncza karta " <>
      "nie jest warta więcej niż stos."
  end

  @impl true
  def updated_on(_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    [{lowest, _index} | _rest] =
      region.market |> Bands.all() |> Enum.with_index()

    bands =
      region.market
      |> Bands.all()
      |> Enum.take(2)
      |> Enum.with_index()
      |> Enum.map(&band_row(&1, region.market))

    lowest_rows = bulk_rows(lowest, region.market)
    rows = lowest_rows ++ second_rows(region.market)

    tiles =
      lowest_rows
      |> Enum.sort_by(&is_nil(&1.image))
      |> Enum.take(@tiles)

    %{
      bands: bands,
      total: bands |> Enum.map(& &1.count) |> Enum.sum(),
      under: under_label(List.last(bands)),
      examples: Enum.map(tiles, &example_tile(&1, region)),
      mosaic: mosaic(rows, tiles),
      own_singles: Shops.own_singles?(region.market),
      cards_path: Paths.page_path(region, :cards),
      selling_path: Paths.page_path(region, {:article, :where_to_sell}),
      facts_checked_on: @facts_checked_on
    }
  end

  defp band_row({{_from, _to} = band, index}, market) do
    {_cards, _more, count} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

    %{
      label: label(band),
      from: elem(band, 0),
      to: elem(band, 1),
      path: Paths.cards_in_band(index),
      count: count
    }
  end

  # The lowest band's cards as one read, so the tiles and the opening mosaic
  # never show different cards. Only the rarities the cited buy-back takes as
  # bulk are in it, with a trend to price them by, so no card the rate would
  # refuse stands in either row.
  defp bulk_rows(band, market) do
    {cards, _more, _count} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

    Enum.filter(cards, &(&1.card.rarity in ["Common", "Uncommon"] and &1.cardmarket_trend))
  end

  # The second counted band, after the cheapest: the mosaic draws both, so every
  # card in it is under the label the number sentence uses.
  defp second_rows(market) do
    case Bands.all(market) |> Enum.at(1) do
      nil -> []
      band -> bulk_rows(band, market)
    end
  end

  # The page's opening picture: the same bands as pictures of their cards, in the
  # order the list gives them, so a reload shows the same twelve. The four the
  # tile row already prices stay out while the band holds enough others, so one
  # card never stands on the page twice: by card, and by name too, because two
  # printings of one Pokémon read as the same card to a reader. A card with no
  # photograph cannot stand in it, and fewer than six leave the page without a
  # mosaic.
  defp mosaic(rows, tiles) do
    with_photo = Enum.filter(rows, & &1.image)
    taken = MapSet.new(tiles, & &1.card.id)
    named = MapSet.new(tiles, & &1.card.name)

    others =
      Enum.reject(with_photo, fn row ->
        MapSet.member?(taken, row.card.id) or MapSet.member?(named, row.card.name)
      end)

    pool = if length(others) >= @mosaic, do: others, else: with_photo

    if length(pool) < @mosaic_least do
      []
    else
      pool
      |> Enum.take(@mosaic)
      |> Enum.map(&%{src: &1.image, alt: ""})
    end
  end

  defp example_tile(row, region) do
    %{
      name: row.card.name,
      price: Format.price(row.cardmarket_trend),
      meta:
        [row.card.rarity, row.card.number, row.expansion_name]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" · "),
      path: Paths.localize(region, row.path),
      image: row.image
    }
  end

  defp label({from, nil}), do: "od " <> Format.band_price(from)

  defp label({from, to}) do
    if Decimal.equal?(from, Decimal.new("0")),
      do: "poniżej " <> Format.band_price(to),
      else: Format.band_range(from, to)
  end

  defp under_label(nil), do: ""

  defp under_label(%{to: nil, from: from}), do: "od " <> Format.band_price(from)
  defp under_label(%{to: to}), do: "poniżej " <> Format.band_price(to)

  # The home page's cover: one of the cheapest cards the page shows, so the
  # tile carries a picture of the band it talks about.
  @impl true
  def cover(%{examples: examples}) do
    case Enum.find(examples, & &1.image) do
      nil -> nil
      tile -> %{picture: tile.image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:intro, %{lead: lead(data), chips: [], opening: opening(data)}},
      example_section(data),
      what_section(data),
      buyback_section(data),
      {:note, facts_note(data)},
      {:h2, "Źródła"},
      {:sources, sources()}
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{total: 0}) do
    "Card Gallery płaci " <>
      Format.price(@bulk_rate) <>
      " za kartę w bulku. Dziś w dwóch najniższych przedziałach cenowych nie ma żadnej " <>
      "karty z trendem Cardmarket."
  end

  defp lead(%{total: total, under: under}) do
    "Card Gallery płaci za bulk od sztuki: " <>
      Format.price(@bulk_rate) <>
      " za kartę. Dziś w dwóch najniższych przedziałach cenowych jest " <>
      Format.cards_held(total) <> " z trendem Cardmarket " <> under <> "."
  end

  # The opening figure: the band's cards themselves, drawn from the
  # catalogue's own pictures at no more than their own width, with the one
  # line that says what they are and on what basis they were picked.
  defp opening(%{mosaic: []}), do: []

  defp opening(%{mosaic: cards} = data) do
    [{:card_mosaic, %{cards: cards, caption: mosaic_caption(data)}}]
  end

  defp mosaic_caption(%{under: under, total: total, own_singles: own_singles}) do
    "Karty, które dziś kosztują " <>
      under <>
      ": takie trafiają do bulku. Wybrane z " <>
      Format.cards_of(total) <>
      " w tych dwóch przedziałach" <>
      if(own_singles, do: ", na stanie w polskich sklepach", else: "") <> "."
  end

  defp example_section(%{examples: []}), do: []

  defp example_section(%{examples: examples}) do
    [
      {:h2, "Karty z najniższego przedziału"},
      {:p,
       "Cena na każdym kafelku to trend Cardmarket, bez kosztu dostawy. Link prowadzi " <>
         "na stronę karty z tym samym trendem, cenami sklepów i oceną oferty."},
      {:cards, examples}
    ]
  end

  defp what_section(data) do
    [
      {:h2, "Co to jest bulk"},
      {:p, what_text()},
      {:spread, spread(data)},
      {:p, count_text(data)}
    ]
    |> Enum.reject(&is_nil/1)
  end

  # The two lowest bands as one bar, split by their counts, with the same rows
  # as a linked legend: the numbers the answer row used to carry as chips, now
  # drawn in proportion to each other.
  defp spread(%{total: 0}), do: nil

  defp spread(%{bands: bands, total: total}) do
    %{
      total: "Dwa najniższe przedziały razem: " <> Format.cards_held(total),
      rows:
        bands
        |> Enum.with_index()
        |> Enum.map(fn {band, index} ->
          %{
            label: ArticleText.link(band.label, band.path),
            value: Format.number(band.count) <> " kart",
            share: band.count,
            tone: if(index == 0, do: :a, else: :b),
            path: band.path
          }
        end),
      note: "Pasek dzieli te karty między przedziały. Legenda podaje dokładne liczby."
    }
  end

  defp what_text do
    "Bulk to potoczna nazwa stosu commonów, uncommonów, energii i duplikatów. Takich " <>
      "kart nie sprzedaje się pojedynczo. W tym przewodniku liczy się rozmiar stosu, " <>
      "nie najdroższa sztuka."
  end

  # The one basis the page's numbers share. Without shops that sell singles the
  # list holds the catalogue, whose cards are not in stock anywhere, so the
  # numbers must not promise stock.
  defp count_text(%{own_singles: true, cards_path: path}) do
    "Liczby pochodzą z " <>
      link_or_text("listy kart", path) <>
      ": bierzemy pod uwagę karty z trendem Cardmarket, które są dziś na stanie w polskich " <>
      "sklepach. O przedziale decyduje trend, nie cena sklepu. Kliknij w etykietę, " <>
      "żeby otworzyć listę kart z tego przedziału."
  end

  defp count_text(%{cards_path: path}) do
    "Liczby pochodzą z " <>
      link_or_text("listy kart", path) <>
      ". W Polsce nie ma dziś sklepu, który sprzedaje single, więc bierzemy pod uwagę " <>
      "karty z katalogu z trendem Cardmarket. O przedziale decyduje trend, nie cena " <>
      "sklepu. Kliknij w etykietę, żeby otworzyć listę kart z tego przedziału."
  end

  # Card Gallery's own page: what a bulk card pays and what it takes. The
  # closing sentence is the same rule the selling article states, so the two
  # pages never deny each other.
  defp buyback_section(%{selling_path: path}) do
    [
      {:h2, "Ile płaci skup za bulk"},
      {:p,
       "Card Gallery przyjmuje karty w stanie Near Mint. Wyjątek to karty starsze " <>
         "i vintage z lat 1998–2010. Mogą być angielskie lub japońskie."},
      {:p,
       "Card Gallery publikuje własną stawkę za bulk. Nie znamy stawek innych skupów. " <>
         "Stawki za karty wartościowe i drugi skup opisuje " <>
         link_or_text("przewodnik po sprzedaży", path) <>
         ". Czy pojedyncza karta jest warta więcej niż stos, sprawdzisz na stronie " <>
         "karty: jest tam trend, ceny sklepów i ocena oferty."},
      {:tally, example_tally()}
    ]
  end

  # The rate as a sum a reader can check: a round hundred cards, drawn beside
  # the multiplication, with the same sum in one sentence for a screen reader.
  defp example_tally do
    %{
      tag: Integer.to_string(@bulk_example),
      count: Integer.to_string(@bulk_example) <> " kart",
      rate: Format.price(@bulk_rate),
      total: bulk_example_total(),
      spoken:
        Integer.to_string(@bulk_example) <>
          " kart po " <> Format.price(@bulk_rate) <> " daje " <> bulk_example_total() <> ".",
      caption: "Tyle płaci skup Card Gallery za sto kart."
    }
  end

  # The stack the page prices: the rate times a round number of cards.
  defp bulk_example_total,
    do: Format.whole_price(Decimal.mult(@bulk_rate, @bulk_example))

  defp facts_note(%{facts_checked_on: date}) do
    Format.sentence(
      "Stawkę i warunki skupu w Card Gallery sprawdziliśmy " <> Format.date(date) <> "."
    )
  end

  defp sources do
    [{"Card Gallery: skup kart Pokémon", "https://cardgallery.pl/skup-kart-pokemon"}]
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
