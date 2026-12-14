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

  The page opens on a photograph of a loose-card pile, then draws what it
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
      " za kartę w bulku. W dwóch najniższych przedziałach cenowych jest dziś " <>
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

    %{
      bands: bands,
      total: bands |> Enum.map(& &1.count) |> Enum.sum(),
      under: under_label(List.last(bands)),
      examples: examples(lowest, region.market, region),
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

  # A few cards of the lowest band, with their trend as the tile's price: the
  # page's own basis, not a shop's asking price. Only the rarities the cited
  # buy-back takes as bulk are shown, so no card the rate would refuse stands
  # in the example row.
  defp examples(band, market, region) do
    {cards, _more, _count} =
      Guide.browse(%{query: "", stock: :in, expansion: nil, band: band}, 0, market)

    cards
    |> Enum.filter(&(&1.card.rarity in ["Common", "Uncommon"] and &1.cardmarket_trend))
    |> Enum.sort_by(&is_nil(&1.image))
    |> Enum.take(4)
    |> Enum.map(&example_tile(&1, region))
  end

  defp example_tile(row, region) do
    %{
      name: row.card.name,
      price: Format.price(row.cardmarket_trend),
      meta:
        [row.card.rarity, row.card.number, row.expansion_name]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" · "),
      note: "Trend Cardmarket",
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
      {:photos, stack_photo()},
      {:lead, lead(data)},
      {:chips, chips(data)},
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
    "Za bulk Card Gallery płaci " <>
      Format.price(@bulk_rate) <>
      " za kartę. Dziś w dwóch najniższych przedziałach cenowych nie ma żadnej karty " <>
      "z trendem Cardmarket."
  end

  defp lead(%{total: total, under: under}) do
    "Bulk rozlicza się na sztuki: Card Gallery płaci " <>
      Format.price(@bulk_rate) <>
      " za kartę. W dwóch najniższych przedziałach cenowych jest dziś " <>
      Format.cards_held(total) <> " z trendem Cardmarket " <> under <> "."
  end

  # The page's opening photograph: the pile the whole page is about. The
  # caption says only what the picture shows, and the credit names the author
  # and the licence under it.
  defp stack_photo do
    %{
      hero: true,
      items: [
        %{
          src: "/images/guides/pokemon-collection.webp",
          alt: "Luźne karty Pokémon rozrzucone na stole, jedna przy drugiej, bez koszulek."
        }
      ],
      caption: ["Luźne karty: commony, duplikaty i energie, które trafiają do skupu jako bulk."],
      credit:
        "Zdjęcie: " <>
          ArticleText.link(
            "Jarek Tuszyński, Wikimedia Commons",
            "https://commons.wikimedia.org/wiki/File:Pokemon_collection.jpg"
          ) <> ", licencja CC BY-SA 4.0."
    }
  end

  # The two figures the page answers with, now that the bands and the hundred
  # cards are drawn below: what a bulk card pays, and how many cards the page
  # counts. Each band's own count and link live in the bar's legend.
  defp chips(%{total: 0}), do: []

  defp chips(%{total: total, under: under}) do
    [
      %{
        label: "Card Gallery",
        value: Format.price(@bulk_rate),
        caption: "za kartę w bulku",
        detail: nil
      },
      %{
        label: "Karty " <> under,
        value: Format.number(total),
        caption: "z trendem Cardmarket",
        detail: nil
      }
    ]
  end

  defp example_section(%{examples: []}), do: []

  defp example_section(%{examples: examples}) do
    [
      {:h2, "Karty z najniższego przedziału"},
      {:p,
       "Cena na kafelku to trend Cardmarket; link otwiera stronę karty z trendem, " <>
         "cenami sklepów i oceną oferty."},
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
      note: "Pasek dzieli te karty między przedziały; liczby w legendzie są dokładne."
    }
  end

  defp what_text do
    "Bulk to potoczne określenie stosu commonów, uncommonów, energii i duplikatów, " <>
      "których nie sprzedaje się pojedynczo. W tym przewodniku liczy się jego rozmiar, " <>
      "nie najdroższa sztuka."
  end

  # The one basis the page's numbers share. Without shops that sell singles the
  # list holds the catalogue, whose cards are not in stock anywhere, so the
  # numbers must not promise stock.
  defp count_text(%{own_singles: true, cards_path: path}) do
    "Liczby pochodzą z " <>
      link_or_text("listy kart", path) <>
      ": liczby obejmują karty z trendem Cardmarket, które są dziś na stanie w polskich " <>
      "sklepach; o przedziale decyduje trend, nie cena sklepu. Etykieta przedziału " <>
      "otwiera listę kart z tym przedziałem."
  end

  defp count_text(%{cards_path: path}) do
    "Liczby pochodzą z " <>
      link_or_text("listy kart", path) <>
      ". W Polsce nie ma dziś sklepu sprzedającego single, więc liczby obejmują karty " <>
      "z katalogu, które mają trend Cardmarket; o przedziale decyduje trend, nie cena " <>
      "sklepu. Etykieta przedziału otwiera listę kart z tym przedziałem."
  end

  # Card Gallery's own page: what a bulk card pays and what it takes. The
  # closing sentence is the same rule the selling article states, so the two
  # pages never deny each other.
  defp buyback_section(%{selling_path: path}) do
    [
      {:h2, "Ile płaci skup za bulk"},
      {:p,
       "Card Gallery przyjmuje karty w stanie Near Mint; wyjątkiem są karty starsze " <>
         "i vintage z lat 1998–2010. Karty mogą być angielskie lub japońskie."},
      {:p,
       "Card Gallery publikuje swoją stawkę za bulk; stawek innych skupów za bulk nie " <>
         "znamy. Stawki za karty wartościowe i drugi skup opisuje " <>
         link_or_text("przewodnik po sprzedaży", path) <>
         ". Czy pojedyncza karta jest warta więcej niż stos, sprawdzisz na stronie " <>
         "karty: trend, ceny sklepów i ocenę oferty."},
      {:tally, example_tally()}
    ]
  end

  # The rate as a sum a reader can check: a round hundred cards, drawn beside
  # the multiplication, with the same sum in one sentence for a screen reader.
  defp example_tally do
    %{
      count: Integer.to_string(@bulk_example) <> " kart",
      rate: Format.price(@bulk_rate),
      total: bulk_example_total(),
      spoken:
        Integer.to_string(@bulk_example) <>
          " kart po " <> Format.price(@bulk_rate) <> " daje " <> bulk_example_total() <> ".",
      caption: "Przykład na stu kartach: tyle płaci skup Card Gallery."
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
