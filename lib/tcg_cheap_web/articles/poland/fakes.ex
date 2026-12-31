defmodule TcgCheapWeb.Articles.Poland.Fakes do
  @moduledoc """
  Poland's "Jak rozpoznać podróbkę karty Pokémon?": the five points a buyer
  checks on a card, the same differences as a table beside a genuine card and a
  counterfeit, the light test, the printing faults that give a counterfeit away
  beyond them, the checks on the wrapper and the box, how to check a card on
  this site against a real one, and the shops' asking price for the newest
  set's booster.

  The card and packaging checks are Cardmarket's spotting guide, read on 12
  December 2026 and linked with that day in "Źródła". The card back's border,
  the dark layer at the cut side and the light test are Bulbapedia's, and the
  light test is Pokémon Support's, read on 13 December 2026 and linked with
  their own day. The two photographs are Dutch Customs' (Douane), published on
  4 November 2026 under CC0 and credited under each one and in "Źródła": the
  card backs are the real comparison the schematic cannot give, and the seized
  counterfeit stands beside our own picture of the genuine card with the same
  artwork. The page never says the service endorses or works with the guide.
  A genuine card cut off-centre at the factory (a miscut) is not a
  counterfeit: the paragraph under the comparison says so beside the uneven
  frame the drawings name, with CGC's definition and TCGplayer's note on what
  collectors pay, both read on 26 December 2026.
  The worked example is a card of ours with the trend and the cheapest shop
  offer this render read; the shops' asking price is today's, from
  TcgCheapWeb.Article.Rows.booster_prices/1 for the region's market.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # The checks are not in the database; the page dates them apart from the
  # price it reads every day.
  @facts_checked_on ~D[2026-12-12]
  @edge_checked_on ~D[2026-12-13]
  @miscut_checked_on ~D[2026-12-26]

  # The seizing service's own report, published on 4 November 2026: the two
  # photographs the page shows come from it.
  @douane_url "https://www.douane.nl/douane-onderschept-1-7-miljoen-nep-pokemonkaarten"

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
    "Podróbkę zdradza nadruk i opakowanie. " <> booster_price(price, shop, basis) <> "."
  end

  def description(_no_offers), do: @description

  # The read covers English boosters of the newest sets only: a Japanese or an
  # older one can cost less without being a counterfeit. It prefers a Polish
  # shop's offer and falls back to one abroad at its delivered price, so the
  # price names what it covers and where.
  defp booster_price(price, shop, basis) do
    "Angielski booster z nowych zestawów kosztuje dziś " <>
      scope(basis) <>
      " od " <>
      Format.price(price) <>
      " (" <> Shops.name(shop) <> basis_suffix(basis) <> ")"
  end

  defp scope(:abroad), do: "z dostawą do Polski"
  defp scope(_domestic), do: "w polskich sklepach"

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
    value = Rows.card_value(region, examples: :rule)

    %{
      today: rows.today,
      cheapest: rows.cheapest,
      tiles: tiles(rows.products),
      card: example_card(region),
      cards_path: value.cards_path,
      scanner_path: value.scanner_path,
      buying_safely_path: Paths.page_path(region, {:article, :buying_safely}),
      facts_checked_on: @facts_checked_on,
      edge_checked_on: @edge_checked_on,
      miscut_checked_on: @miscut_checked_on
    }
  end

  # The worked example: the dearest-cards ranking's first card with a shop
  # offer, else its first card. Read here rather than from the value page's
  # example tiles, whose heads are shop offers and carry no trend to compare
  # against: this page's sentence needs both numbers of one card, the trend
  # and the offer. The scan depth is the value page's dear-example depth.
  defp example_card(region) do
    %{cards: cards} = Rows.expensive_cards(region, limit: 25)
    Enum.find(cards, & &1.offer_price) || List.first(cards)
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
      {:compare, comparison()},
      {:p,
       "Sam akcent niczego nie dowodzi: podróbka też może mieć „Pokémon” z " <>
         "akcentem. Obejrzyj więc ramkę, symbole energii, kolory, krój pisma i rewers."},
      {:p, miscut_text()}
    ] ++
      edge_section(data) ++
      [
        {:h2, "Inne błędy druku"},
        {:list, card_checks()},
        {:photos, seized_photo()},
        {:h2, "Opakowanie"},
        {:list, packaging_checks()}
      ] ++
      price_section(data) ++
      check_section(data) ++
      [
        {:p, offer_text(data.buying_safely_path)},
        {:note, facts_note(data)},
        {:h2, "Źródła"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Brak akcentu w „Pokémon” to niemal pewna podróbka. Pięć rzeczy do obejrzenia niżej."
  end

  # The five points a buyer inspects, in the drawing's own order. The lead says
  # how strong a sign the accent is and the text under the table what it does not
  # prove, so the legend repeats neither. The frame and the dark middle layer are
  # two different things and each has its own name here.
  defp card_diagram do
    %{
      kind: :card_checkpoints,
      title: "Co obejrzeć na karcie",
      description:
        "Rysunek karty z pięcioma punktami: ramką, nazwą z akcentem w „Pokémon”, " <>
          "symbolami energii, kolorami i krojem pisma.",
      callouts: [
        "Ramka: nierówna albo innej grubości niż na oryginale.",
        "Nazwa „Pokémon”: brak akcentu nad „e”.",
        "Symbole energii: za duże albo przesunięte.",
        "Kolory: inne niż na oryginale, zbyt blade albo zbyt jaskrawe.",
        "Krój pisma: inny niż na oryginale."
      ]
    }
  end

  # The uneven frame the drawings name is a counterfeit's sign only beside the
  # others: a genuine card cut off-centre at the factory has one too. CGC
  # defines the error and calls it the one collectors send in most; TCGplayer
  # says a slight one is sometimes worth more and a severe one is where the
  # money is, so the sentence says "bywa", not a rule.
  defp miscut_text do
    "Nierówna ramka sama też nie przesądza: oryginał bywa krzywo docięty w fabryce. " <>
      "Taki błąd cięcia (miscut) to nie podróbka, a kolekcjonerzy często go cenią: " <>
      "wyraźny miscut, na którym widać fragment sąsiedniej karty, bywa wart dużo " <>
      "więcej niż zwykły egzemplarz. Krzywo dociętą kartę oceniaj więc po " <>
      "pozostałych punktach, nie po samej ramce."
  end

  # The three differences the first drawing numbers, each marked on the same
  # spot of both cards, one card above the other so a phone shows them wide
  # enough to read the accent and the energy symbol. The first drawing's legend
  # and the table below say what differs, so this one only names the spots.
  defp pair_diagram do
    %{
      kind: :card_pair_stacked,
      title: "Oryginał i podróbka z bliska",
      description:
        "Dwie karty jedna nad drugą: u góry oryginał z akcentem w nazwie, równą " <>
          "ramką i równymi symbolami energii; pod nim podróbka bez akcentu, z nierówną " <>
          "ramką i za dużym symbolem energii.",
      labels: ["Oryginał", "Podróbka"],
      marks: [
        {1, 20, 60, 88, 62},
        {1, 20, 312, 92, 316},
        {2, 280, 150, 230, 150},
        {2, 280, 400, 230, 400},
        {3, 20, 172, 96, 172},
        {3, 20, 428, 96, 428}
      ],
      callouts: ["Nazwa", "Ramka", "Symbole energii"]
    }
  end

  # Each row is one difference a source states and that holds for cards in
  # circulation today; the genuine card is the middle column, the counterfeit
  # the last. The test below the table says what a missing accent proves and
  # what it does not.
  defp comparison do
    %{
      columns: ["Oryginał", "Podróbka"],
      rows: [
        ["Nazwa „Pokémon”", "Ma akcent nad „é”.", "Brak akcentu."],
        ["Symbole energii", "Równe i wyśrodkowane.", "Za duże albo przesunięte."],
        ["Ramka", "Równa.", "Nierówna albo innej grubości niż na oryginale."],
        ["Kolory", "Jasne i nasycone.", "Inne niż na oryginale: zbyt blade albo zbyt jaskrawe."],
        ["Krój pisma", "Krój pisma wydawcy.", "Inny krój pisma."],
        ["Ciemna warstwa", "Ciemna warstwa w środku karty.", "Brak ciemnej warstwy."],
        ["Rewers", "Granatowa obramka.", "Blada obramka."]
      ]
    }
  end

  # The checks the printing guide leaves out, each named by what it looks at:
  # the dark middle layer at the card's side, the back's border colour and the
  # light test. The first two are Bulbapedia's tests; the light test is
  # Bulbapedia's warning that it is unreliable, so it is a preliminary check
  # and not a verdict.
  defp edge_section(_data) do
    [
      {:h2, "Bok karty, rewers i światło"},
      {:p,
       "Obejrzyj ciemną warstwę przy boku karty z bliska: oryginał ma ją w środku, " <>
         "a tanie podróbki nie. To nie to samo co ramka – ramkę widać od przodu, " <>
         "ciemną warstwę tylko z boku."},
      {:p,
       "Rewers oryginału ma granatową obramkę; blada obramka to podróbka. Na " <>
         "zdjęciu niżej granat jest niebieski, a podróbka ma tło fioletowe."},
      {:photos, back_photo()},
      {:p,
       "Test pod światło jest tylko wstępnym sprawdzeniem: Bulbapedia ostrzega, że " <>
         "prześwitywanie zależy od siły światła i odległości karty od niego, więc " <>
         "bywa zawodne. Rozstrzygaj razem z nazwą, symbolami i ramką."}
    ]
  end

  # Dutch Customs' own photograph of the two backs, the real comparison beside
  # the paragraph: the caption says only what the picture shows.
  defp back_photo do
    %{
      items: [
        %{
          src: "/images/guides/douane-card-backs.webp",
          alt:
            "Dwa rewersy kart na stole: po lewej podróbka z czerwonym krzyżykiem, " <>
              "po prawej oryginał z zielonym ptaszkiem."
        }
      ],
      caption: [
        "Po lewej podróbka (czerwony krzyżyk), po prawej oryginał (zielony ptaszek).",
        "Tło podróbki jest fioletowe, oryginału niebieskie.",
        "Ramka podróbki jest cieńsza i nierówna.",
        "Napis „Pokémon” na podróbce jest cieńszy i bledszy.",
        "Oryginał ma małe znaki ™ przy napisach, podróbka ich nie ma."
      ],
      credit: "Zdjęcie: " <> douane_link() <> ", komunikat czytany 13 grudnia 2026."
    }
  end

  # The seized counterfeit beside our own photo of the genuine card with the
  # same artwork, and the seizing service's own sentence about it.
  defp seized_photo do
    %{
      items: [
        %{
          src: "/images/guides/douane-annihilape-ex.webp",
          alt:
            "Podróbka karty Annihilape ex na wachlarzu podrobionych kart, obok " <>
              "podrobionego pudełka i boostera."
        },
        %{
          src: "/images/guides/annihilape-ex-242.webp",
          alt:
            "Oryginał karty Annihilape ex 242/193 z zestawu Paldea Evolved, ta sama " <>
              "grafika co na podróbce."
        }
      ],
      caption: [
        "Po lewej podróbka, po prawej oryginał z naszego katalogu: Annihilape ex " <>
          "242/193 z zestawu Paldea Evolved, ta sama grafika.",
        "Na podróbce widać rozmyty nadruk, jaskrawe kolory i nierówne brzegi; " <>
          "pudełko i booster też są podrobione.",
        "Holenderska służba celna podała, że na podróbkach nie było oznaczenia " <>
          "właściciela praw, a kolory, papier i obrazki różniły się od prawdziwych " <>
          "kart (" <>
          ArticleText.link("komunikat Douane", @douane_url) <> ").",
        "Zatrzymano ponad 1,7 mln takich kart – komunikat z 4 listopada 2026."
      ],
      credit:
        "Zdjęcie podróbki: " <>
          douane_link() <>
          ", komunikat czytany 13 grudnia 2026; zdjęcie oryginału: nasz katalog."
    }
  end

  defp douane_link, do: ArticleText.link("Douane (holenderska służba celna)", @douane_url)

  # "Jak sprawdzić kartę u nas": the site's own steps, the page's two figures
  # and their places, then one real card of ours with the figures this render
  # read.
  defp check_section(%{card: nil} = data) do
    [
      {:h2, "Jak sprawdzić kartę u nas"},
      {:p, page_price_sentence()},
      {:diagram, card_page_diagram()},
      {:steps, check_steps(data)},
      {:p, scanner_sentence()},
      {:p, "Każda karta na stronie ma zdjęcie i cenę, więc porównanie masz pod ręką."}
    ]
  end

  defp check_section(data) do
    [
      {:h2, "Jak sprawdzić kartę u nas"},
      {:p, page_price_sentence()},
      {:diagram, card_page_diagram()},
      {:steps, check_steps(data)},
      {:p, scanner_sentence()},
      {:cards, [card_tile(data.card)]},
      {:p, example_text(data.card)}
    ]
  end

  # The card page's order, told as it is: the cheapest shop offer first on the
  # Polish page, the Cardmarket price under it: without delivery, and with it
  # too whenever a Polish shop has the card.
  defp page_price_sentence do
    "Strona karty pokazuje u góry najtańszą ofertę na stanie, a pod nią cenę na " <>
      "Cardmarket: bez dostawy, a zwykle też z dostawą. Cena polskiego sklepu jest bez " <>
      "dostawy, a sklep z zagranicy ma ją w cenie albo podaje obok."
  end

  defp scanner_sentence do
    "Skaner rozpoznaje kartę i jej wersję, żeby pokazać cenę; nie ocenia, czy karta " <>
      "jest oryginalna."
  end

  # The card page's two figures and where each sits: the shop offer as the big
  # price at the top, the Cardmarket price as the line under it.
  defp card_page_diagram do
    %{
      kind: :card_page,
      title: "Gdzie co jest na stronie karty",
      description:
        "Schemat strony karty: u góry duża cena najtańszej oferty, pod nią " <>
          "mniejsza linia z ceną na Cardmarket, niżej lista ofert.",
      callouts: [
        "U góry: najtańsza oferta.",
        "Pod nią: cena na Cardmarket."
      ]
    }
  end

  defp check_steps(data) do
    [
      %{
        title: "Znajdź kartę",
        text:
          "Wpisz nazwę albo numer na " <>
            link_if(data.cards_path, "liście kart") <>
            " albo zeskanuj kartę " <> link_if(data.scanner_path, "skanerem") <> "."
      },
      %{
        title: "Porównaj trzy rzeczy",
        text:
          "Zdjęcie, symbol zestawu i numer na karcie muszą się zgadzać z tym, co " <>
            "pokazujemy na stronie karty."
      },
      %{
        title: "Sprawdź cenę",
        text:
          "Strona ocenia cenę sklepu: dobra jest co najmniej 5% niższa od ceny na " <>
            "Cardmarket bez dostawy, normalna – najwyżej 10% wyższa od ceny z dostawą (a gdy " <>
            "strona jej nie podaje, od ceny bez dostawy), a każda wyższa to „Drogo”."
      }
    ]
  end

  # One chosen card as a tile: its trend when it has one, else the shop's
  # price, named as what it is rather than as a trend.
  defp card_tile(card) do
    %{
      name: card.name,
      price: Format.price(card.cardmarket || card.price),
      meta: card.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
      note: tile_note(card),
      path: card.path,
      image: card.image
    }
  end

  defp tile_note(%{cardmarket: nil}), do: "najtańsza oferta sklepu, bez dostawy"
  defp tile_note(_card), do: "trend Cardmarket, bez dostawy"

  # The same card's figures in a sentence, with the shop offer when the read
  # has one. A card without a trend keeps the tile and drops the sentence's
  # numbers rather than print a blank.
  defp example_text(%{cardmarket: nil} = card) do
    "Przykład: " <>
      card.name <>
      ". " <>
      link_if(card.path, "Strona karty") <>
      " pokazuje jej zdjęcie, zestaw i numer."
  end

  defp example_text(card) do
    "Przykład: " <>
      card.name <>
      " (" <>
      plain_meta(card.meta) <>
      ") – trend Cardmarket bez dostawy " <>
      Format.price(card.cardmarket) <>
      offer_sentence(card.offer_price, card.shop_name, card.delivery) <>
      ". " <> example_warning(card)
  end

  # Without a shop offer there is one figure, so nothing to compare.
  defp example_warning(%{offer_price: nil} = card) do
    "Jeśli ktoś oferuje " <>
      link_if(card.path, "tę kartę") <> " za ułamek tej kwoty, to sygnał ostrzegawczy."
  end

  defp example_warning(card) do
    link_if(card.path, "Otwórz kartę") <>
      " i porównaj obie liczby: jeśli ktoś oferuje tę kartę za ułamek tych kwot, " <>
      "to sygnał ostrzegawczy."
  end

  defp offer_sentence(nil, _shop, _delivery), do: ", dziś bez oferty sklepu"

  # A shop abroad's price carries its delivery only when a shop at home stocks
  # the card too; every other price is the item's alone.
  defp offer_sentence(price, shop, delivery),
    do:
      ", a najtańsza oferta sklepu " <>
        Format.price(price) <> " (" <> shop <> offer_delivery(delivery) <> ")"

  defp offer_delivery(:included), do: ", z dostawą do Polski"
  defp offer_delivery(:free), do: ", z darmową dostawą do Polski"
  defp offer_delivery(_separate), do: ", bez dostawy"

  defp plain_meta(meta) do
    meta |> Enum.reject(&is_nil/1) |> Enum.join(", ")
  end

  # The faults the drawing does not carry. Each is Cardmarket's sentence and is
  # linked with that guide in "Źródła".
  defp card_checks do
    [
      "Napis „2nd edition” jest niemożliwy: są tylko pierwsze wydanie i unlimited.",
      "Złota ramka: tylko rzadkie holosy δ Delta Species i Secret Rare Gold.",
      "Kolory napisów: zielona nazwa i czerwone HP to podróbka.",
      "Tekstura GX: podróbki rzadko kopiują wytłoczenie; zdarzają się oryginalne " <>
        "GX-y bez tekstury, więc rozstrzygaj z innymi punktami."
    ]
  end

  defp packaging_checks do
    [
      "Znak wodny: Poké Ball z napisem Pokémon i symbolem praw autorskich przy „N”.",
      "Zamknięcie: najwyżej jeden szew z boku.",
      "Boostery: przodem do tyłu, nie bokiem.",
      "„Pokémon USA inc.” nie istnieje od 2009 r.: produkt z tą nazwą po tym roku " <>
        "to podróbka.",
      "Plastik: bąble przy szwie to słabsze tworzywo.",
      "Katalog: sprawdź, czy taka puszka istnieje."
    ]
  end

  defp price_section(%{cheapest: nil}) do
    [
      {:h2, "Cena w sklepach"},
      {:p, "Dziś żaden sklep z listy nie ma boostera w sprzedaży, więc ceny nie ma."}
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
    booster_price(price, shop, basis) <>
      "; dużo niższa cena w ofercie to sygnał ostrzegawczy."
  end

  defp offer_text(path) do
    "Podejrzana oferta: pełny asortyment, dostawa ponad 20 dni, brak kontaktu " <>
      "i zwrotu, „atrakcyjna” cena. Bezpieczne zakupy opisuje " <>
      link_if(path, "przewodnik po zakupach") <> "."
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  # The light test's day stands beside the other checks' day: the two were
  # read separately and the page has one note for both.
  defp facts_note(data) do
    Format.sentence(
      "Rady sprawdzone " <>
        Format.date(data.facts_checked_on) <>
        ", bok karty, rewers i światło " <>
        Format.date(data.edge_checked_on) <>
        ", a błąd cięcia " <> Format.date(data.miscut_checked_on) <> "."
    )
  end

  defp sources do
    [
      {"Cardmarket: jak rozpoznać podróbkę", "https://help.cardmarket.com/en/Counterfeits"},
      {"Pokémon Support: czy kupiłem podróbkę (test pod światło)",
       "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards"},
      {"Bulbapedia: podrobiona karta (bok karty i rewers)",
       "https://bulbapedia.bulbagarden.net/wiki/Counterfeit_card"},
      {"CGC: rodzaje błędów na kartach (miscut)",
       "https://www.cgccards.com/news/article/9851/error-card-types"},
      {"TCGplayer: czym są krzywo docięte karty Pokémon i ile są warte",
       "https://www.tcgplayer.com/content/article/What-are-Miscut-Pok%C3%A9mon-Cards/a1f779ed-4fe0-4ef7-902c-7c5313ae783a"},
      {"Douane (holenderska służba celna): 1,7 mln podrobionych kart Pokémon, " <>
         "komunikat z 4 listopada 2026, czytany 13 grudnia 2026", @douane_url}
    ]
  end
end
