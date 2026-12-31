defmodule TcgCheapWeb.Articles.Hungary.Fakes do
  @moduledoc """
  Hungary's "Hogyan ismerd fel a hamis Pokémon kártyát?": the five points a
  buyer checks on a card, the printing faults the drawing does not carry, the
  checks on a sealed pack, and the shops' asking price for a booster, which is
  how a suspicious offer is judged.

  The card and packaging checks are Cardmarket's spotting guide and Pokémon
  Support's note, read on @facts_checked_on and linked in "Források". The
  shops' asking price is today's, from
  TcgCheapWeb.Article.Rows.booster_prices/1 for the region's market.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # The checks are not in the database; the page dates them apart from the
  # price it reads every day.
  @facts_checked_on ~D[2026-12-12]

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  @description "A „Pokémon” felirat ékezete és a nyomtatás árulja el a hamis kártyát. " <>
                 "A booster mai bolti árához mérd a gyanús ajánlatot."

  @impl true
  def topic, do: :fakes

  @impl true
  def slug, do: "hamis-pokemon-kartya-felismerese"

  @impl true
  def title(_data), do: "Hogyan ismerd fel a hamis Pokémon kártyát?"

  @impl true
  def description(nil), do: @description

  def description(%{cheapest: %{price: price, shop: shop, basis: basis}}) do
    "A „Pokémon” ékezete és a nyomtatás árulja el a hamis kártyát; a legolcsóbb angol booster " <>
      "a legújabb szettekből" <>
      scope(basis) <> " ma " <> Format.price(price) <> " (" <> Shops.name(shop) <> ")."
  end

  def description(_no_offers), do: @description

  # The read prefers a Hungarian shop's offer and falls back to one abroad at
  # its delivered price, so "legolcsóbb" needs the scope it compares within.
  defp scope(:abroad), do: " külföldről, szállítással"
  defp scope(_domestic), do: " magyar boltban"

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      cheapest: rows.cheapest,
      tiles: tiles(rows.products),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The newest set's products with a stored photo, in a full row's count: two
  # on a phone, four when there are that many.
  defp tiles(products) do
    tiles = Enum.filter(products, & &1.photo.image)

    tiles
    |> Enum.take(if length(tiles) >= @tiles, do: @tiles, else: 2)
    |> Enum.map(fn product ->
      Map.merge(product.photo, %{
        name: product.name,
        price: Format.price(product.price),
        note: note(product),
        path: product.path
      })
    end)
  end

  defp note(product) do
    Enum.join([Shops.name(product.shop), basis(product)], " · ")
  end

  defp basis(%{basis: :domestic} = product), do: OfferComponents.bare_price_note(product)
  defp basis(_abroad), do: "szállítással"

  # The home page's cover: the card this page teaches a reader to look over,
  # drawn as the page draws it. A product photo would be the same booster the
  # where-to-buy page beside it shows.
  @impl true
  def cover(_data) do
    %{schematic: %{kind: :card_checkpoints, description: card_diagram().description}}
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:diagram, card_diagram()},
      {:diagram, pair_diagram()},
      {:h2, "További nyomdahibák"},
      {:list, card_checks()},
      {:h2, "A bontatlan csomagon"},
      {:list, packaging_checks()}
    ] ++
      price_section(data) ++
      [
        {:p, offer_text(data.where_to_buy_path)},
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "É nélkül a „Pokémon” felirat szinte biztos, hogy hamisítvány. Öt pont a képen, a többi hiba alatta."
  end

  # The five points a buyer inspects, in the drawing's own order.
  defp card_diagram do
    %{
      kind: :card_checkpoints,
      title: "Mit nézz meg a kártyán",
      description:
        "Kártya rajza öt ponttal: a „Pokémon” felirat, az energiajel, a nyomat, " <>
          "a felület és a betűtípus.",
      marks: [
        {85, 10, 85, 42},
        {18, 190, 72, 190},
        {285, 90, 160, 110},
        {285, 250, 254, 235},
        {285, 300, 165, 202}
      ],
      callouts: [
        "A „Pokémon” felirat ékezete: ha hiányzik, szinte biztos hamisítvány.",
        "Az energia- és gyengeségjel nagyobb, és nem középen áll.",
        "A nyomat: életlen kép, fakó színek.",
        "Erős fényben átlátszik, a felület fényes.",
        "A betűtípus gyakran más, mint az eredetin."
      ]
    }
  end

  # The three differences the first drawing numbers, drawn side by side: a
  # name line with and without the accent over "e", a thin and a thick border,
  # even and oversized energy symbols. Orange marks only the difference.
  defp pair_diagram do
    %{
      kind: :card_pair,
      title: "Eredeti és hamisítvány",
      description:
        "Két kártya egymás mellett: ékezet, vékony keret és egyforma energiajelek " <>
          "az eredetin; ékezet nélkül, vastag kerettel és túl nagy jellel a " <>
          "hamisítványon.",
      callouts: [
        "Név: ékezet csak az eredetin.",
        "Keret: vékony az eredetin, vastag a hamisítványon.",
        "Energiajel: egyforma az eredetin, túl nagy a hamisítványon."
      ]
    }
  end

  # The faults the drawing does not carry.
  defp card_checks do
    [
      "Arany szegély: csak bizonyos ritka kártyákon van, ahol nem kellene lennie, " <>
        "hamisítvány.",
      "„2nd edition” felirat: második kiadás nincs, ez mindig hamisítvány."
    ]
  end

  # A sealed pack cannot be checked like a card, so the price is what a buyer
  # judges.
  defp packaging_checks do
    [
      "A bontatlan csomagot nehéz megkülönböztetni; a Pokémon szerint a feltűnően " <>
        "alacsony ár szinte biztos jel."
    ]
  end

  defp price_section(%{cheapest: nil}) do
    [
      {:h2, "Az ár a boltokban"},
      {:p, "Ma egyik követett boltban sincs raktáron booster, ezért nincs mai ár."}
    ]
  end

  defp price_section(data) do
    [
      {:h2, "Az ár a boltokban"},
      {:p, "A boosterek ára: magyar boltnál szállítási díj nélkül, külföldön a szállítással."},
      {:chips, price_chip(data.cheapest)}
    ]
  end

  defp offer_text(path) do
    "A vásárlás előtti ellenőrzésről a " <>
      link_if(path, "hol vegyél Pokémon kártyát") <> " című cikkünk szól."
  end

  # The chip is left out by the caller when no shop has a booster.
  defp price_chip(%{price: price, shop: shop, basis: basis}) do
    [
      %{
        label: "Legolcsóbb booster a legújabb szettekből" <> scope(basis),
        value: Format.price(price),
        caption:
          if(basis == :domestic,
            do: "angol kiadás · szállítási díj nélkül",
            else: "angol kiadás · szállítással"
          ),
        detail: Shops.name(shop)
      }
    ]
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    Format.sentence("A tanácsok ellenőrzése: " <> Format.date(checked_on))
  end

  defp sources do
    [
      {"Cardmarket: a hamisítvány felismerése", "https://help.cardmarket.com/en/Counterfeits"},
      {"Pokémon támogatás: hamis kártyát vettem?",
       "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"}
    ]
  end
end
