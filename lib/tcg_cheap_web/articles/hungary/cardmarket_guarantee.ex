defmodule TcgCheapWeb.Articles.Hungary.CardmarketGuarantee do
  @moduledoc """
  Hungary's "Mit garantál a Cardmarket?": when the marketplace holds the
  seller's money, what happens when a tracked shipment does not arrive, and
  where the protection ends.

  This article prints no market prices. Every rule below is Cardmarket's own,
  from the help pages linked in the sources and checked on the day in the
  article's note.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Format

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :cardmarket_guarantee

  @impl true
  def slug, do: "cardmarket-garancia"

  @impl true
  def title(_data), do: "Mit garantál a Cardmarket?"

  @impl true
  def description(_data) do
    "Mikor tartja vissza a Cardmarket az eladó pénzét, mi történik, ha a csomag " <>
      "nem érkezik meg, és meddig tart a védelem."
  end

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(_region, _now), do: %{facts_checked_on: @facts_checked_on}

  @impl true
  def blocks(data) do
    [
      {:lead,
       "A nyomon követett rendelésnél a Cardmarket magánál tartja az eladó pénzét, " <>
         "amíg vissza nem igazolod, hogy a küldemény megérkezett. Ha a csomag nem " <>
         "kerül elő, a postai vizsgálatnak három kimenetele van: megkerül és megérkezik, " <>
         "visszakerül az eladóhoz, vagy elveszettnek nyilvánítják; az utolsó esetben a " <>
         "vevő visszakapja az árát, és akkor is, ha az eladó nem indítja el a vizsgálatot. " <>
         "A nem követett küldeménynél ez a védelem nincs meg: 40 nap után a rendszer " <>
         "automatikusan igazoltnak veszi."},
      {:h2, "Mit tesz a Trustee Service"},
      {:p,
       "A Trustee Service a nyomon követett küldeményekre vonatkozik, kevés kivétellel. " <>
         "A Cardmarket a kifizetést addig tartja magánál, amíg a vevő az oldalon vissza " <>
         "nem igazolja az érkezést, és csak ezután kapja meg a pénzt az eladó. A " <>
         "szolgáltatás díja a rendelés értékéhez igazodik, és a Cardmarket díjtáblázatában " <>
         "szerepel."},
      {:h2, "Mikor kötelező a követett szállítás"},
      {:list,
       [
         "25 euró felett minden küldeményre kötelező az ajánlott, követett szállítás.",
         "Új eladónál bizonyos, 10 euró feletti küldeményekre is.",
         "Ha az eladó küldeményeinek elvesztési aránya 2% felett van.",
         "A szállítási díjat nem az eladó szabja meg, hanem a Cardmarket rendszere. A " <>
           "csomagolási díj 2026 decemberében levélért 0,30 euró, vastag vagy ajánlott " <>
           "levélért 0,50 euró, csomagért 1,00 euró."
       ]},
      {:h2, "Ha nem érkezik meg a csomag"},
      {:p,
       "A követett küldeménynél a feladás visszaigazolása után 14 nappal jelenik meg a " <>
         "rendelésnél a „Did arrive? → NO” gomb. Ezzel a Cardmarket vizsgálat alá vonja a " <>
         "rendelést, és az eladónak 14 napja van arra, hogy megadja a tracking számot, és " <>
         "elindítsa a postai vizsgálatot. Ha ezt elmulasztja, a Cardmarket visszatéríti " <>
         "az összeget a vevőnek."},
      {:p,
       "Postai vizsgálatot a feladástól számított 30 nap után lehet indítani, és a vevő " <>
         "is indíthat, de ha baj van, az eladó feladata. A vizsgálat akár 3 hónapig is " <>
         "eltarthat, és a Cardmarket addig kivárja az eredményét, mielőtt bármit " <>
         "visszaigazol vagy visszatérít."},
      {:h2, "Ha nem igazolod az érkezést"},
      {:list,
       [
         "Követett küldemény: ha a csomag megérkezett, de nem igazolod, az ügyfélszolgálat " <>
           "7 napos határidőt ad, utána a rendszer igazoltnak veszi.",
         "Nem követett küldemény: 40 nap után a rendszer automatikusan igazolja, a " <>
           "küldemény pedig a feladás után két nappal már megérkezettként látszik, semleges " <>
           "értékeléssel."
       ]},
      {:h2, "Ha a kártya állapota nem egyezik"},
      {:p,
       "Ha a kártya rosszabb állapotú, mint a hirdetésben, a Cardmarket fokozatonként 10% " <>
         "visszatérítést javasol, de ez ajánlás, nem szabály. Ha nem születik egyezség, a " <>
         "rendelés oldaláról lehet az ügyfélszolgálathoz fordulni."},
      {:h2, "Elállás"},
      {:p,
       "A 14 napos elállás akkor jár, ha magánszemélyként kereskedőtől rendelsz, és a " <>
         "vevő vagy az eladó címe az EU-ban van. A határidő a vásárlástól a kézhezvételt " <>
         "követő 14. napig tart, a visszaküldés költsége a tiéd. A visszatérítés akkor " <>
         "indul, amikor a visszaküldött csomagot postára adtad."},
      {:h2, "Magyarul nem olvasható"},
      {:p,
       "A Cardmarket súgójának nincs magyar változata: 2026. december 11-én a " <>
         "help.cardmarket.com magyar oldala 404-es hibát adott, a német, az olasz, a " <>
         "spanyol és a francia változat elérhető volt. A fenti szabályokat ezek egyikén " <>
         "vagy angolul kell elolvasnod."},
      {:note, facts_note(data)},
      {:h2, "Források"},
      {:sources, sources()}
    ]
  end

  defp facts_note(data) do
    Format.sentence(
      "A Cardmarket szabályainak ellenőrzése: " <> Format.date(data.facts_checked_on)
    )
  end

  defp sources do
    [
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"Cardmarket: szállítási díjak és határidők",
       "https://help.cardmarket.com/en/ShippingCosts"},
      {"Cardmarket: a vevő nem igazolta az érkezést",
       "https://help.cardmarket.com/en/buyer-hasnt-confirmed-arrival"},
      {"Cardmarket: elveszett követett küldemény",
       "https://help.cardmarket.com/en/postal-investigations"},
      {"Cardmarket: hibás kártyaállapot", "https://help.cardmarket.com/en/incorrect-card-grade"},
      {"Cardmarket: elállási jog", "https://help.cardmarket.com/en/right-of-withdrawal"}
    ]
  end
end
