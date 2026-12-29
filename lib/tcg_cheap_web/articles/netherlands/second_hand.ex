defmodule TcgCheapWeb.Articles.Netherlands.SecondHand do
  @moduledoc """
  Nederland: "Tweedehands Pokémon-kaarten kopen zonder spijt" — eerst de kaart
  opzoeken op de kaartpagina, hem desnoods scannen, en pas dan betalen. De gids
  leest geen vraagprijzen op marktplaatsen; wat je van een particulier koopt,
  staat hier dus niet als prijs.

  De voorbeeldkaarten komen bij elke render uit
  TcgCheapWeb.Article.Rows.card_value/1. Elke tegel kop met de Cardmarket-trend
  zonder verzending, de ene prijs van de kaart, en zet daaronder de goedkoopste
  aanbieding bij een winkel als regel: de winkel, de prijs van die aanbieding en
  de basis. De regels over particuliere verkopers en over terugsturen komen van
  Your Europe en zijn op één dag gelezen, met die datum in de notitie.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format}

  @facts_checked_on ~D[2026-12-12]

  # A tile's offer line: the shop, the offer's own price and its basis. A value
  # row carries no delivery flag, so an offer from a shop abroad is marked as
  # the card page printing its delivery, as the card list words that basis.
  @offer_text %{
    no_offer: "geen aanbieding bij een winkel",
    basis_domestic: "zonder verzending",
    delivery_included: "met verzending naar Nederland",
    delivery_separate: "verzending op de kaartpagina"
  }

  @impl true
  def topic, do: :second_hand

  @impl true
  def slug, do: "tweedehands-pokemon-kaarten"

  @impl true
  def title(_data), do: "Tweedehands Pokémon-kaarten kopen zonder spijt"

  @impl true
  def description(_data) do
    "Zoek de kaart op: trend, winkelprijzen en oordeel op de kaartpagina, en scan hem " <>
      "met je camera. De gids heeft geen vraagprijzen van marktplaatsen."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.card_value(region)

    %{
      today: rows.today,
      cards: Enum.take(rows.cards, 2),
      cards_path: rows.cards_path,
      scanner_path: rows.scanner_path,
      singles_shops: singles_shops(region),
      facts_checked_on: @facts_checked_on
    }
  end

  # The home shops that price single cards: the shop's price is what a private
  # seller is compared with.
  defp singles_shops(region) do
    region.market
    |> ShopDirectory.directory()
    |> Map.fetch!(:shops)
    |> Enum.filter(&(&1.singles.in_stock > 0))
    |> Enum.sort_by(&{-&1.singles.in_stock, &1.name})
    |> Enum.map(&singles_shop_row/1)
  end

  defp singles_shop_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      note: loose_cards(shop.singles.in_stock),
      delivery: shop.shipping_from && "vanaf " <> Format.price(shop.shipping_from)
    }
  end

  # The home page's cover: the three kinds of wear this page teaches, drawn as
  # the page draws them. The old-card page beside it shows a card's picture, so
  # two articles about old cards do not open with the same photo.
  @impl true
  def cover(_data) do
    %{schematic: %{kind: :card_wear, description: wear_diagram().description}}
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:diagram, wear_diagram()},
      examples_section(data),
      shops_section(data),
      {:h2, "Zo lees je de kaartpagina"},
      {:p, page_text(data)},
      {:h2, "Bij een particulier of een winkel"},
      {:p, private_text()},
      {:p, shop_text()},
      {:note, facts_note(data)},
      {:h2, "Bronnen"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp shops_section(%{singles_shops: []}), do: []

  defp shops_section(data) do
    [
      {:h2, "Losse kaarten bij winkels"},
      {:shops, data.singles_shops, %{more: "Toon de overige winkels (%{count})"}}
    ]
  end

  defp lead do
    "Een tweedehands kaart heeft geen vaste prijs. Zoek hem op de kaartpagina: de " <>
      "trend, de winkelprijzen en het oordeel."
  end

  # What "staat" looks like on a card, where the lead sends the reader to
  # check it: the three marks a photo can hide.
  defp wear_diagram do
    %{
      kind: :card_wear,
      title: "Sporen van gebruik",
      description:
        "Drie panelen: een schone hoek naast een hoek die wit is afgesleten, een " <>
          "kras op het oppervlak en een vouw in de kaart.",
      callouts: [
        "Hoek: schoon of wit afgesleten langs de rand.",
        "Kras op het oppervlak.",
        "Vouw: een lijn over de hele kaart."
      ]
    }
  end

  defp examples_section(%{cards: []}), do: []

  defp examples_section(data) do
    [
      {:h2, "Voorbeeldkaarten met een trend"},
      {:p,
       "De prijs op de tegel is de Cardmarket-trend zonder verzending; heeft een " <>
         "winkel de kaart, dan staat daaronder de goedkoopste aanbieding met de basis " <>
         "van die prijs. De link opent de kaartpagina met trend, aanbiedingen en oordeel."},
      {:cards, card_tiles(data.cards)}
    ]
  end

  # A tile heads with the trend and prints the shop's cheapest offer under it:
  # the shop, the offer's price and the offer's basis, never the card's price.
  defp card_tiles(cards) do
    Enum.map(cards, fn row ->
      %{
        name: row.name,
        price: card_price(row),
        meta: row.meta |> Enum.reject(&is_nil/1) |> Enum.join(" · "),
        note: Layouts.offer_line(with_basis(row), @offer_text) || @offer_text.no_offer,
        path: row.path,
        image: row.image
      }
    end)
  end

  defp with_basis(%{basis: :abroad} = row), do: Map.put_new(row, :delivery, :separate)
  defp with_basis(row), do: row

  # A value example can lack a Cardmarket trend beside tiles that print one;
  # the gap is named rather than left empty (PRODUCT.md: show missing as missing).
  defp card_price(%{price: nil}), do: "geen Cardmarket-trend"
  defp card_price(%{price: price}), do: Format.price(price)

  defp page_text(data) do
    "Open de kaart in de " <>
      link_or_text("kaartenlijst", data.cards_path) <>
      " of scan hem met de " <>
      link_or_text("scanner", data.scanner_path) <>
      ". Bovenaan de kaartpagina staat de goedkoopste aanbieding van de gewone versie, als die op voorraad is, met het oordeel; " <>
      "daaronder staat de Cardmarket-prijs waarmee het oordeel vergelijkt, voor alle " <>
      "talen en kaartstaten. Een prijs is goed als hij minstens 5% onder de trend zonder " <>
      "verzending ligt; meer dan 10% boven de prijs waarmee de pagina vergelijkt, is " <>
      "duur. Kaarten van vóór Sword & Shield krijgen geen oordeel."
  end

  defp private_text do
    "Your Europe zegt: goederen die van een particulier worden gekocht, vallen niet " <>
      "onder het herroepingsrecht. Let dus op de status van de verkoper, " <>
      "professioneel of particulier, als je op een online marktplaats koopt."
  end

  defp shop_text do
    "Koop je online bij een winkel in de EU, dan mag je de koop binnen 14 dagen na " <>
      "levering zonder opgave van redenen ongedaan maken; de verzend- en " <>
      "verpakkingskosten van de retour betaal je zelf, tenzij de winkel die kosten " <>
      "op zich neemt."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "De regels over retourneren en particuliere verkopers zijn op " <>
      Format.date(date) <> " gelezen bij Your Europe."
  end

  defp sources do
    {:sources,
     [
       {"Your Europe: retour en herroepingsrecht",
        "https://europa.eu/youreurope/citizens/consumers/shopping/returns/index_nl.htm"}
     ]}
  end

  # A shop's card count: one card is singular, the rest plural.
  defp loose_cards(1), do: "1 losse kaart"
  defp loose_cards(count), do: "#{Format.number(count)} losse kaarten"

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
