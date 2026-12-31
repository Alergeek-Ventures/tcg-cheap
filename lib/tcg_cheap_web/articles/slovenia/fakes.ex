defmodule TcgCheapWeb.Articles.Slovenia.Fakes do
  @moduledoc """
  Slovenia's "Ponarejene Pokémon karte": the five points a buyer checks on a
  card - the border on the back, the edge, the print, the energy symbols and
  the names - then what an official product costs in the shops, to judge a
  suspicious offer by, and where a counterfeit bought from a shop can be
  reported.

  The card checks are Bulbapedia's counterfeit guide and Cardmarket's spotting
  guide, read on 13 December 2026 and linked with that day in "Viri" beside the
  market inspectorate's report page; the page says nothing about how many
  counterfeits circulate. The prices are today's, read from
  `TcgCheapWeb.Article.Rows.booster_prices/1` for the region's market: the
  newest set's products, each with the shop and the basis of its price.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, OfferComponents, Paths}

  # The checks are not in the database; the page dates them apart from the
  # prices it reads every day.
  @facts_checked_on ~D[2026-12-13]

  # Two tiles make a full row on a phone; four do on a wide screen.
  @tiles 4

  @description "Ponarejeno karto izdajo bledo modra obroba na hrbtu, manjkajoča črna " <>
                 "plast ob robu in napake v tisku. Ob tem cena uradnega izdelka v trgovinah."

  @impl true
  def topic, do: :fakes

  @impl true
  def slug, do: "ponarejene-pokemon-karte"

  @impl true
  def title(_data), do: "Ponarejene Pokémon karte: kako jih prepoznaš"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.booster_prices(region)

    %{
      today: rows.today,
      tiles: tiles(rows.products),
      shops_path: Paths.page_path(region, {:article, :where_to_buy}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The home page's cover: the card's back, the first thing this page shows and
  # the one place a counterfeit's border colour stands out; a product photo
  # would repeat the where-to-buy page's booster.
  @impl true
  def cover(_data) do
    %{schematic: %{kind: :card_backs, description: back_diagram().description}}
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:diagram, back_diagram()},
      {:diagram, card_diagram()},
      {:diagram, pair_diagram()},
      {:h2, "Cena in prodajalec"}
    ] ++
      price_blocks(data) ++
      [
        {:p, after_purchase(data.shops_path)},
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Viri"},
        {:sources, sources()}
      ]
  end

  # The answer first: the mark that gives a fake away on its own, then the page.
  defp lead do
    "Ponaredek izda obroba na hrbtu: pri uradni karti je temno modra, pri " <>
      "ponaredku bledo modra."
  end

  # The back, where the border colour the lead names actually shows.
  defp back_diagram do
    %{
      kind: :card_backs,
      title: "Hrbet karte",
      description:
        "Dve karti od zadaj: levo uradna s temno modro obrobo, desno ponaredek " <>
          "s bledo modro.",
      callouts: [
        "Hrbet: pri uradni karti je obroba temno modra.",
        "Pri ponaredku je obroba na hrbtu bledo modra."
      ]
    }
  end

  # The four points a buyer inspects on the front, in the drawing's own order.
  defp card_diagram do
    %{
      kind: :card_checkpoints,
      title: "Kaj preveriš na sprednji strani",
      description: "Risba karte s štirimi točkami.",
      marks: [{18, 140, 45, 140}, {85, 10, 85, 42}, {18, 190, 66, 190}, {282, 289, 100, 289}],
      callouts: [
        "Rob: črna vmesna plast, ki je pri ponaredku ni.",
        "Tisk: manjkajoči naglas, na primer é v imenu Pokémon.",
        "Energijski simboli: napačni, premajhni ali preveliki.",
        "Imena: napačno napisana imena kart in ilustratorjev."
      ]
    }
  end

  # The three differences the first drawing numbers, drawn side by side: a
  # name line with and without the accent over "e", a thin and a thick border,
  # even and oversized energy symbols. Orange marks only the difference.
  defp pair_diagram do
    %{
      kind: :card_pair,
      title: "Uradna karta in ponaredek od blizu",
      description:
        "Dve karti druga ob drugi: levo uradna karta z naglasom v imenu, tanko " <>
          "obrobo in enakimi energijskimi simboli; desno ponaredek brez naglasa, z " <>
          "debelo obrobo in enim prevelikim energijskim simbolom.",
      callouts: [
        "Ime: naglas je le pri uradni karti.",
        "Obroba: pri uradni karti tanka, pri ponaredku debela.",
        "Energijski simboli: pri uradni karti enaki, pri ponaredku eden prevelik."
      ]
    }
  end

  defp price_blocks(%{tiles: []}) do
    [
      {:p, "Danes v naših podatkih ni cene uradnega izdelka."}
    ]
  end

  defp price_blocks(data) do
    [
      {:p, price_intro()},
      {:products, data.tiles}
    ]
  end

  # The price of the official product is the figure a suspicious offer is
  # compared with.
  defp price_intro do
    "Ceno sumljive ponudbe primerjaj s ceno uradnega izdelka pri trgovcih, ki " <>
      "jih beremo."
  end

  defp after_purchase(path) do
    "Vračilo pri trgovcu v EU opisuje " <>
      ArticleText.link("pregled trgovin", path) <>
      "; kršitev prijaviš Tržnemu inšpektoratu prek eUprave."
  end

  # The newest English products in stock, with the shop and the basis of each
  # price: the reference a suspicious sealed offer is compared with.
  defp tiles(products) do
    products
    |> Enum.take(@tiles)
    |> Enum.map(fn product ->
      Map.merge(product.photo, %{
        name: product.name,
        price: Format.price(product.price),
        note: Shops.name(product.shop) <> " · " <> basis(product),
        path: product.path
      })
    end)
  end

  defp basis(%{basis: :domestic} = product), do: OfferComponents.bare_price_note(product)
  defp basis(_abroad), do: "z dostavo v Slovenijo"

  defp facts_note(checked_on) do
    Format.sentence("Podatki so preverjeni " <> Format.date(checked_on) <> ".")
  end

  defp sources do
    [
      {"Bulbapedia: ponarejene karte – obroba, rob in tisk",
       "https://bulbapedia.bulbagarden.net/wiki/Counterfeit_card"},
      {"Cardmarket: kako prepoznati ponaredek", "https://help.cardmarket.com/en/Counterfeits"},
      {"Tržni inšpektorat: prijava kršitve prek portala eUprava",
       "https://www.gov.si/drzavna-uprava/organi-v-sestavi/trzni-inspektorat/"}
    ]
  end
end
