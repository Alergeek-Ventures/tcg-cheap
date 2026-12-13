defmodule TcgCheapWeb.Articles.Poland.Fakes do
  @moduledoc """
  Poland's "Jak rozpoznać podróbkę karty Pokémon?": the five points a buyer
  checks on a card, the printing faults that give a counterfeit away beyond
  them, the checks on the wrapper and the box, and the shops' asking price for
  the newest set's booster.

  The card and packaging checks are Cardmarket's spotting guide, read on 12
  December 2026 and linked with that day in "Źródła". The shops' asking price is
  today's, from TcgCheapWeb.Article.Rows.booster_prices/1 for the region's
  market.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The checks are not in the database; the page dates them apart from the
  # price it reads every day.
  @facts_checked_on ~D[2026-12-12]

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  @description "Co zdradza podróbkę karty Pokémon: nadruk, symbole i opakowanie. " <>
                 "Do tego cena boosterów w sklepach, żeby ocenić podejrzaną ofertę."

  @impl true
  def topic, do: :fakes

  @impl true
  def slug, do: "podrobki-kart-pokemon"

  @impl true
  def title(_data), do: "Jak rozpoznać podróbkę karty Pokémon?"

  @impl true
  def description(nil), do: @description

  def description(%{cheapest: %{price: price, shop: shop, basis: basis}}) do
    "Podróbkę zdradza nadruk i opakowanie; najtańszy booster" <>
      scope(basis) <>
      " kosztuje dziś " <>
      Format.price(price) <>
      " (" <>
      Shops.name(shop) <> basis_suffix(basis) <> ")."
  end

  def description(_no_offers), do: @description

  # The read prefers a Polish shop's offer and falls back to one abroad at its
  # delivered price, so "najtańszy" needs the scope it compares within.
  defp scope(:abroad), do: " z dostawą do Polski"
  defp scope(_domestic), do: " w polskich sklepach"

  # A shop abroad's price already carries its delivery to Poland, so only the
  # domestic price needs the note.
  defp basis_suffix(:abroad), do: ""
  defp basis_suffix(_domestic), do: ", bez dostawy"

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
      buying_safely_path: Paths.page_path(region, {:article, :buying_safely}),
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
    Enum.join([Shops.name(product.shop), basis(product.basis)], " · ")
  end

  defp basis(:domestic), do: "bez dostawy"
  defp basis(_abroad), do: "z dostawą do Polski"

  @impl true
  def cover(%{tiles: tiles}) do
    case Enum.find_value(tiles, & &1.image) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:diagram, card_diagram()},
      {:diagram, pair_diagram()},
      {:h2, "Inne błędy druku"},
      {:list, card_checks()},
      {:h2, "Opakowanie"},
      {:list, packaging_checks()}
    ] ++
      price_section(data) ++
      [
        {:p, offer_text(data.buying_safely_path)},
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Źródła"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Brak akcentu w „Pokémon” to niemal pewna podróbka. Pięć punktów niżej."
  end

  # The five points a buyer inspects, in the drawing's own order.
  defp card_diagram do
    %{
      kind: :card_checkpoints,
      title: "Co obejrzeć na karcie",
      description:
        "Rysunek karty z pięcioma punktami: kolorami i ramką, krojem pisma " <>
          "z akcentem w „Pokémon”, symbolami energii, nadrukiem i holo oraz krawędzią karty.",
      callouts: [
        "Kolory: blade u podróbki.",
        "Krój pisma: inny niż na oryginale.",
        "Symbole energii: za duże u podróbki.",
        "Nadruk i holo: podróbka błyszczy, bez tekstury GX.",
        "Krawędź: gruby margines od podmienionego obrazka."
      ]
    }
  end

  # The three differences the first drawing numbers, drawn side by side: a
  # name line with and without the accent over "e", a thin and a thick border,
  # even and oversized energy symbols. Orange marks only the difference.
  defp pair_diagram do
    %{
      kind: :card_pair,
      title: "Oryginał i podróbka z bliska",
      description:
        "Dwie karty obok siebie: po lewej oryginał z akcentem w nazwie, cienką ramką " <>
          "i równymi symbolami energii; po prawej podróbka bez akcentu, z grubą ramką " <>
          "i za dużym symbolem energii.",
      callouts: [
        "Nazwa: akcent nad „é” jest tylko u oryginału.",
        "Ramka: u oryginału cienka, u podróbki gruba.",
        "Symbole energii: u oryginału równe, u podróbki jeden za duży."
      ]
    }
  end

  # The faults the drawing does not carry.
  defp card_checks do
    [
      "Napis „2nd edition” jest niemożliwy: są tylko pierwsze wydanie i unlimited.",
      "Złota ramka: tylko rzadkie holosy δ Delta Species i Secret Rare Gold.",
      "Kolory napisów: zielona nazwa i czerwone HP to podróbka."
    ]
  end

  defp packaging_checks do
    [
      "Znak wodny: Poké Ball z napisem Pokémon i symbolem praw autorskich przy „N”.",
      "Zamknięcie: najwyżej jeden szew z boku.",
      "Boostery: przodem do tyłu, nie bokiem.",
      "Nazwy „Nintendo” nie powinno być na produkcie, a „Pokémon USA inc.” nie " <>
        "istnieje od 2009 r.: produkt z tą nazwą po tym roku to podróbka.",
      "Plastik: bąble przy szwie to słabsze tworzywo.",
      "Katalog: sprawdź, czy taka puszka istnieje."
    ]
  end

  defp price_section(%{cheapest: nil}) do
    [
      {:h2, "Cena w sklepach"},
      {:p, "Dziś żaden sklep z listy nie ma boostera w sprzedaży, więc nie mamy ceny."}
    ]
  end

  defp price_section(data) do
    [
      {:h2, "Cena w sklepach"},
      {:p, price_text(data.cheapest)}
    ]
  end

  # The one figure that helps: the price a real booster really carries today,
  # with its shop and basis, beside the claim it supports.
  defp price_text(%{price: price, shop: shop, basis: basis}) do
    "Booster kosztuje dziś " <>
      Format.price(price) <>
      " (" <>
      Shops.name(shop) <>
      delivery_note(basis) <> "); dużo niższa cena w ofercie to sygnał ostrzegawczy."
  end

  defp delivery_note(:domestic), do: ", bez dostawy"
  defp delivery_note(_abroad), do: ", z dostawą do Polski"

  defp offer_text(path) do
    "Podejrzana oferta: pełny asortyment, dostawa ponad 20 dni, brak kontaktu " <>
      "i zwrotu, „atrakcyjna” cena. Bezpieczne zakupy opisuje " <>
      link_if(path, "przewodnik po zakupach") <> "."
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    Format.sentence("Rady sprawdzone " <> Format.date(checked_on) <> ".")
  end

  defp sources do
    [
      {"Cardmarket: jak rozpoznać podróbkę", "https://help.cardmarket.com/en/Counterfeits"}
    ]
  end
end
