defmodule TcgCheapWeb.Articles.Croatia.CardValue do
  @moduledoc """
  Croatia's "Kako provjeriti vrijednost Pokémon karte?": the short answer a
  reader holding a card needs: find it by name and number, or with the card
  scanner, then read its page. The page shows the Cardmarket trend, the
  cheapest shop offer with delivery stated as the Croatian card page states
  it, and the price verdict.

  The spread of the prices we read comes after that answer, as context. It is
  `TcgCheap.Cards.Value.guide/1` for the region's market, read at render time.
  In Croatia no shop at home sells singles, so the basis is `:abroad`: each
  card counts once at its cheapest in-stock offer in a shop abroad, at that
  shop's item price, without delivery. The prose says so instead of calling
  those prices what a Croatian shop charges.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Guide, Priciest, Value}
  alias TcgCheapWeb.Article
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "kako-provjeriti-vrijednost-pokemon-karte"

  @impl true
  def title(_data), do: "Kako provjeriti vrijednost Pokémon karte?"

  @doc """
  The answer to the title, the same in every data state: the spread is context,
  not the method.
  """
  @impl true
  def description(_data) do
    "Kako provjeriti vrijednost Pokémon karte: pronađi je po imenu i broju na popisu " <>
      "karata, pogledaj Cardmarketov trend, najnižu ponudu trgovine i ocjenu cijene."
  end

  # The page prints today's prices; the day they were read is its date.
  @impl true
  def updated_on(%{spread: %{on: %Date{} = today}}), do: today

  # The sitemap reads no data; the page prices today's cards, so it changes daily.
  def updated_on(_no_spread), do: Date.utc_today()

  @impl true
  def data(%TcgCheapWeb.Region{} = region, _now) do
    guide = Value.guide(region.market)
    spread = guide.spread
    example = example(region)

    %{
      today: spread && spread.on,
      basis: guide.basis,
      spread: spread,
      example: example,
      cards_path: Paths.page_path(region, :cards),
      scanner_path: Paths.page_path(region, :scanner),
      priciest_path: Article.path(region, :expensive_cards)
    }
  end

  # One real card page for the reader to open, read from the same ranking the
  # most-expensive list prints: never a slug typed into the prose.
  defp example(region) do
    with %{cards: [offer | _]} <- Priciest.market(region.market, limit: 1),
         name when is_binary(name) <- offer.set.name,
         id when is_integer(id) <- offer.set.cardmarket_expansion_id do
      %{
        name: "#{offer.card.name} #{offer.card.number}",
        path: Paths.localize(region, Guide.path(offer.card, name, id))
      }
    else
      _no_card -> nil
    end
  end

  @impl true
  def blocks(%{spread: nil} = data) do
    [
      {:lead, lead(data)},
      {:h2, "Kako provjeriti kartu koju imaš"},
      {:list, steps(data)},
      example_block(data),
      {:p, no_spread_sentence(data)}
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "Kako provjeriti kartu koju imaš"},
      {:list, steps(data)},
      example_block(data),
      {:h2, "Koliko karte stoje danas"},
      {:p, spread_sentence(data)},
      {:p, basis_sentence(data)},
      {:h2, "Što cijena ne pokazuje"},
      {:p,
       "Cijena ne govori je li karta vrijedna baš toliko: ovisi o stanju, jezičnoj " <>
         "verziji i tome koliko je ljudi traži."},
      {:p,
       ArticleText.link("Popis karata", data.cards_path) <>
         " prikazuje Cardmarketov trend; ponude trgovina vidiš na stranici karte."},
      link_block(data)
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(data) do
    "Vrijednost karte provjeri tako da je na " <>
      ArticleText.link("popisu karata", data.cards_path) <>
      " pronađeš po imenu i broju, ili je skeniraš kamerom u " <>
      ArticleText.link("skeneru karata", data.scanner_path) <>
      ". Stranica karte pokazuje Cardmarketov trend i najnižu ponudu trgovine s ocjenom " <>
      "cijene."
  end

  defp steps(data) do
    [
      "Na karti su broj i simbol seta. Po njima je potraži na " <>
        ArticleText.link("popisu karata", data.cards_path) <>
        ", ili je skeniraj kamerom u " <>
        ArticleText.link("skeneru karata", data.scanner_path) <> ".",
      "Stranica karte pokazuje Cardmarketov trend, bez dostave: jednu cijenu za sve " <>
        "jezike i stanja.",
      "Uz trend pokazuje najnižu ponudu trgovine. Kad je trgovina izvan Hrvatske, cijena " <>
        "je bez dostave; dostava je navedena uz ponudu.",
      "Ocjena uz ponudu kaže je li cijena dobra, uobičajena ili skupa u odnosu na " <>
        "Cardmarketov trend bez dostave.",
      "Kad nijedna trgovina nema karte na stanju, stranica pokazuje sam Cardmarketov " <>
        "trend, bez ponude trgovine."
    ]
  end

  defp spread_sentence(%{spread: spread}) do
    over = Decimal.new(spread.over)
    over_count = spread.over_count

    "Polovica engleskih karata u ponudama koje danas pratimo stoji " <>
      "#{Format.price(spread.median)} ili manje, a devet od deset karata " <>
      "#{Format.price(spread.ninetieth)} ili manje. Najskuplja stoji " <>
      "#{Format.price(spread.max)}." <> over_sentence(over, over_count)
  end

  # A count of zero is not news; a count needs the verb to agree with it.
  defp over_sentence(_over, 0), do: ""

  defp over_sentence(over, count) do
    " Preko #{Format.price(over)} #{verb(count)} #{Format.number(count)} " <>
      ArticleText.plural(count, ["karta", "karte", "karata"]) <> "."
  end

  defp verb(1), do: "stoji"
  defp verb(count) when count in 2..4, do: "stoje"
  defp verb(_many), do: "stoji"

  # The guide's basis says whose prices these are; a sentence written for one
  # basis is false on another, so each case is worded, not assumed.
  defp basis_sentence(%{basis: :abroad}),
    do:
      "Cijene su iz trgovina izvan Hrvatske i ne uključuju dostavu. Trošak dostave " <>
        "dodaje se na cijenu karte."

  defp basis_sentence(%{basis: :shops}),
    do: "Cijene su iz hrvatskih trgovina i ne uključuju dostavu."

  defp no_spread_sentence(%{basis: :cardmarket}),
    do:
      "Nijedna trgovina iz popisa ne prodaje pojedinačne karte, pa raspon cijena ne " <>
        "pokazujemo. Cardmarketov trend na stranici karte ostaje referenca, ne cijena trgovine."

  defp no_spread_sentence(_other_basis),
    do:
      "Danas nemamo nijednu cijenu karte iz trgovina, pa ne možemo pokazati ni raspon " <>
        "cijena. Cardmarketov trend na stranici karte ostaje referenca, ne cijena trgovine."

  defp example_block(%{example: %{name: name, path: path}}) do
    {:p,
     "Primjer stranice karte s trendom i ocjenom ponude: " <>
       ArticleText.link(name, path) <> "."}
  end

  defp example_block(_no_example), do: nil

  defp link_block(%{priciest_path: path}) when is_binary(path) do
    {:p,
     "Koliko stoje najskuplje karte u ponudama, vidiš u " <>
       ArticleText.link("popisu najskupljih karata", path) <> "."}
  end

  defp link_block(_no_article), do: nil
end
