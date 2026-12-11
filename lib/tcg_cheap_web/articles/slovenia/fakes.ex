defmodule TcgCheapWeb.Articles.Slovenia.Fakes do
  @moduledoc """
  Slovenia's "Ponarejene Pokémon karte": how to tell a counterfeit card from a
  real one, why a gold or Chinese card is not a fake by itself, and what a
  buyer can do after buying one.

  The article reads no prices, so it has no `basis` and no stock branch: its
  only number is the seizure it quotes. Everything it states about
  counterfeits, the languages the cards are printed in and where to report a
  seller is in its "Viri" section, with the day it was checked. The page is
  deliberately short: it is advice, not data.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :fakes

  @impl true
  def slug, do: "ponarejene-pokemon-karte"

  @impl true
  def title(_data), do: "Ponarejene Pokémon karte: kako jih prepoznaš"

  @impl true
  def description(_data) do
    "Ponarejeno Pokémon karto izdajo bledo modra obroba, manjkajoča črna plast " <>
      "na robu in napake v tisku. Kaj preveriš in kaj narediš, če si jo kupil."
  end

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      facts_checked_on: @facts_checked_on,
      where_path: Paths.page_path(region, {:article, :where_to_buy})
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:h2, "Kaj preveri na karti"},
      {:list, checks()},
      {:p, sealed_caveat()},
      {:h2, "Zlata karta: kaj pravi TCG Park"},
      {:p, gold()},
      {:h2, "Kitajska karta ni nujno ponaredek"},
      {:p, languages()},
      {:h2, "Kaj so našli carinski organi"},
      {:p, seizure()},
      {:h2, "Če si ponaredek kupil"},
      {:list, after_purchase(data)},
      {:h2, "Viri"},
      sources(),
      {:note,
       "Podatki o ponaredkih, jezikih in zasegu so preverjeni " <>
         Format.date(data.facts_checked_on) <> "."}
    ]
  end

  # The answer first: the three signs a buyer can check, as Bulbapedia states
  # them, and their limit.
  defp lead do
    "Po Bulbapediji ponaredek izdajo bledo modra obroba hrbtne strani, " <>
      "manjkajoča črna vmesna plast na robu karte in napake v tisku; noben " <>
      "preizkus ni stoodstoten. Pri zaprtem booster paketku karte ne moreš " <>
      "preveriti, dokler ga ne odpreš."
  end

  defp gold do
    "V pogostih vprašanjih TCG Parka je opisana uradna zlata različica karte Mew EX " <>
      "205/165 iz kompleta Pokémon 151 Mew & Mewtwo Promo (Ultra Premium Collection)."
  end

  defp checks do
    [
      "Obroba na hrbtu: po Bulbapediji je obroba uradne karte temno modra; če je " <>
        "bledo modra, karta skoraj zagotovo ni uradna.",
      "Rob karte: po Bulbapediji ima uradna karta poleg sprednje in zadnje plasti še " <>
        "črno vmesno plast, ki jo vidiš, če natančno pogledaš rob. Ponarejenim kartam " <>
        "ta plast pogosto manjka.",
      "Tisk: po Bulbapediji so pogoste napake manjkajoči naglas, na primer é v imenu " <>
        "Pokémon, napačni ali premajhni energijski simboli ter napačno napisana imena " <>
        "kart in ilustratorjev; barve in ostrina tiska se razlikujejo.",
      "Svetloba: po poročanju NL Timesa so ponarejene karte pogosto bolj prosojne od " <>
        "uradnih, a Bulbapedia opozarja, da preizkus s svetlobo sam po sebi ni " <>
        "zanesljiv.",
      "Cena in prodajalec: nizozemska carina med sumljive znake šteje opazno nizko " <>
        "ceno, nejasnega prodajalca ter drugačen logotip ali embalažo."
    ]
  end

  defp sealed_caveat do
    "Vsi ti preizkusi veljajo za posamezno, odprto karto. Po poročanju NL Timesa " <>
      "Pokémon priznava, da je ponaredke v zaprtih booster paketkih včasih težko " <>
      "ločiti od pravih."
  end

  defp languages do
    "Po Bulbapediji uradne karte izhajajo v 13 jezikih, med njimi v tradicionalni in " <>
      "poenostavljeni kitajščini; prej so izhajale tudi v nizozemščini, poljščini in " <>
      "ruščini. Kitajski napis torej ni dokaz ponaredka."
  end

  defp seizure do
    "Carinski organi na Nizozemskem so maja 2026 v pristanišču Rotterdam v enem " <>
      "kontejnerju našli 1.719.000 ponarejenih kart in jih uničili; objavljeno je " <>
      "bilo 4. novembra 2026. Polovica kontejnerja je bila napolnjena s kartami, ki " <>
      "so bile na prvi pogled videti pristne; razlikovale so se po barvah, materialu, " <>
      "slikah in kakovosti, na njih pa ni bilo sklica na lastnika blagovne znamke."
  end

  defp after_purchase(data) do
    [
      "Če si karto kupil pri trgovcu v EU, lahko od nakupa na daljavo odstopiš v " <>
        "14 dneh; postopek in izjeme opisuje " <>
        ArticleText.link("pregled trgovin", data.where_path) <> ".",
      "Kršitev lahko prijaviš Tržnemu inšpektoratu. Na njegovi strani piše: " <>
        "»Pred oddajo prijave preverite pristojnosti Tržnega inšpektorata.« Obrazec " <>
        "je na portalu eUprava."
    ]
  end

  defp sources do
    {:sources,
     [
       {"NL Times: 1.719.000 ponarejenih kart v kontejnerju v Rotterdamu (4. 11. 2026)",
        "https://nltimes.nl/2026/11/04/17-million-counterfeit-pokemon-cards-found-rotterdam-shipping-container"},
       {"Douane: 1,7 milijona ponarejenih kart zaseženih v Rotterdamu (4. 11. 2026)",
        "https://www.douane.nl/douane-onderschept-1-7-miljoen-nep-pokemonkaarten/"},
       {"Bulbapedia: Counterfeit card – preizkusi obrobe, roba in svetlobe",
        "https://bulbapedia.bulbagarden.net/wiki/Counterfeit_card"},
       {"Bulbapedia: Pokémon Trading Card Game – jeziki izdaj",
        "https://bulbapedia.bulbagarden.net/wiki/Pok%C3%A9mon_Trading_Card_Game"},
       {"TCG Park: pogosta vprašanja – zlata karta Mew EX 205/165",
        "https://www.tcgpark.com/si/pogosta-vprasanja"},
       {"Tržni inšpektorat: prijava kršitve prek portala eUprava",
        "https://www.gov.si/drzavna-uprava/organi-v-sestavi/trzni-inspektorat/"}
     ]}
  end
end
