defmodule TcgCheapWeb.Articles.Sweden.CardLanguages do
  @moduledoc """
  Sweden's "5 kort eller 10?": how many cards a Pokémon booster pack holds, by
  language and product.

  The counts are the publisher's documented composition, read from the pages
  linked at the bottom and dated. The page prices nothing: the guide reads
  English products only, so a Japanese price would be a figure it does not
  have, and a Swedish price list is a link away in the booster article.

  No count is turned into arithmetic: the data has no cards per pack, so a
  per-card figure would multiply a sourced fact about a product type by a
  price for one set.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # Pack contents are publisher facts, not prices: checked by hand.
  @facts_checked_on ~D[2026-12-11]

  # Bulbapedia: an Elite Trainer Box from Scarlet & Violet onwards holds nine
  # boosters, and its Pokémon Center version eleven.
  @etb_boosters 9

  @impl true
  def topic, do: :card_languages

  @impl true
  def slug, do: "pokemon-booster-5-eller-10-kort"

  @impl true
  def title(_data), do: "5 kort eller 10? Så många kort är det i ett boosterpack"

  @impl true
  def description(_data) do
    "En engelsk booster har tio kort, en japansk standardbooster oftast fem, ett High Class " <>
      "Pack tio. Så många kort är det i ett boosterpack."
  end

  # The page is a fact sheet: its date is the day the counts were checked.
  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      booster_path: Paths.page_path(region, :booster_prices),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead,
       "En engelsk booster innehåller tio kort, en japansk standardbooster oftast fem och ett " <>
         "japanskt High Class Pack tio."},
      {:p, language_note()},
      contents_section(),
      japanese_section(),
      booster_link(data.booster_path),
      closing(data)
    ]
    |> List.flatten()
    |> Enum.reject(&is_nil/1)
  end

  defp language_note do
    "Antalet skiljer sig mellan språkversioner och mellan olika sorters boosters, så samma " <>
      "pris betyder olika mycket."
  end

  defp contents_section do
    [
      {:h2, "Så många kort är det i ett boosterpack"},
      {:list, contents_items()},
      {:p, contents_note()}
    ]
  end

  defp contents_items do
    [
      "Engelsk booster: 10 kort",
      "30th Celebration: 5 kort och 1 energikort",
      "Japansk standardbooster: oftast 5 kort",
      "Japanskt High Class Pack: 10 kort",
      "Japanskt specialset: 7, 10 eller 11 kort",
      "Booster Bundle: 6 boosters",
      "Engelsk booster box: 36 boosters",
      "ETB (Elite Trainer Box): #{@etb_boosters} boosters",
      "Pokémon Center ETB: 11 boosters"
    ]
  end

  defp contents_note do
    "En ETB från Scarlet & Violet och framåt innehåller nio boosters, " <>
      "Pokémon Center-versionen elva; ETB:n har ingen japansk motsvarighet. Japan har fler " <>
      "än en sorts booster: High Class Pack har tio kort, och enstaka specialset har sju, " <>
      "tio eller elva."
  end

  defp japanese_section do
    [
      {:h2, "Japanska boosters: kortantalet vet vi, priset inte"},
      {:p,
       "Guiden läser engelska produkter, så den kan inte säga vad en japansk booster kostar " <>
         "i dag. Kortantalet är känt från källorna nedan; priset är det inte."}
    ]
  end

  defp booster_link(nil), do: nil

  defp booster_link(path) do
    {:p,
     "Vad varje set kostar i dag står i " <>
       ArticleText.link("Vad kostar en Pokémon-booster?", path) <> "."}
  end

  defp closing(data) do
    [
      {:h2, "Källor"},
      {:sources, sources()},
      {:note,
       "Kortantalet och innehållet är kontrollerade " <>
         Format.date(data.facts_checked_on) <> "."}
    ]
  end

  defp sources do
    [
      {"Bulbapedia: Booster pack – tio kort i en engelsk booster, oftast fem i en japansk",
       "https://bulbapedia.bulbagarden.net/wiki/Booster_pack_(TCG)"},
      {"Bulbapedia: 30th Celebration – fem kort plus ett energikort",
       "https://bulbapedia.bulbagarden.net/wiki/30th_Celebration_(TCG)"},
      {"Bulbapedia: Elite Trainer Box – nio boosters, elva i Pokémon Center-versionen",
       "https://bulbapedia.bulbagarden.net/wiki/Elite_Trainer_Box_(TCG)"},
      {"Pokémon: Terastal Festival ex – ett japanskt High Class Pack med tio kort",
       "https://www.pokemon-card.com/products/sv/sv8a.html"}
    ]
  end
end
