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
  page sends the reader to the packaging for it. It says tournaments follow
  the Play! Pokémon rules and links those rules, without claiming which
  languages they accept.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The publisher's Japanese pages state these counts; no English count is
  # recorded, so the page writes none.
  @facts_checked_on ~D[2026-12-12]
  @japanese_booster 5
  @japanese_high_class 10

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  @rules_url "https://play.pokemon.com/en-us/resources/rules/"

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
    "Do gry w Polsce kupuj angielskie karty: sprzedają je sklepy, które sprawdzamy. " <>
      "Japońskie karty są równie oryginalne, ale to osobny produkt z własnym " <>
      "opakowaniem i rynkiem – dlatego wybiera je kolekcjoner, nie gracz."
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
               "Co to znaczy dla talii",
               "Brakującą kartę porównasz u nas z ofertami sklepów.",
               "Talie turniejowe rozgrywa się według " <>
                 ArticleText.link("regulaminu Play! Pokémon", @rules_url) <>
                 " – sprawdź go przed zakupem."
             ]
           ]
         }},
        {:p, "Nie oceniamy, czy karta pasuje do twojej talii: to zależy od regulaminu turnieju."}
      ]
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
      "Liczby kart w japońskich opakowaniach sprawdzone " <> Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Pokémon Card Game (Japonia): booster „Wild Force” i „Cyber Judge” – 5 kart w paczce",
       "https://www.pokemon-card.com/products/sv/sv5.html"},
      {"Pokémon Card Game (Japonia): High Class Pack „Terastal Fest ex” – 10 kart w paczce",
       "https://www.pokemon-card.com/products/sv/sv8a.html"},
      {"Play! Pokémon: materiały i regulaminy turniejowe", @rules_url}
    ]
  end
end
