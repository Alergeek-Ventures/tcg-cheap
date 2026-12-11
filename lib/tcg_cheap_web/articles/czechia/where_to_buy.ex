defmodule TcgCheapWeb.Articles.Czechia.WhereToBuy do
  @moduledoc """
  Czechia's "Kde koupit Pokémon karty?": the shops the guide reads for the
  Czech market, which of them have Pokémon products in stock today, what they
  charge for delivery, and where single cards come from.

  Every number is today's, from the guide's own reads for the region's market:
  `TcgCheap.Sealed.BoosterGuide.guide/1` (the cheapest booster),
  `TcgCheap.Sealed.ShopDirectory.directory/1` (the shops at home and abroad,
  their delivery and their in-stock offers) and `TcgCheap.Cards.Value.guide/1`
  (whether the market's own shops sell singles). Nothing comes from a shop's
  marketing page or a price list.

  The one hand-checked fact, the counterfeit warning, is a shop's own guide; it
  is attributed to the shop and dated.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Value
  alias TcgCheap.Sealed.{BoosterGuide, ShopDirectory, Shops}
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The counterfeit guide was opened and read on this day; the advice in it does
  # not change with today's prices.
  @facts_checked_on ~D[2026-12-11]

  @shop_rows 10
  @abroad_rows 3

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "kde-koupit-pokemon-karty"

  @impl true
  def title(_data), do: "Kde koupit Pokémon karty v Česku?"

  @impl true
  def description(nil) do
    "Kde koupit Pokémon karty v Česku: české a zahraniční obchody, ceny boosterů, " <>
      "doprava, kusové karty a padělky."
  end

  def description(%{cheapest: %{product: product, verdict: %{cheapest: cheapest}}}) do
    "Nejlevnější booster, #{product.name}, stojí dnes #{Format.price(cheapest.price)} " <>
      "v obchodě #{Shops.name(cheapest.shop)}. Kde karty koupit, doprava a kusové karty."
  end

  def description(_no_offers) do
    "Kde koupit Pokémon karty v Česku: české a zahraniční obchody, ceny boosterů, " <>
      "doprava, kusové karty a padělky."
  end

  @impl true
  def updated_on(%{today: today}), do: today
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    page = BoosterGuide.guide(region.market)
    directory = ShopDirectory.directory(region.market)
    value = Value.guide(region.market)

    shops = Enum.filter(directory.shops, &(&1.sealed.in_stock > 0))
    singles = Enum.filter(directory.shops, &(&1.singles.in_stock > 0))

    %{
      today: page.today,
      cheapest: page.cheapest,
      domestic: length(directory.shops),
      stocked: length(shops),
      largest: largest(shops),
      abroad: length(directory.abroad),
      abroad_cheapest: cheapest_abroad(directory.abroad),
      unpriced_abroad: Enum.count(directory.abroad, &is_nil(&1.delivery)),
      delivery_from: min_price(directory.shops, & &1.shipping_from),
      free_from: min_price(directory.shops, & &1.free_shipping_from),
      shops: shop_rows(shops),
      singles_count: length(singles),
      singles_basis: value.basis,
      singles_names: Enum.map(singles, & &1.name),
      products_path: Paths.page_path(region, :products),
      cards_path: Paths.page_path(region, :cards),
      card_value_path: TcgCheapWeb.Article.path(region, :card_value),
      facts_checked_on: @facts_checked_on
    }
  end

  defp min_price(shops, field) do
    shops
    |> Enum.map(field)
    |> Enum.reject(&is_nil/1)
    |> Enum.min(Decimal, fn -> nil end)
  end

  # The shops with the most of their offers in stock, the guide's own count:
  # it says what the shop has, not what the guide can price.
  defp shop_rows(shops) do
    shops
    |> Enum.sort_by(&{-&1.sealed.in_stock, &1.name})
    |> Enum.take(@shop_rows)
    |> Enum.map(fn shop ->
      %{
        name: shop.name,
        delivery: shop.shipping_from,
        free_from: shop.free_shipping_from
      }
    end)
  end

  defp largest(shops) do
    shops
    |> Enum.sort_by(&{-&1.sealed.in_stock, &1.name})
    |> Enum.take(2)
    |> Enum.map(& &1.name)
  end

  # The cheapest deliveries the shops abroad publish for Czechia. A shop whose
  # delivery price the guide does not know is listed, not priced.
  defp cheapest_abroad(abroad) do
    abroad
    |> Enum.filter(&(&1.delivery && &1.delivery.shipping_from))
    |> Enum.sort_by(& &1.delivery.shipping_from, Decimal)
    |> Enum.take(@abroad_rows)
    |> Enum.map(&{&1.name, &1.delivery.shipping_from})
  end

  @impl true
  def blocks(data) do
    [{:lead, lead(data)}] ++
      shops_section(data) ++
      singles_section(data) ++
      abroad_section(data) ++
      [
        {:h2, "Padělky"},
        {:p,
         "Padělané boostery se podle obchodu Bubuobchod prodávají hlavně ve " <>
           "večerkách a vietnamských prodejnách a většinou nejsou v angličtině. " <>
           "Jazyk ale sám o padělku nerozhoduje: podle stejného návodu může být " <>
           "originální i booster v jiném jazyce. Originální booster se podle něj " <>
           "nesežene pod 50 Kč, nemá na okrajích zoubky a grafiku má přesně uprostřed."},
        {:note,
         "Tvrzení o padělcích pochází z návodu obchodu Bubuobchod, ověřeného " <>
           Format.date(data.facts_checked_on) <> "."},
        {:h2, "Zdroje"},
        {:sources,
         [
           {"Bubuobchod: jak poznat falešné Pokémon produkty",
            "https://www.bubuobchod.cz/jak-poznat-falesne-pokemon-produkty"}
         ]}
      ]
  end

  defp lead(%{cheapest: nil} = data) do
    "V našich datech dnes nemá žádný z #{Format.number(data.domestic)} českých obchodů " <>
      "anglický booster skladem. Ceny se obnovují každý den."
  end

  defp lead(%{cheapest: %{product: product, verdict: verdict}} = data) do
    "Pokémon produkty skladem #{count_verb(data.stocked)} dnes v našich datech " <>
      "#{Format.number(data.stocked)} z #{Format.number(data.domestic)} českých obchodů." <>
      largest_sentence(data) <>
      singles_lead(data) <>
      " Nejlevnější booster, #{product.name}, stojí " <>
      "#{Format.price(verdict.cheapest.price)} v obchodě " <>
      "#{Shops.name(verdict.cheapest.shop)}."
  end

  # 2–4 take the plural verb, 1 and 5+ the singular.
  defp count_verb(count) when count in 2..4, do: "mají"
  defp count_verb(_count), do: "má"

  defp largest_sentence(%{largest: [one]}), do: " Nejvíc nabídek má #{one}."

  defp largest_sentence(%{largest: [first, second]}),
    do: " Nejvíc nabídek mají #{first} a #{second}."

  defp largest_sentence(_none), do: ""

  defp singles_lead(%{singles_count: 0}), do: " Kusové karty nemá skladem žádný z nich."

  defp singles_lead(%{singles_count: 1}), do: " Kusové karty má skladem jeden český obchod."

  defp singles_lead(%{singles_count: count}),
    do: " Kusové karty #{count_verb(count)} skladem #{Format.number(count)} z nich."

  defp shops_section(%{shops: []}) do
    [
      {:h2, "České obchody"},
      {:p, "Dnes nemá v našich datech skladem žádný český obchod."}
    ]
  end

  defp shops_section(data) do
    [
      {:h2, "České obchody se skladem"},
      {:p, "Tabulka ukazuje deset českých obchodů, které mají skladem nejvíc nabídek."},
      {:table, ["Obchod", "Doprava od", "Zdarma od"], rows(data)},
      {:p,
       "Pomlčka znamená, že ten údaj nemáme." <>
         delivery_sentence(data) <> products_link(data)},
      {:p, chains_sentence()}
    ]
  end

  defp rows(data) do
    Enum.map(data.shops, fn shop ->
      [
        shop.name,
        price_or_dash(shop.delivery),
        price_or_dash(shop.free_from)
      ]
    end)
  end

  defp singles_section(%{singles_count: 0, singles_basis: :cardmarket} = data) do
    [
      {:h2, "Kusové karty"},
      {:p,
       "Kusové karty nemá skladem žádný český obchod, takže na stránce karty vidíš " <>
         "jen trend Cardmarketu v korunách, ne nabídku obchodu." <> cards_link(data)}
    ]
  end

  defp singles_section(%{singles_count: 0} = data) do
    [
      {:h2, "Kusové karty"},
      {:p,
       "Kusové karty nemá skladem žádný český obchod. Na stránce karty proto vidíš " <>
         "cenu zahraničního obchodu bez dopravy a vedle ní jeho dopravu." <>
         cards_link(data)}
    ]
  end

  defp singles_section(%{singles_count: 1, singles_names: [name]} = data) do
    [
      {:h2, "Kusové karty"},
      {:p,
       "Kusové karty má skladem jediný obchod, #{name}. Na stránce karty vidíš jeho " <>
         "cenu, hodnocení a vedle ní cenu Cardmarketu s dopravou; když kartu nemá nikdo, " <>
         "zůstane jen trend Cardmarketu v korunách." <>
         cards_link(data) <> value_link(data)}
    ]
  end

  defp singles_section(%{singles_count: count, singles_names: names} = data) do
    [
      {:h2, "Kusové karty"},
      {:p,
       "Kusové karty #{count_verb(count)} skladem #{Format.shops(count)} " <>
         "(#{Enum.join(names, ", ")}). Na stránce karty vidíš cenu obchodu skladem, " <>
         "hodnocení a vedle ní cenu Cardmarketu s dopravou; když kartu nemá nikdo, " <>
         "zůstane jen trend Cardmarketu v korunách." <>
         cards_link(data) <> value_link(data)}
    ]
  end

  defp cards_link(%{cards_path: nil}), do: ""

  defp cards_link(%{cards_path: path}) do
    " Všechny karty najdeš " <> ArticleText.link("v seznamu karet", path) <> "."
  end

  defp value_link(%{card_value_path: nil}), do: ""

  defp value_link(%{card_value_path: path}),
    do:
      " Jak cenu karty zjistit, " <>
        ArticleText.link("popisujeme v samostatném článku", path) <> "."

  defp products_link(%{products_path: nil}), do: ""

  defp products_link(%{products_path: path}),
    do:
      " Ceny všech produktů a jejich sklad najdeš " <>
        ArticleText.link("v seznamu produktů", path) <> "."

  defp abroad_section(%{abroad: 0}), do: []

  defp abroad_section(data) do
    [
      {:h2, "Zahraniční obchody"},
      {:p,
       "Do Česka posílají i zahraniční obchody; v našich datech jich je " <>
         "#{Format.number(data.abroad)}. Ceny produktů od nich počítáme i s dopravou " <>
         "do Česka, u karty vidíš cenu obchodu a dopravu vedle ní." <>
         abroad_delivery(data.abroad_cheapest) <> unpriced(data)}
    ]
  end

  defp abroad_delivery([]), do: ""

  defp abroad_delivery(rows) do
    " Nejlevnější doprava do Česka je u obchodů " <>
      (rows
       |> Enum.map(fn {name, price} -> "#{name} (#{Format.price(price)})" end)
       |> join_cs()) <> "."
  end

  defp join_cs([one]), do: one

  defp join_cs(items) do
    {init, [last]} = Enum.split(items, -1)
    Enum.join(init, ", ") <> " a " <> last
  end

  defp unpriced(%{unpriced_abroad: 0}), do: ""

  defp unpriced(%{unpriced_abroad: count}),
    do: " U #{Format.number(count)} z nich cenu dopravy neznáme, proto jejich ceny nepočítáme."

  defp delivery_sentence(%{delivery_from: nil}), do: ""

  defp delivery_sentence(%{delivery_from: delivery} = data) do
    " Nejnižší doprava ze všech českých obchodů je " <>
      Format.price(delivery) <> "." <> free_sentence(data)
  end

  defp free_sentence(%{free_from: nil}), do: ""

  defp free_sentence(%{free_from: free}),
    do: " Nejnižší zveřejněný práh dopravy zdarma je " <> Format.price(free) <> "."

  # The readers also ask about chains; Lidl and Alza are not among the shops
  # the guide reads, while a shop with a pickup store shows its city on the
  # product page's offer row.
  defp chains_sentence do
    "Řetězce jako Lidl nebo Alza nesledujeme. U obchodů s osobním odběrem " <>
      "ukazuje stránka produktu město."
  end

  defp price_or_dash(nil), do: "—"
  defp price_or_dash(%Decimal{} = price), do: Format.price(price)
end
