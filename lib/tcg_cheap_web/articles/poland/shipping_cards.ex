defmodule TcgCheapWeb.Articles.Poland.ShippingCards do
  @moduledoc """
  Poland's "Koszt wysyłki kart Pokémon: jak go czytać" — what the Polish shops
  with stock charge for delivery, the delivery prices the shops abroad
  publish for Poland, and what a shop returns when a buyer sends an order back.

  The amounts and counts come on every render from
  `TcgCheapWeb.Article.Rows.where_to_buy/2` and
  `TcgCheapWeb.Article.Rows.delivery_abroad/2`, on one basis per amount. The
  page quotes no courier's price list: the fixed fact here is the consumer rule
  on what a shop returns when a buyer sends an order back, read at UOKiK on one
  day, with that date in the note.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Countries
  alias TcgCheapWeb.Article.{Layouts, Rows}
  alias TcgCheapWeb.{ArticleText, Format, Paths, ShopsText}

  @facts_checked_on ~D[2026-12-12]

  # The same two wordings the buying guide passes to the shared layout, so a
  # shop's blank delivery column reads the same on both pages.
  @delivery_text %{delivery_from: "od %{price}", delivery_unknown: "ceny dostawy nie znamy"}
  @shops_more "Pokaż pozostałe sklepy (%{count})"

  @description "Ile kosztuje wysyłka kart Pokémon i kiedy jest darmowa. Sprawdź, " <>
                 "co sklep oddaje z kosztów dostawy przy zwrocie."

  @impl true
  def topic, do: :shipping_cards

  @impl true
  def slug, do: "koszt-wysylki-kart-pokemon"

  @impl true
  def title(_data), do: "Koszt wysyłki kart Pokémon: jak go czytać"

  @impl true
  def description(nil), do: @description

  def description(%{delivery_from: %Decimal{} = price}) do
    "Polskie sklepy z towarem wysyłają od #{Format.price(price)}. Sprawdź próg darmowej " <>
      "dostawy i co sklep oddaje z niej przy zwrocie."
  end

  def description(_no_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    rows = Rows.where_to_buy(region, stock: :any)
    abroad = Rows.delivery_abroad(region)

    %{
      today: rows.today,
      domestic: rows.domestic,
      stocked: rows.stocked,
      shops: by_delivery(rows.shops),
      delivery_from: rows.delivery_from,
      free_from: rows.free_from,
      abroad_count: abroad.count,
      abroad_total: abroad.count + abroad.unpriced,
      abroad_cheapest: abroad.cheapest,
      abroad_shops: abroad.shops,
      products: abroad.products,
      shops_path: Paths.page_path(region, :shops),
      facts_checked_on: @facts_checked_on
    }
  end

  # The home page's cover: the first product people order from abroad.
  @impl true
  def cover(%{products: products}) do
    products
    |> Enum.find_value(fn row -> row.photo && row.photo.image end)
    |> case do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:chips, chips(data)},
      domestic_section(data),
      abroad_section(data),
      risk_section(),
      method_section(data)
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(%{domestic: 0} = data) do
    "Dziś nie ma tu żadnego polskiego sklepu, więc jego wysyłki nie znamy. " <>
      link_or_text("Strona sklepów", data.shops_path) <> " pokazuje, co jest."
  end

  defp lead(data) do
    "Cena produktu to nie cały rachunek: do zamówienia dochodzi wysyłka. Sprawdź " <>
      "kwotę i próg darmowej dostawy, zanim porównasz oferty; " <>
      link_or_text("strona sklepów", data.shops_path) <> " podaje oba."
  end

  # Only the figures we know: a chip with a missing amount would be a blank.
  defp chips(data) do
    [
      chip(
        "Wysyłka od",
        price_chip(data.delivery_from),
        "najniższa u polskich sklepów z towarem"
      ),
      chip(
        "Darmowa dostawa od",
        price_chip(data.free_from),
        "najniższy próg polskich sklepów z towarem"
      ),
      chip(
        "Polskie sklepy",
        if(data.domestic > 0,
          do: "#{Format.number(data.stocked)} z #{Format.number(data.domestic)}",
          else: nil
        ),
        "z towarem"
      ),
      chip(
        abroad_label(data.abroad_count),
        count_chip(data.abroad_count),
        "z podaną wysyłką do Polski"
      )
    ]
    |> Enum.reject(&is_nil/1)
  end

  defp chip(_label, nil, _caption), do: nil

  defp chip(label, value, caption),
    do: %{label: label, value: value, caption: caption, detail: nil}

  defp price_chip(nil), do: nil
  defp price_chip(%Decimal{} = price), do: Format.price(price)

  defp count_chip(0), do: nil
  defp count_chip(count), do: Format.number(count)

  # The chip's label agrees with the number of shops it heads.
  defp abroad_label(1), do: "Sklep z zagranicy"
  defp abroad_label(_count), do: "Sklepy z zagranicy"

  # The page's own order: the shop with the lowest published delivery first,
  # so the figure the chip leads with is on the first row. A shop without a
  # rate keeps its place at the end.
  defp by_delivery(shops) do
    {known, unknown} = Enum.split_with(shops, &(&1.delivery_from != nil))
    Enum.sort_by(known, & &1.delivery_from, &Decimal.lte?/2) ++ unknown
  end

  defp domestic_section(%{shops: []}), do: []

  defp domestic_section(%{shops: shops}) do
    [
      {:h2, "Polskie sklepy"},
      {:p, "Wysyłka i próg darmowej dostawy w polskich sklepach z towarem."},
      {:shops, Enum.map(shops, &shop_row/1), %{more: @shops_more}}
    ]
  end

  defp shop_row(shop) do
    %{
      key: shop.key,
      name: shop.name,
      url: shop.url,
      note: stock_note(shop, shop.free_from),
      delivery: Layouts.delivery_price(shop, @delivery_text),
      delivery_known?: shop.delivery_from != nil
    }
  end

  defp stock_note(shop, nil), do: in_stock(shop)

  defp stock_note(shop, %Decimal{} = free),
    do: in_stock(shop) <> " · darmowa dostawa od " <> Format.price(free)

  defp in_stock(%{in_stock: 0, cards_in_stock: cards}), do: Format.cards(cards) <> " na stanie"
  defp in_stock(%{in_stock: products, cards_in_stock: 0}), do: products(products) <> " na stanie"

  defp in_stock(%{in_stock: products, cards_in_stock: cards}),
    do: products(products) <> " i " <> Format.cards(cards) <> " na stanie"

  defp products(count),
    do:
      Format.number(count) <>
        " " <> ArticleText.plural(count, ["produkt", "produkty", "produktów"])

  defp abroad_section(%{abroad_total: 0}), do: []

  defp abroad_section(%{abroad_cheapest: nil} = data) do
    [
      {:h2, "Sklepy z zagranicy"},
      {:p,
       "Do Polski " <>
         abroad_verb(data.abroad_total) <>
         " " <>
         Format.number(data.abroad_total) <>
         " " <>
         abroad_shops(data.abroad_total) <>
         "; " <>
         abroad_possessive(data.abroad_total) <>
         " ceny wysyłki nie znamy."}
    ]
  end

  defp abroad_section(data) do
    [
      {:h2, "Sklepy z zagranicy"},
      {:p, abroad_basis(data)},
      {:shops, abroad_rows(data.abroad_shops), %{more: @shops_more}}
    ]
  end

  # The count names every shop abroad and the rows list every one whose
  # delivery the shop publishes, folded past the fifth like every shelf here.
  # Each row carries the delivery and the free threshold.
  defp abroad_basis(data) do
    "Do Polski " <>
      abroad_verb(data.abroad_total) <>
      " " <>
      Format.number(data.abroad_total) <>
      " " <>
      abroad_shops(data.abroad_total) <>
      "; niżej wszystkie znane ceny dostawy do Polski."
  end

  defp abroad_rows(shops) do
    Enum.map(shops, fn row ->
      %{
        key: row.key,
        name: row.name,
        url: row.url,
        note: abroad_note(row),
        delivery: Format.price(row.delivery)
      }
    end)
  end

  defp abroad_note(row) do
    [
      Countries.fetch!(row.country).shipped_from(),
      ShopsText.import_note(row.key),
      row.free_from && "darmowa od " <> Format.price(row.free_from)
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" · ")
  end

  # A counted noun and its verb take the form their number governs.
  defp abroad_shops(count),
    do:
      ArticleText.plural(count, [
        "sklep z zagranicy",
        "sklepy z zagranicy",
        "sklepów z zagranicy"
      ])

  defp abroad_verb(count), do: ArticleText.plural(count, ["wysyła", "wysyłają", "wysyła"])

  defp abroad_possessive(1), do: "jego"
  defp abroad_possessive(_count), do: "ich"

  defp risk_section do
    [
      {:h2, "Koszt zwrotu"},
      {:p,
       "Przy zwrocie w ciągu 14 dni sklep oddaje też koszty dostawy, ale tylko do " <>
         "wysokości najtańszej opcji przesyłki z oferty. Droższej dostawy nie " <>
         "odzyskasz w całości, a bezpośrednie koszty odesłania ponosisz sam, chyba " <>
         "że sklep zgodził się je pokryć albo nie poinformował cię o nich przed " <>
         "zakupem."}
    ]
  end

  defp method_section(data) do
    [
      {:h2, "Jak strona liczy wysyłkę"},
      {:steps, method_steps()},
      {:note,
       "Przepisy o kosztach zwrotu sprawdziliśmy " <>
         Format.date(data.facts_checked_on) <> " w UOKiK."},
      {:h2, "Źródła"},
      sources()
    ]
  end

  # The comparison the paragraph made, in the order the card page makes it.
  defp method_steps do
    [
      %{
        title: "Porównaj ofertę z trendem",
        text:
          "Strona karty porównuje najtańszą ofertę z ceną Cardmarket: u polskiego " <>
            "sklepu cena oferty jest bez dostawy, a u sklepu z zagranicy dostawa do " <>
            "Polski jest w cenie albo podana obok."
      },
      %{
        title: "Dolicz dostawę",
        text:
          "Trend na liście kart jest bez dostawy. Do oceny oferty strona karty " <>
            "dolicza dostawę do ceny Cardmarket, gdy kartę sprzedaje polski sklep; " <>
            "gdy sprzedają ją tylko sklepy z zagranicy, ocenia względem trendu bez " <>
            "dostawy."
      },
      %{
        title: "Odczytaj ocenę",
        text:
          "Dobra cena to co najmniej 5% poniżej ceny odniesienia i co najmniej 5% " <>
            "poniżej trendu Cardmarket bez dostawy; więcej niż 10% powyżej ceny " <>
            "odniesienia to drogo."
      }
    ]
  end

  defp sources do
    {:sources,
     [
       {"UOKiK: odstąpienie od umowy – koszty",
        "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/koszty/"},
       {"UOKiK: odstąpienie od umowy – terminy",
        "https://prawakonsumenta.uokik.gov.pl/prawo-odstapienia-od-umowy/terminy-odstapienie/"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
