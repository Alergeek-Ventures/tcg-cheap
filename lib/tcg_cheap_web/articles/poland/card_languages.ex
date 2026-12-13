defmodule TcgCheapWeb.Articles.Poland.CardLanguages do
  @moduledoc """
  Poland's "Angielskie czy japońskie karty Pokémon?": the edition to buy for
  play, the edition to collect, how many cards a Japanese pack holds, and why a
  Japanese card is not a counterfeit.

  The prices and the tiles are today's. The newest set's English products come
  from `TcgCheapWeb.Article.Rows.booster_prices/1`; the two boosters the page
  sets side by side are its own read of the catalogue, one English and one
  Japanese booster with the picture it really carries and the cheapest offer a
  shop of the market gives it (a home shop's item price without delivery, a
  shop abroad's price with its delivery to Poland), shared for the cache's
  lifetime. The Japanese price stands only in that pair: the guide's ranked
  lists price the English edition.

  The pack counts are the Japanese publisher's own product pages
  (pokemon-card.com), read on @facts_checked_on and linked in "Źródła"; the
  tile section is titled for them. No English pack count is recorded, so the
  page sends the reader to the packaging for it. The tournament rule is the
  Play! Pokémon TCG Tournament Handbook's (revision of 1 September 2026, read
  on @rules_checked_on and linked in "Źródła"): Japanese cards are `marked`
  for it because their backs differ, no marked card may be played at a Play!
  Pokémon tournament, and Championship Series events in Europe accept English,
  French, German, Italian, Portuguese and Spanish cards. The drawing beside the
  rule shows only the band both backs differ in, from the Japanese publisher's
  own how-to-play page, read the same day.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The publisher's Japanese pages state these counts; no English count is
  # recorded, so the page writes none.
  @facts_checked_on ~D[2026-12-12]
  @rules_checked_on ~D[2026-12-13]
  @japanese_booster 5
  @japanese_high_class 10

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  # Section 2.1 (a Japanese card's back is a marking) and 2.3/2.3.1 (the
  # languages each rating zone accepts).
  @handbook_url "https://www.pokemon.com/static-assets/content-assets/cms2/pdf/play-pokemon/rules/play-pokemon-tcg-tournament-handbook-en.pdf"

  # The publisher's own picture of both backs: the Japanese band is yellow.
  @backs_url "https://www.pokemon-card.com/howtoplay/"

  @description "Angielska karta to pewny wybór do gry w Polsce, japońska – do kolekcji. " <>
                 "Sprawdź, ile kart ma booster i czym różnią się wydania."

  @impl true
  def topic, do: :card_languages

  @impl true
  def slug, do: "karty-pokemon-angielskie-czy-japonskie"

  @impl true
  def title(_data), do: "Angielskie czy japońskie karty Pokémon?"

  @impl true
  def description(nil), do: @description

  def description(%{cheapest: %{price: price, shop: shop, basis: basis}}) do
    "Do gry kupuj angielskie karty; najtańszy booster" <>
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
    pair = Rows.edition_pair(region)

    %{
      today: rows.today,
      cheapest: rows.cheapest,
      newest: rows.newest,
      pair: pair,
      tiles: tiles(rows.products, pair[:en]),
      prices_path: Paths.page_path(region, :booster_prices),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The newest set's products with a stored photo, in a full row's count: two
  # on a phone, four when there are that many. The pair's English booster is
  # left out: it stands in the pair above, and one product is shown once.
  defp tiles(products, pair_booster) do
    tiles =
      products
      |> Enum.filter(& &1.photo.image)
      |> Enum.reject(&(pair_booster && &1.name == pair_booster.name))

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
    [{:lead, lead()}] ++
      english_section(data) ++
      language_section(data) ++
      count_section() ++
      counterfeit_section(data) ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Źródła"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Do gry w Polsce kupuj angielskie karty: sprzedają je sklepy, które sprawdzamy, " <>
      "a na turnieju Play! Pokémon japońskimi kartami nie zagrasz, bo regulamin " <>
      "uznaje je za oznaczone. Japońskie karty są równie oryginalne, ale to osobny " <>
      "produkt z własnym opakowaniem i rynkiem – dlatego wybiera je kolekcjoner, " <>
      "nie gracz."
  end

  # Today's English products in stock; only a photo they really carry is shown.
  defp english_section(%{tiles: []} = data) do
    [
      {:h2, "Angielskie karty w sklepach"},
      {:p,
       "Dziś nie mamy zapisanego zdjęcia żadnego produktu z najnowszego zestawu. " <>
         "Ceny boosterów są na stronie " <>
         link_if(data.prices_path, "Ile kosztuje booster Pokémon?") <> "."}
    ]
  end

  defp english_section(%{tiles: tiles, newest: newest} = data) do
    [
      {:h2, "Angielskie karty w sklepach"},
      {:p, newest_sentence(newest)},
      {:products, tiles},
      {:p,
       "Ceny wszystkich boosterów są na stronie " <>
         link_if(data.prices_path, "Ile kosztuje booster Pokémon?") <> "."}
    ]
  end

  defp newest_sentence(nil) do
    "Najnowszy zestaw w sklepach, które czytamy codziennie."
  end

  defp newest_sentence(newest) do
    "Najnowszy zestaw, " <> newest <> ", w sklepach, które czytamy codziennie."
  end

  defp language_section(data) do
    [
      {:h2, "Angielska czy japońska"}
    ] ++
      pair_tiles(data.pair) ++
      [
        {:compare,
         %{
           columns: ["Angielska", "Japońska"],
           rows: [
             [
               "Gdzie kupisz",
               "Polskie sklepy, które czytamy codziennie, i sklepy z zagranicy z dostawą do Polski.",
               "Osobne opakowanie i osobny rynek; japońskie oferty zbieramy tylko jako przykłady."
             ],
             [
               "Co wyceniamy",
               "Ceny i oferty angielskich produktów we wszystkich naszych zestawieniach.",
               "Cenę japońskiego boostera pokazujemy tylko w parze powyżej, nie w zestawieniach."
             ],
             [
               "Język na turnieju",
               "Język dozwolony w Europie; karty z polskich sklepów są po angielsku.",
               "Regulamin uznaje je za oznaczone, bo mają inny rewers: nie da się nimi " <>
                 "grać na żadnym turnieju Play! Pokémon."
             ]
           ]
         }},
        {:p, marked_rule()},
        {:diagram, backs_diagram()},
        {:p, languages_rule()},
        {:p,
         "Regulamin: „TCG Tournament Handbook”, wersja z 1 września 2026, czytana " <>
           "13 grudnia 2026 – " <> ArticleText.link("PDF", @handbook_url) <> "."}
      ]
  end

  # "Oznaczone" is the handbook's own word, so it is explained before the rule:
  # a marked card can be told apart without seeing its face, and Japanese backs
  # differ from every other Pokémon card's back.
  defp marked_rule do
    "Regulamin (rozdział 2.1) traktuje japońskie karty jak **oznaczone**, czyli " <>
      "takie, które da się rozpoznać, nie widząc obrazka: japoński rewers różni się " <>
      "od rewersu wszystkich pozostałych kart Pokémon. Oznaczonych kart nie wolno " <>
      "grać na żadnym turnieju Play! Pokémon. Karta musi też pasować do formatu " <>
      "turnieju – w formacie Standard to karty z zestawów, które wydawca wtedy " <>
      "dopuszcza."
  end

  # The whole rule for languages: the rating zone decides at Championship
  # Series events, the organizer everywhere else.
  defp languages_rule do
    "Na turniejach Championship Series języki zależą od strefy (rozdział 2.3); " <>
      "w Europie wolno grać kartami angielskimi, francuskimi, niemieckimi, " <>
      "włoskimi, portugalskimi i hiszpańskimi (2.3.1). O językach na pozostałych " <>
      "turniejach i w ligach decyduje organizator."
  end

  # The two backs side by side: the band is the whole visible difference, and it
  # is only a band, so the drawing never copies a logo or the artwork.
  defp backs_diagram do
    %{
      kind: :card_backs_edition,
      title: "Rewers: wydanie angielskie i japońskie",
      description:
        "Dwa rewersy obok siebie: po lewej angielski z niebieską ramką, po prawej " <>
          "japoński z żółtą; układ w środku jest ten sam.",
      callouts: [
        "Angielski: niebieska ramka wokół rewersu.",
        "Japoński: żółta ramka; reszta układu jest taka sama."
      ]
    }
  end

  # Two boosters, one of each edition, from the catalogue itself: the picture
  # the product really carries, its name, its edition and today's price on the
  # row's basis. Without a picture for either, one line names them instead of
  # tiles that would all fall back to the same placeholder.
  defp pair_tiles(pair) do
    rows = [pair[:en], pair[:ja]] |> Enum.reject(&is_nil/1)

    cond do
      rows == [] ->
        [{:p, "W katalogu nie mamy dziś boostera w żadnym z wydań."}]

      Enum.any?(rows, &is_nil(&1.image)) ->
        [{:p, "Zdjęć tych boosterów nie mamy, więc podajemy nazwy: " <> pair_names(rows) <> "."}]

      true ->
        [{:products, Enum.map(rows, &pair_tile/1)}]
    end
  end

  defp pair_names(rows) do
    Enum.map_join(rows, "; ", &(&1.name <> " (" <> edition_label(&1.edition) <> ")"))
  end

  defp pair_tile(row) do
    %{
      image: row.image,
      placeholder: row.placeholder,
      kind: :booster,
      name: row.name,
      price: pair_price(row),
      note: pair_note(row),
      path: row.path
    }
  end

  defp pair_price(%{price: nil}), do: "brak oferty"
  defp pair_price(%{price: price}), do: Format.price(price)

  # The tile's second line carries the edition and, when a shop sells it, that
  # shop's price basis; a booster no shop offers says so where the price is.
  defp pair_note(%{price: nil} = row), do: edition_label(row.edition)

  defp pair_note(row) do
    note = edition_label(row.edition) <> " · " <> Shops.name(row.shop) <> pair_basis(row.basis)

    if row.stocked, do: note, else: note <> " · chwilowo niedostępny"
  end

  defp pair_basis(:abroad), do: " · z dostawą do Polski"
  defp pair_basis(_domestic), do: " · bez dostawy"

  defp edition_label(:en), do: "wydanie angielskie"
  defp edition_label(:ja), do: "wydanie japońskie"

  defp count_section do
    [
      {:h2, "Ile kart w japońskim opakowaniu"},
      {:chips, count_chips()},
      {:p, "Liczbę kart angielskiego boostera sprawdzisz na opakowaniu."}
    ]
  end

  # The two pack sizes the sources above state, as figures rather than a
  # three-row table that repeated the same count.
  defp count_chips do
    [
      %{
        label: "Booster japoński",
        value: card_count(@japanese_booster),
        caption: "„Wild Force” i „Cyber Judge”",
        detail: nil
      },
      %{
        label: "High Class Pack",
        value: card_count(@japanese_high_class),
        caption: "„Terastal Fest ex”",
        detail: nil
      }
    ]
  end

  defp counterfeit_section(data) do
    [
      {:h2, "Czego nie mylić"},
      {:p,
       "Japoński napis nie znaczy „podróbka”: japońskie karty to oficjalne wydanie, " <>
         "tak samo jak angielskie. Jak odróżnić podróbkę, pokazuje " <>
         link_if(data.fakes_path, "nasz artykuł o podróbkach kart") <> "."}
    ]
  end

  defp card_count(count) do
    Format.number(count) <> " " <> ArticleText.plural(count, ["karta", "karty", "kart"])
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    Format.sentence(
      "Liczby kart w japońskich opakowaniach sprawdzone " <>
        Format.date(checked_on) <>
        ", a regulamin turniejowy " <> Format.date(@rules_checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Pokémon Card Game (Japonia): booster „Wild Force” i „Cyber Judge” – 5 kart w paczce",
       "https://www.pokemon-card.com/products/sv/sv5.html"},
      {"Pokémon Card Game (Japonia): High Class Pack „Terastal Fest ex” – 10 kart w paczce",
       "https://www.pokemon-card.com/products/sv/sv8a.html"},
      {"Pokémon Card Game (Japonia): jak wygląda karta i jej rewers", @backs_url},
      {"Play! Pokémon: TCG Tournament Handbook, wersja z 1 września 2026 " <>
         "(języki legalne, karty oznaczone)", @handbook_url}
    ]
  end
end
