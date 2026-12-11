defmodule TcgCheapWeb.Articles.Czechia.WhereToSell do
  @moduledoc """
  Czechia's "Kde prodat Pokémon karty a kolik za ně dostaneš": the two Czech
  buy-back desks that publish how they pay, what they take and what they
  refuse.

  The rates, the conditions and the process are the shops' own published
  policy, read on \`@facts_checked_on\` and attributed to the shop that states
  them. The article prints no shop price: a Cardmarket trend is the reference
  a buy-back is computed from, not a payout, and the page says so where the
  guide's own numbers could be mistaken for one.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format}

  # Both buy-back pages were opened and read on this day; a shop's rate is a
  # policy, not a price that moves with today's market.
  @facts_checked_on ~D[2026-12-11]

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
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:p,
       "Uvádíme dva výkupy, jejichž podmínky jsou zveřejněné; není to úplný " <>
         "seznam ani doporučení."}
    ] ++
      karta_process_section() ++
      accepted_section() ++
      alola_section() ++
      check_section(data) ++
      [
        {:h2, "Zdroje"},
        {:sources,
         [
           {"Kartano: výkup karet", "https://www.kartano.cz/vykup"},
           {"Alola: výkup Pokémonů", "https://vykup.alola.cz/"},
           {"Alola: podmínky výkupu", "https://vykup.alola.cz/vykup-podminky-2/"},
           {"Alola: kamenná prodejna", "https://vykup.alola.cz/kamenna-prodejna"}
         ]}
      ]
  end

  # The rate belongs to the shop that publishes it, in the same sentence: two
  # desks with different terms are not "the" buy-back price.
  defp lead do
    "Kartano uvádí, že za karty platí 75–90 % ceny Cardmarket low podle stavu " <>
      "a vzácnosti, a peníze posílá do 24 hodin od kontroly zásilky. Jiný výkup " <>
      "může platit jinak."
  end

  defp karta_process_section do
    [
      {:h2, "Jak výkup probíhá"},
      {:p,
       "Kartano chce fotky karet zepředu i zezadu, maximálně devět karet na jednu " <>
         "fotku, poslané e-mailem. Odpoví potvrzením, že jde o pravé karty, a " <>
         "odhadem výkupní ceny; karty pak pošleš na uvedenou adresu. Po kontrole " <>
         "platbu odešle do 24 hodin. Když stav neodpovídá fotkám, přijde nová " <>
         "nabídka, a když ji nepřijmeš, karty se vrátí na tvoji adresu. Kartano si " <>
         "také vyhrazuje právo od výkupu odstoupit."},
      {:note,
       "Postup a sazbu uvádí ve svém návodu Kartano; údaj ověřen " <>
         Format.date(@facts_checked_on) <> ". Výkupní ceny v našich datech nevedeme."}
    ]
  end

  defp accepted_section do
    [
      {:h2, "Co bere Kartano"},
      {:p,
       "Kartano nevykupuje běžné karty vzácnosti Common a Uncommon. Zajímají ho holo " <>
         "a promo karty a karty z limitovaných edic, nejvíc v perfektním stavu. " <>
         "Sazba 75–90 % ceny Cardmarket low proto není sazba na každou kartu: čím " <>
         "horší stav a nižší vzácnost, tím níž se nabídka posune."}
    ]
  end

  defp alola_section do
    [
      {:h2, "Druhá cesta: cena u karty"},
      {:p,
       "Alola vede výkup jako e-shop: u karty na svém webu rovnou ukazuje, za kolik " <>
         "ji vykoupí, a běžné karty uvádí zvlášť jako bulk. Cenu vidíš dřív, než " <>
         "něco pošleš, a nemusíš čekat na odhad."},
      {:p,
       "Podmínky má na svém webu: víc než pět karet musíš nejdřív zadat online a " <>
         "karty odeslat do tří pracovních dnů. Vykupuje od 200 Kč. Peníze pošle " <>
         "převodem na účet nebo na adresu, případně si je vyzvedneš osobně; kredit " <>
         "v obchodě má 25% bonus. Když některé karty nevyhovují podmínkám, účtuje " <>
         "30 Kč za jejich vrácení (na Slovensko 50 Kč). Ceny u karet platí pro " <>
         "anglické karty ve stavu NM a bez fólie, pokud u karty není jinak, a výkup " <>
         "může odmítnout, když se cena výrazně změní."},
      {:note,
       "Podmínky uvádí Alola na svém webu; údaj ověřen " <>
         Format.date(@facts_checked_on) <> ". Kamennou prodejnu má v Mladé Boleslavi."}
    ]
  end

  defp check_section(data) do
    [
      {:h2, "Než pošleš karty"},
      {:p,
       "Kartano počítá výkup z ceny, kterou na svém webu označuje „CM low“ " <>
         "(Cardmarket low), ne z ceny na našem webu; trend Cardmarketu na stránce " <>
         "karty je jiné číslo." <> value_link(data)}
    ]
  end

  defp value_link(%{card_value_path: nil}), do: ""

  defp value_link(%{card_value_path: path}) do
    " Co která čísla na stránce znamenají, popisuje " <>
      ArticleText.link("článek o zjištění ceny", path) <> "."
  end
end
