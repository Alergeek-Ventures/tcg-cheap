defmodule TcgCheapWeb.Articles.Hungary.CardLanguages do
  @moduledoc """
  Hungary's "Angol vagy japán Pokémon kártya?": which edition to buy, answered
  from the tracked shops' stock and the editions' own facts: which official
  editions exist, what a tournament organizer accepts, and what changes
  between two editions of the same card.

  The shops and the stock are today's, from
  `TcgCheap.Sealed.ShopDirectory.directory/1` for the region's market. The
  guide ranks English editions only, so the page says plainly that it cannot
  compare a Japanese price with an English one. The hand-checked facts (an
  official edition is not a fake, a tournament's rule, the shops' own language
  list) carry the day they were checked in a note.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The tournament's rule and the shops' language list were checked here and
  # are not read from the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :card_languages

  @impl true
  def slug, do: "angol-vagy-japan-pokemon-kartya"

  @impl true
  def title(_data), do: "Angol vagy japán Pokémon kártya?"

  @impl true
  def description(nil), do: fallback_description()

  def description(_data), do: fallback_description()

  defp fallback_description do
    "Angol vagy japán Pokémon kártya: melyik kiadás eredeti, melyik használható " <>
      "versenyen, és mit érdemes tudni a nyelvi kiadásokról."
  end

  @impl true
  def updated_on(%{today: nil}), do: @facts_checked_on

  # The sitemap reads no data; the page reads today's price, so it changes daily.
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)

    %{
      today: directory.on,
      tracked: length(directory.shops),
      live: Enum.count(directory.shops, &(&1.sealed.in_stock > 0)),
      busiest: busiest(directory.shops),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      values_path: Paths.page_path(region, {:article, :card_value}),
      customs_path: Paths.page_path(region, {:article, :buying_abroad}),
      facts_checked_on: @facts_checked_on
    }
  end

  defp busiest(shops) do
    shops
    |> Enum.filter(&(&1.sealed.in_stock > 0))
    |> Enum.max_by(& &1.sealed.in_stock, fn -> nil end)
    |> case do
      nil -> nil
      shop -> %{name: shop.name, offers: shop.sealed.in_stock}
    end
  end

  @impl true
  def blocks(data), do: [{:lead, lead(data)} | rest(data)]

  defp lead(_data) do
    "Játékhoz az angol kártya a biztos: egy magyar szervező, a Cardverse 2026. " <>
      "június 27-i versenyének kiírása szerint csak hivatalos, angol nyelvű kártya " <>
      "játszható. Gyűjteni a japán és a kínai kiadás is ugyanolyan eredeti. A guide " <>
      "angol kiadású termékeket áraz, ezért egy japán és egy angol lap árát nem tudja " <>
      "összevetni."
  end

  defp rest(data) do
    editions_section() ++
      player_section() ++
      collector_section() ++
      stock_section(data) ++
      myths_section(data) ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp editions_section do
    [
      {:h2, "Hivatalos kiadások: a nyelv nem hamisítványjel"},
      {:p,
       "A Pokémon TCG nem csak angolul létezik. A KaijuBolt útmutatója szerint a " <>
         "kártyajáték több hivatalos nyelvi és regionális kiadásban jelenik meg, és " <>
         "egy japán vagy egyszerűsített kínai kártya attól még teljesen eredeti lehet, " <>
         "hogy ritkán látni magyar üzletben. A Card Empire a saját kínálatát angol, " <>
         "japán, koreai és kínai kiadásban árulja."},
      {:p,
       "Ugyanaz a Pokémon az egyes kiadásokban más sorszámot, ritkaságjelölést vagy " <>
         "szettnevet kaphat, ezért a japán lap nem az angol lap tükörképe, hanem külön " <>
         "termék a gyűjtői listán."}
    ]
  end

  defp player_section do
    [
      {:h2, "Játékosként: mit kér egy magyar szervező"},
      {:p,
       "A Cardverse 2026. június 27-i Standard versenyének kiírása ezt írja: „Csak " <>
         "hivatalos, angol nyelvű kártyák használhatók.” Ugyanott az is szerepel, hogy " <>
         "csak a „H” szabályjelzéssel vagy annál újabbal rendelkező kártya játszható, " <>
         "tehát a régi angol lap sem elég."},
      {:p,
       "Ez egy szervező kiírása, nem az összes magyar verseny szabálya: más " <>
         "szervezőkét nem ellenőriztük, ezért ha versenyre készülsz, nevezés előtt " <>
         "kérdezd meg a szervezőt, elfogad-e japán kártyát."}
    ]
  end

  defp collector_section do
    [
      {:h2, "Gyűjtőként: melyik kiadást válaszd"},
      {:p,
       "Ha a gyűjteményed egy angol szettlistát követ, a japán kiadás nem ugyanaz a " <>
         "sorozat: eltérhet a sorszámozás, a ritkaságjelölés és a szettnév, ezért a két " <>
         "verzió nem helyettesíti egymást a listán. A guide árai is angol kiadásra " <>
         "vonatkoznak, így egy japán példány árát ezekből nem tudod leolvasni."},
      {:p,
       "Ha a japán szettlistát gyűjtöd, vagy csak a kártya művészete érdekel, a japán " <>
         "kiadás ugyanolyan hivatalos termék."}
    ]
  end

  defp stock_section(data) do
    [
      {:h2, "Mi van ma a magyar boltokban"},
      {:p,
       "A guide " <>
         Format.number(data.tracked) <>
         " magyar boltot követ, és közülük ma " <>
         Format.number(data.live) <>
         " kínál raktáron lezárt terméket" <>
         busiest_sentence(data.busiest) <> "."},
      {:p,
       "A guide árazási köre az angol kiadás, ezért a magyar boltok japán " <>
         "kínálatának árát ez a cikk nem tudja megmutatni. A " <>
         "Japánból rendelt csomagok vámjáról és az uniós " <>
         "rendelés szabályáról a " <>
         link_if(
           data.customs_path,
           "külföldi rendelés cikkünk",
           "külföldi rendelésről szóló cikkünk"
         ) <>
         " szól."}
    ]
  end

  defp busiest_sentence(nil), do: ""

  defp busiest_sentence(%{name: name, offers: offers}) do
    "; a legtöbb ilyen ajánlatot " <> name <> " kínálja: " <> Format.offers(offers)
  end

  defp myths_section(data) do
    [
      {:h2, "Amit ne hidd el"},
      {:list,
       [
         "A japán vagy a kínai nyelv önmagában nem hamisítványjel: ezek hivatalos " <>
           "kiadások, a hamisítványt nem a nyelv alapján ismered fel.",
         "Attól, hogy egy lap eredeti, versenyen még nem biztos, hogy játszható: a " <>
           "Cardverse 2026. június 27-i kiírása angol kártyát kér.",
         "Az angol kiadás sem garantál értéket: a guide ára egy mai ajánlat, nem " <>
           "ígéret arra, hogy a kártya később többet ér."
       ]},
      {:p,
       "A hamis kártyák felismerését a " <>
         link_if(
           data.fakes_path,
           "hamis kártyákról szóló cikkünk",
           "a hamis kártyákról szóló cikkünk"
         ) <>
         " mutatja be, a kártya értékét pedig a " <>
         link_if(
           data.values_path,
           "kártyaértékről szóló cikkünk",
           "a kártyaértékről szóló cikkünk"
         ) <>
         "."}
    ]
  end

  defp link_if(nil, _label, fallback), do: fallback
  defp link_if(path, label, _fallback), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    "A nyelvi kiadásokra, a versenyszabályra és a boltok saját kínálatára vonatkozó " <>
      "adatok ellenőrzése: " <> Format.date(checked_on)
  end

  defp sources do
    [
      {"KaijuBolt: Hamis vagy eredeti Pokémon kártya?",
       "https://www.kaijubolt.hu/hamis-vagy-eredeti-pokemon-kartya"},
      {"Cardverse: Pokémon TCG Standard verseny",
       "https://www.cardverse.hu/versenyek/pokemon-tcg-standard-verseny-3/"},
      {"Card Empire: Pokémon kártyák", "https://www.cardempire.hu/pokemon/"}
    ]
  end
end
