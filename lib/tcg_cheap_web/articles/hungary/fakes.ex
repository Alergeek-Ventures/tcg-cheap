defmodule TcgCheapWeb.Articles.Hungary.Fakes do
  @moduledoc """
  Hungary's "Hogyan ismerd fel a hamis Pokémon kártyát?": what gives a
  counterfeit away on the card and on the packaging, where fakes turn up most,
  and today's shop price to judge a suspicious offer by.

  The price anchor is today's, from `TcgCheap.Sealed.BoosterGuide.guide/1` for
  the region's market. The checks and the fraud figures are the manufacturer's
  own advice, the Dutch customs office's account of its seizure, Cardmarket's
  spotting guide and the Hungarian media authority's test purchases, each
  linked with the day they were checked.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheap.Sealed.{BoosterGuide, Market, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :fakes

  @impl true
  def slug, do: "hamis-pokemon-kartya-felismerese"

  @impl true
  def title(_data), do: "Hogyan ismerd fel a hamis Pokémon kártyát?"

  @impl true
  def description(nil) do
    "Mire figyelj a kártyán és a csomagoláson, hol bukkannak fel a hamisítványok, " <>
      "és mennyi ma a bolti booster ára, amihez a gyanús ajánlatot mérheted."
  end

  def description(%{cheapest: %{verdict: verdict} = cheapest}) do
    "A hamis kártyát a nyomtatás és a fény árulja el; a Pokémon szerint a hamis " <>
      "csomagot az ár. A legolcsóbb angol booster " <>
      Format.price(verdict.cheapest.price) <> " (" <> cheapest.price_label <> ")."
  end

  def description(_no_offers) do
    "Mire figyelj a kártyán és a csomagoláson, hol bukkannak fel a hamisítványok, " <>
      "és mit tegyél, ha gyanús ajánlatot találsz."
  end

  @impl true
  def updated_on(%{today: today}), do: today

  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)

    %{
      today: page.today,
      cheapest: labelled(page.cheapest, region.market),
      products_path: Paths.page_path(region, :products),
      where_to_buy_path: Paths.page_path(region, {:article, :where_to_buy}),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:p,
       "A holland vám 2026. november 4-én számolt be arról, hogy egy rotterdami " <>
         "konténerben több mint 1,7 millió hamis Pokémon kártyát talált, és az összeset " <>
         "megsemmisítette. A kártyákon nem szerepelt a védjegy tulajdonosának neve, a " <>
         "színek, a papír és a képek pedig eltértek az eredetitől."},
      {:h2, "A kártyán"},
      {:list,
       [
         "A „Pokémon” szó ékezete. Ha a feliratról hiányzik az ékezet, az a Cardmarket " <>
           "szerint szinte biztos hamisítvány, nyomdahiba pedig nem valószínű.",
         "Az energia- és gyengeségjel. A hamis kártyán a kör belsejében lévő jel nagyobb " <>
           "részt kitölt, és nem középen áll.",
         "Az arany szegély. Ilyen szegély csak bizonyos ritka kártyákon van; ahol nem " <>
           "kellene lennie, ott hamisítványról árulkodik.",
         "A betűtípus és a színek. A hamisítvány halványabb, a betűi pedig eltérnek az " <>
           "eredeti kártya betűitől.",
         "A szöveg. A hamisítványon gyakran más Pokémon neve és szövege marad a kártyán, " <>
           "vagy a fejlődési szint nem illik a kártyához.",
         "A „2nd edition” felirat. A Pokémon kártyáknak első és korlátlan kiadása van, " <>
           "második nincs: ez a felirat mindig hamisítvány."
       ]},
      {:h2, "A csomagoláson és az áron"},
      {:list, packaging_points(data)},
      {:h2, "Hol bukkan fel a csalás"},
      {:p,
       "A hamis kártya mellett a csaló webáruház a másik buktató. A Nemzeti Média- és " <>
         "Hírközlési Hatóság 2026-os jelentésében szereplő, 2025-ös próbavásárlások a " <>
         "csalási kísérleteket mérték, nem a hamis kártyákat: a Vatera, a Jófogás és a " <>
         "Facebook Marketplace felületein 38 vásárlásból egy volt problémás, a " <>
         "Google-hirdetések között talált webáruházakban ötből három, a " <>
         "keresőtalálatokból nyitott webáruházakban négyből három; a jelentés szerint " <>
         "a minta nem reprezentatív, mert a tesztelők eleve gyanús hirdetéseket választottak."},
      {:h2, "A csaló webáruház jelei"},
      {:list,
       [
         "Hiányzó ÁSZF és kapcsolattartási adat: a jelentés szerint a csaló oldalak egyik " <>
           "legbiztosabb ismertetője.",
         "Egy betűben eltérő domain: az eredeti oldalhoz megtévesztően hasonlító cím.",
         "Stockfotó vagy nyilvánvalóan mesterséges intelligenciával készült kép a " <>
           "hirdetésben.",
         "Sürgetés, és a beszélgetés átterelése a platformon kívülre."
       ]},
      {:p, checkout_sentence(data)},
      {:note, facts_note(data)},
      {:h2, "Források"},
      {:sources, sources()}
    ]
  end

  defp lead(%{cheapest: %{verdict: verdict} = cheapest}) do
    "A hamis kártyát a nyomtatás és a fény árulja el: erős fény fölé tartva a hamis lap " <>
      "átlátszik, a feliratáról pedig hiányozhat a „Pokémon” ékezete. A Pokémon " <>
      "ügyfélszolgálata szerint a bontatlan csomagnál az ár a leggyorsabb jel: ma a " <>
      "legolcsóbb angol booster " <>
      Format.price(verdict.cheapest.price) <>
      " (" <> cheapest.price_label <> ")" <> typical_sentence(verdict) <> "."
  end

  defp lead(_no_offers) do
    "A hamis kártyát a nyomtatás és a fény árulja el: erős fény fölé tartva a hamis lap " <>
      "átlátszik, a feliratáról pedig hiányozhat a „Pokémon” ékezete. Ma nincs raktáron " <>
      "angol booster a figyelt boltokban, ezért az árhoz a termékoldalak adják a " <>
      "viszonyítási pontot."
  end

  defp typical_sentence(%{typical_source: :shops, typical: %Decimal{} = typical} = verdict),
    do:
      ", a boltokban jellemzően " <>
        Format.price(typical) <> " (" <> typical_label(verdict) <> ")"

  defp typical_sentence(_verdict), do: ""

  defp packaging_points(%{cheapest: %{verdict: verdict, product: product} = cheapest}) do
    [
      "A Pokémon saját ügyfélszolgálata szerint a bontatlan booster csomagot nehéz " <>
        "megkülönböztetni az eredetitől, ezért az ár a legjobb jel: ha egy csomag jóval " <>
        "az ajánlott ár alatt van, az szinte biztos figyelmeztetés.",
      "A holland vám tanácsa az online vásárlásról: figyelj a feltűnően alacsony árra, " <>
        "a homályos eladóra, valamint az eltérő logóra vagy csomagolásra. Ha kétséges, " <>
        "ne rendeld meg.",
      "A legtöbb hamisítást a Pokémon ügyfélszolgálata szerint bolhapiacokon jelentik.",
      anchor(product, verdict, cheapest)
    ]
  end

  defp packaging_points(_no_offers) do
    [
      "A Pokémon saját ügyfélszolgálata szerint a bontatlan booster csomagot nehéz " <>
        "megkülönböztetni az eredetitől, ezért az ár a legjobb jel: ha egy csomag jóval " <>
        "az ajánlott ár alatt van, az szinte biztos figyelmeztetés.",
      "A holland vám tanácsa az online vásárlásról: figyelj a feltűnően alacsony árra, " <>
        "a homályos eladóra, valamint az eltérő logóra vagy csomagolásra. Ha kétséges, " <>
        "ne rendeld meg.",
      "A legtöbb hamisítást a Pokémon ügyfélszolgálata szerint bolhapiacokon jelentik."
    ]
  end

  # The guide's own shop reading, kept apart from the manufacturer's warning
  # about its suggested retail price: it is an anchor, not a verdict.
  defp anchor(product, verdict, cheapest) do
    "Viszonyítási pont: a figyelt boltokban a legolcsóbb booster ma " <>
      Format.price(verdict.cheapest.price) <>
      " (" <>
      cheapest.price_label <>
      "), " <>
      product.set_name <>
      " szettből." <>
      typical_clause(verdict)
  end

  defp typical_clause(%{typical_source: :shops, typical: %Decimal{} = typical} = verdict) do
    " A boltokban jellemzően " <>
      Format.price(typical) <> " (" <> typical_label(verdict) <> ")."
  end

  defp typical_clause(_verdict), do: ""

  # The typical price is the shops' item price, unless only shops abroad have
  # the product, when it carries the delivery like their compared price.
  defp typical_label(%{typical_with_delivery: true}), do: "szállítással együtt"
  defp typical_label(_verdict), do: "szállítási díj nélkül"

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

  defp checkout_sentence(data) do
    "A vásárlás előtti ellenőrzésről, az elállásról és a magyar boltokról a " <>
      link_if(data.where_to_buy_path, "hol vegyél Pokémon kártyát") <>
      " című cikkünk szól."
  end

  defp facts_note(data) do
    Format.sentence(
      "A hamisításra vonatkozó adatok ellenőrzése: " <> Format.date(data.facts_checked_on)
    )
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp sources do
    [
      {"Douane: 1,7 millió hamis Pokémon kártya lefoglalása",
       "https://www.douane.nl/douane-onderschept-1-7-miljoen-nep-pokemonkaarten/"},
      {"Pokémon támogatás: hamis vagy hamisított kártyát vettem?",
       "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"},
      {"Cardmarket: a hamisítvány felismerése", "https://help.cardmarket.com/en/Counterfeits"},
      {"NMHH: hamis termékek és csalások az online platformokon",
       "https://nmhh.hu/kiadvany/55/Mediapiaci_Jelentes_2026/35/Hamis_termekek_csalasok_az_online_platformokon"}
    ]
  end
end
