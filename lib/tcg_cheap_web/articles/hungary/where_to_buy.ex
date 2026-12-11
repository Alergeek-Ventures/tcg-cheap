defmodule TcgCheapWeb.Articles.Hungary.WhereToBuy do
  @moduledoc """
  Hungary's "Hol vegyél Pokémon kártyát?": which tracked Hungarian and foreign
  shops have stock today, what delivery costs, and what each kind of seller
  guarantees.

  Every shop, stock count and delivery figure is today's, from
  `TcgCheap.Sealed.ShopDirectory.directory/1` and
  `TcgCheap.Sealed.BoosterGuide.guide/1` for the region's market. The
  hand-checked consumer rules and customs facts carry the day they were
  checked, in a note of their own.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{BoosterGuide, Market, ShopDirectory, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "hol-vegyel-pokemon-kartyat"

  @impl true
  def title(_data), do: "Hol vegyél Pokémon kártyát?"

  @impl true
  def description(nil) do
    "Mely magyar és külföldi boltokban van ma raktáron Pokémon termék, mennyi " <>
      "a szállítás, és mit garantál a webáruház, a piactér vagy a bolhapiac."
  end

  def description(%{cheapest: %{verdict: verdict} = cheapest} = data) do
    "A legolcsóbb raktáron lévő booster ma " <>
      Format.price(verdict.cheapest.price) <>
      " (" <> cheapest.price_label <> ")" <> shipping_description(data) <> "."
  end

  def description(_no_offers) do
    "Mely magyar és külföldi boltokban van ma raktáron Pokémon termék, mennyi " <>
      "a szállítás, és mit garantál a webáruház, a piactér vagy a bolhapiac."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    directory = ShopDirectory.directory(region.market)

    hu =
      directory.shops
      |> Enum.filter(&(&1.sealed.in_stock > 0))
      |> Enum.sort_by(& &1.sealed.in_stock, :desc)

    abroad =
      directory.abroad
      |> Enum.filter(&(&1.sealed.in_stock > 0))
      |> Enum.sort_by(& &1.sealed.in_stock, :desc)

    %{
      today: directory.on,
      cheapest: labelled(page.cheapest, region.market),
      tracked_hu: length(directory.shops),
      live_hu: length(hu),
      hu: Enum.map(hu, &hu_row/1),
      abroad: Enum.map(abroad, &abroad_row/1),
      singles: singles_rows(directory.abroad),
      shipping_from: min_shipping(hu),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      boosters_path: Paths.page_path(region, {:article, :booster_prices}),
      buying_path: Paths.page_path(region, {:article, :buying_abroad}),
      cardmarket_path: Paths.page_path(region, {:article, :cardmarket_guarantee}),
      facts_checked_on: @facts_checked_on
    }
  end

  defp hu_row(shop) do
    %{
      name: shop.name,
      offers: shop.sealed.in_stock,
      shipping: shop.shipping_from,
      free: shop.free_shipping_from,
      pickup: shop.pickup_city
    }
  end

  defp abroad_row(shop) do
    %{
      name: shop.name,
      country: country_name(shop.country),
      offers: shop.sealed.in_stock,
      delivery: shop.delivery && shop.delivery.shipping_from
    }
  end

  defp singles_rows(shops) do
    shops
    |> Enum.filter(&(&1.singles.in_stock > 0))
    |> Enum.sort_by(& &1.singles.in_stock, :desc)
    |> Enum.map(fn shop -> %{name: shop.name, count: shop.singles.in_stock} end)
  end

  defp min_shipping([]), do: nil

  defp min_shipping(shops) do
    shops
    |> Enum.map(& &1.shipping_from)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(fn -> nil end)
  end

  defp country_name("CZ"), do: "Csehország"
  defp country_name("PL"), do: "Lengyelország"
  defp country_name("DE"), do: "Németország"
  defp country_name("NL"), do: "Hollandia"
  defp country_name("PT"), do: "Portugália"
  defp country_name("HR"), do: "Horvátország"
  defp country_name("SE"), do: "Svédország"
  defp country_name("DK"), do: "Dánia"
  defp country_name("GB"), do: "Egyesült Királyság"
  defp country_name(other), do: other

  defp labelled(nil, _market), do: nil

  defp labelled(%{verdict: %{cheapest: %{shop: shop}}} = cheapest, market) do
    Map.put(cheapest, :price_label, price_label(shop, market))
  end

  defp labelled(cheapest, _market), do: cheapest

  defp price_label(shop, market) do
    if Market.domestic?(shop, market), do: "szállítási díj nélkül", else: delivered_label(shop)
  end

  defp delivered_label(shop) do
    case Shops.fetch(shop) do
      {:ok, %{country: country}} -> Countries.fetch!(country).delivered_from()
      :error -> "szállítással együtt"
    end
  end

  @impl true
  def blocks(data) do
    [{:lead, lead(data)}] ++
      intro(data) ++
      shop_section(data) ++
      abroad_section(data) ++
      [
        {:h2, "Mit garantál a csatorna"},
        {:list, guarantee_points(data)},
        {:h2, "Hol találsz még"},
        {:p, unchecked_shops_note()},
        {:h2, "Külföldről rendelés"},
        {:p, customs_paragraph(data)},
        {:note, facts_note(data)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp lead(%{cheapest: nil}) do
    "Ma egyik figyelt boltban sincs raktáron angol booster; a boltok és a " <>
      "szállítási díjak listája ettől még érvényes."
  end

  defp lead(%{cheapest: %{product: product, verdict: verdict} = cheapest} = data) do
    shop = Shops.name(verdict.cheapest.shop)

    "A legolcsóbb raktáron lévő booster ma " <>
      Format.price(verdict.cheapest.price) <>
      " (" <>
      cheapest.price_label <>
      "), " <>
      product.set_name <> " szettből, " <> shop <> " kínálatában." <> shipping_sentence(data)
  end

  defp shipping_sentence(%{shipping_from: %Decimal{} = from}) do
    " A raktáron lévő magyar boltoknál a szállítás " <> Format.price(from) <> "-tól indul."
  end

  defp shipping_sentence(_no_shipping), do: ""

  defp shipping_description(%{shipping_from: %Decimal{} = from}) do
    "; a raktáron lévő magyar boltoknál a szállítás " <> Format.price(from) <> "-tól indul"
  end

  defp shipping_description(_no_shipping), do: ""

  defp intro(%{hu: [], abroad: []}), do: []

  defp intro(data) do
    [
      {:p,
       "A " <>
         Format.number(data.tracked_hu) <>
         " figyelt magyar bolt közül ma " <>
         Format.number(data.live_hu) <>
         " boltban van raktáron Pokémon termék. Ahol nincs friss ajánlatunk, az nem " <>
         "jelenti azt, hogy a bolt nem árul kártyát. A szállítás díja minden boltnál külön " <>
         "oszlopban szerepel, a raktáron lévő ajánlatok száma mellett. A " <>
         link_if(data.boosters_path, "boosterárakról szóló cikkünk") <>
         " szettenként mutatja az árakat."}
    ]
  end

  defp shop_section(%{hu: []}), do: []

  defp shop_section(data) do
    [
      {:h2, "Magyar boltok, ahol ma van raktáron"},
      {:table,
       ["Bolt", "Raktáron lévő ajánlat", "Szállítás ettől", "Ingyenes szállítás", "Átvétel"],
       shop_rows(data)}
    ]
  end

  defp abroad_section(%{abroad: []}), do: []

  defp abroad_section(data) do
    [
      {:h2, "Külföldi boltok, ahonnan rendelhetsz"},
      {:table, ["Bolt", "Ország", "Raktáron lévő ajánlat", "Szállítás ettől"], abroad_rows(data)},
      {:p, abroad_note(data)}
    ]
  end

  defp shop_rows(%{hu: rows}) do
    Enum.map(rows, fn row ->
      [
        row.name,
        Format.offers(row.offers),
        price_cell(row.shipping),
        free_cell(row.free),
        row.pickup || "–"
      ]
    end)
  end

  defp free_cell(nil), do: "–"
  defp free_cell(%Decimal{} = free), do: Format.price(free) <> " felett"

  defp price_cell(nil), do: "–"
  defp price_cell(%Decimal{} = price), do: Format.price(price)

  defp abroad_rows(%{abroad: rows}) do
    Enum.map(rows, fn row ->
      [row.name, row.country, Format.offers(row.offers), price_cell(row.delivery)]
    end)
  end

  defp abroad_note(%{singles: []}) do
    "A figyelt külföldi boltoknál ma nincs raktáron single kártya. A szállítási díj " <>
      "a táblázatban a Magyarországra szállítás alsó határa, a termék árát nem tartalmazza."
  end

  defp abroad_note(%{singles: rows}) do
    names =
      Enum.map(rows, fn row -> row.name <> ": " <> Format.number(row.count) <> " ajánlat" end)

    "Single kártya is van a figyelt külföldi boltok kínálatában: " <>
      Enum.join(names, "; ") <>
      ". A szállítási díj a táblázatban a Magyarországra szállítás alsó határa, a " <>
      "termék árát nem tartalmazza."
  end

  defp guarantee_points(data) do
    [
      "Webáruház: ha kereskedőtől rendelsz, a kézhezvételtől számított 14 napon belül " <>
        "indoklás nélkül elállhatsz. A visszaküldés költsége a tiéd, hacsak a kereskedő " <>
        "nem vállalja magára. Ez a jog a távollévők között kötött szerződésre vonatkozik: " <>
        "a boltban, a pulton vásárolt termékre nem jár.",
      "Piactér: az eladó lehet magánszemély, és akkor nem jár a 14 napos elállás. " <>
        "A platformnak fel kell tüntetnie, hogy kereskedő vagy magánszemély az eladó. " <>
        "A Cardmarket vásárlóvédelméről a " <>
        link_if(data.cardmarket_path, "Cardmarket-garancia cikkünk") <> " szól.",
      "A magyar nyelvű oldal és a .hu domain nem bizonyít magyar kereskedőt: a " <>
        "Nemzeti Kereskedelmi és Fogyasztóvédelmi Hivatal szerint a magyar nyelvű " <>
        "reklám is lehet külföldi eladóé.",
      "Bolhapiac: a Pokémon saját támogatási oldala szerint a hamis kártyákat " <>
        "leggyakrabban bolhapiacokon jelentik. A " <>
        link_if(data.fakes_path, "hamis kártyákról szóló cikkünk") <>
        " megmutatja, mire figyelj."
    ]
  end

  # Two shops the guide does not track, checked once and dated: a fact about
  # those pages, not a recommendation and not compared with the tracked shops.
  defp unchecked_shops_note do
    "A szupermarketek és a játékboltláncok nem szerepelnek a figyelt boltok között, " <>
      "ezért az áraikat nem hasonlítjuk össze. 2026. december 11-én a Rossmann webáruházának keresője " <>
      "nem adott találatot Pokémon termékre, a Regio Játék saját oldalán viszont volt " <>
      "booster, Elite Trainer Box és Booster Bundle."
  end

  defp customs_paragraph(data) do
    "Az EU-n kívülről rendelt csomagra 2026. július 1. óta tételenként 3 euró " <>
      "átalányvám, november 1. óta pedig tételenként 2 euró uniós kezelési díj is jön. " <>
      "A vám mellett áfa is jár, ha a webshop nem szedte be a rendeléskor. A " <>
      "tételek értelmezését és a 2028-as határidőt a " <>
      link_if(data.buying_path, "külföldi rendelésről szóló cikkünk") <> " mutatja."
  end

  defp facts_note(data) do
    Format.sentence(
      "A fogyasztói jogra és a vámra vonatkozó adatok ellenőrzése: " <>
        Format.date(data.facts_checked_on)
    )
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp sources do
    [
      {"Európa: elállás és visszaküldés",
       "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_hu.htm"},
      {"Európa: fogyasztói jogok vásárlásnál",
       "https://europa.eu/youreurope/citizens/consumers/shopping/shopping-consumer-rights/index_hu.htm"},
      {"NKFH: ha a netről vásárolunk",
       "https://nkfh.gov.hu/hirek/ha-a-netrol-vasarolunk-tippek-es-tanacsok"},
      {"Rossmann: Pokémon keresés", "https://shop.rossmann.hu/talalatok?q=pokemon"},
      {"Regio Játék: Pokémon termékek", "https://www.regiojatek.hu/mesehos-1481-pokemon.html"},
      {"Pokémon támogatás: hamis kártyák",
       "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"},
      {"A Tanács (EU) 2026/382 rendelete: 3 eurós átalányvám",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R0382"},
      {"A Bizottság (EU) 2026/2152 felhatalmazáson alapuló rendelete: 2 eurós kezelési díj",
       "https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:32026R2152"},
      {"Áfa tv. 82. §: a 27%-os áfa", "https://njt.jog.gov.hu/jogszabaly/2007-127-00-00"}
    ]
  end
end
