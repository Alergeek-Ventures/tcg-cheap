defmodule TcgCheapWeb.Articles.Czechia.WhereToSell do
  @moduledoc """
  Czechia's "Kde prodat Pokémon karty a kolik za ně dostaneš": the two Czech
  buy-back desks that publish how they pay, what they take and what they
  refuse.

  The rates, the conditions and the process are the shops' own published
  policy, read on `@facts_checked_on` and attributed to the shop that states
  them. The page's one card shelf is today's read of the guide's dearest-card
  ranking: each tile heads with the Cardmarket trend, the card's one price, and
  prints the cheapest in-stock shop offer under it through
  `TcgCheapWeb.Article.Layouts.offer_line/2`. A buy-back is computed from the
  Cardmarket low, so it is neither of those two figures, and the page says so
  where the guide's own numbers could be mistaken for a payout.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  # Both buy-back pages were opened and read on this day; a shop's rate is a
  # policy, not a price that moves with today's market.
  @facts_checked_on ~D[2026-12-11]

  # The card tiles: the dearest cards of the ranking, four to a phone row.
  @tiles 4

  @impl true
  def topic, do: :where_to_sell

  @impl true
  def slug, do: "kde-prodat-pokemon-karty"

  @impl true
  def title(_data), do: "Kde prodat Pokémon karty a kolik za ně dostaneš"

  @impl true
  def description(_data) do
    "Kde prodat Pokémon karty v Česku: co platí Kartano a Alola, jak výkup " <>
      "probíhá, co neberou a na co si dát pozor."
  end

  # The article states a policy, not today's prices, so its date is the day the
  # shops' pages were read, not the day a reader happens to open it.
  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      card_value_path: TcgCheapWeb.Article.path(region, :card_value),
      facts_checked_on: @facts_checked_on,
      cards: region |> Rows.expensive_cards(limit: @tiles) |> Map.fetch!(:cards),
      shops: [
        %{
          key: "kartano",
          name: "Kartano",
          url: "https://www.kartano.cz/vykup",
          note: "75–90 % ceny Cardmarket low · platba do 24 h",
          delivery: nil
        },
        %{
          key: "alola",
          name: "Alola",
          url: "https://vykup.alola.cz/",
          note: "cena u karty · výkup od 200 Kč · kredit +25 %",
          delivery: nil
        }
      ]
    }
  end

  # The home page's picture: the dearest card the page's own tile row draws.
  @impl true
  def cover(%{cards: cards}) do
    case Enum.find_value(cards, & &1.image) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_cards), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:chips, chips()},
      {:h2, "Dva výkupy"},
      {:p, "Dva výkupy se zveřejněnými podmínkami; není to úplný seznam."},
      {:shops, data.shops}
    ] ++
      process_section() ++
      accepted_section() ++
      cards_section(data) ++
      [
        {:h2, "Zdroje"},
        {:sources,
         [
           {"Kartano: výkup", "https://www.kartano.cz/vykup"},
           {"Alola: výkup", "https://vykup.alola.cz/"},
           {"Alola: podmínky", "https://vykup.alola.cz/vykup-podminky-2/"},
           {"Alola: kamenná prodejna", "https://vykup.alola.cz/kamenna-prodejna"}
         ]}
      ]
  end

  # The rates of both desks in one sentence: the two shops pay differently, so
  # each figure names the shop that publishes it.
  defp lead do
    "Kartano platí 75–90 % ceny Cardmarket low a peníze posílá do 24 hodin od " <>
      "kontroly zásilky; Alola ukazuje cenu u karty a vykupuje od 200 Kč."
  end

  defp chips do
    [
      %{
        label: "Kartano platí",
        value: "75–90 %",
        caption: "Cardmarket low",
        detail: "stav a vzácnost"
      },
      %{
        label: "Platba",
        value: "do 24 h",
        caption: "od kontroly zásilky",
        detail: "Kartano"
      },
      %{
        label: "Alola vykupuje od",
        value: "200 Kč",
        caption: "minimum výkupu",
        detail: nil
      },
      %{
        label: "Kredit v obchodě",
        value: "+25 %",
        caption: "místo peněz",
        detail: "Alola"
      }
    ]
  end

  defp process_section do
    [
      {:h2, "Jak výkup probíhá"},
      {:p,
       "Pošli fotky karet e-mailem, nejvýš devět na jednu fotku; Kartano potvrdí " <>
         "pravost, odhadne cenu a po kontrole pošle peníze do 24 hodin. Když stav " <>
         "nesedí, nabídne novou cenu, nebo karty vrátí."},
      {:note, "Postup uvádí Kartano; ověřeno " <> Format.date(@facts_checked_on) <> "."}
    ]
  end

  defp accepted_section do
    [
      {:h2, "Co berou"},
      {:p,
       "Kartano nevykupuje Common a Uncommon, Alola bere i bulk; Alola vykupuje " <>
         "od 200 Kč, platí převodem nebo osobně a nevhodné karty vrátí za 30 Kč " <>
         "(na Slovensko 50 Kč)."},
      {:note, "Podmínky uvádí Alola; ověřeno " <> Format.date(@facts_checked_on) <> "."}
    ]
  end

  defp cards_section(%{cards: []}) do
    [
      {:h2, "Karty, které se vyplatí prodat"},
      {:p,
       "Dnes nemá v našich datech cenu žádná karta z žebříčku, proto příklady " <>
         "neukazujeme. Ceny se obnovují každý den."}
    ]
  end

  # The shelf still shows the cards a reader might sell: the dearest of the
  # ranking, headed by the Cardmarket trend and with the cheapest in-stock shop
  # offer under it.
  defp cards_section(%{cards: cards} = data) do
    [
      {:h2, "Karty, které se vyplatí prodat"},
      {:p, cards_basis() <> value_link(data)},
      {:cards, card_tiles(cards, tile_text())}
    ]
  end

  # The tile row the guide's card lists draw: the Cardmarket trend as the one
  # price, the shop's offer beneath it from the shared line, and the trend's
  # own gap named where it is missing.
  defp card_tiles(cards, text) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: card_price(row, text),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: Layouts.offer_line(row, text) || text.no_offer,
        path: row.path,
        image: row.image
      }
    end)
  end

  defp card_price(%{price: nil}, text), do: text.market_unknown
  defp card_price(%{price: price}, _text), do: Format.price(price)

  # The words the shared offer line writes: the shop, the offer's price and its
  # basis. A Czech shop prices the card without delivery; a shop abroad says
  # whether its delivery to Czechia is in the price.
  defp tile_text do
    %{
      market_unknown: "bez trendu Cardmarket",
      no_offer: "žádná nabídka obchodu",
      delivery_included: "s dopravou",
      delivery_separate: "+ doprava",
      basis_domestic: "bez dopravy"
    }
  end

  defp cards_basis do
    "Cena karty je trend Cardmarket bez dopravy; pod ní je nejlevnější nabídka " <>
      "skladu se jménem obchodu a údajem o dopravě, pokud ji obchod má. Výkup se " <>
      "počítá z ceny Cardmarket low, takže nabídnutá částka je jiná."
  end

  defp value_link(%{card_value_path: nil}), do: ""

  defp value_link(%{card_value_path: path}) do
    " Jak cenu číst, popisuje " <> ArticleText.link("článek", path) <> "."
  end
end
