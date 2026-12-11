defmodule TcgCheapWeb.Articles.Croatia.WhereToBuy do
  @moduledoc """
  Croatia's "Gdje kupiti Pokémon karte?": the shops the guide reads for the
  region, which of them publish a delivery price and a free-delivery
  threshold, where a shop offers pickup, and how cheap delivery from abroad
  starts.

  Everything comes from `TcgCheap.Sealed.ShopDirectory.directory/1` for the
  region's market, read at render time. A shop whose delivery price the guide
  does not know is named in a sentence instead of printed with a made-up
  figure: the data has no "free" or "unknown" price. The lead says what the
  read covers: sealed products in the domestic shops the guide follows, never
  that a shop is the only one in the country, and a delivery minimum is taken
  only over shops that have something in stock.

  The only hand-checked facts are two chain catalogues that carry no Pokémon
  cards; they are dated in the sentence and sourced separately from the shop
  data.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Value
  alias TcgCheap.Countries
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The chains were checked on their own pages, not read from the database.
  @facts_checked_on ~D[2026-12-11]

  @impl true
  def topic, do: :where_to_buy

  @impl true
  def slug, do: "gdje-kupiti-pokemon-karte"

  @impl true
  def title(_data), do: "Gdje kupiti Pokémon karte u Hrvatskoj?"

  @impl true
  def description(nil) do
    "Hrvatske trgovine koje šalju Pokémon karte: cijene dostave i pragovi besplatne " <>
      "dostave, osobno preuzimanje i trgovine iz inozemstva."
  end

  def description(%{domestic: []}), do: description(nil)

  def description(%{domestic: domestic}) do
    if Enum.any?(domestic, &(&1.in_stock > 0)) do
      "Zapečaćeni Pokémon proizvodi u hrvatskim trgovinama iz popisa: cijene dostave, " <>
        "osobno preuzimanje i trgovine iz inozemstva."
    else
      "Nijedna hrvatska trgovina iz popisa danas nema zapečaćenih Pokémon proizvoda na " <>
        "stanju. Cijene dostave, preuzimanje i trgovine iz inozemstva."
    end
  end

  @impl true
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page reads the shops today, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)

    %{
      today: directory.on,
      domestic: Enum.map(directory.shops, &domestic_row/1),
      foreign: foreign_rows(directory.abroad),
      pickup: pickup_rows(directory.shops),
      singles_abroad?: Value.guide(region.market).basis == :abroad,
      products_path: Paths.page_path(region, :products),
      cards_path: Paths.page_path(region, :cards),
      abroad_path: Paths.page_path(region, {:article, :buying_abroad}),
      facts_checked_on: @facts_checked_on
    }
  end

  # A domestic shop's delivery price and free-delivery threshold stay nil when
  # the shop does not publish one; the article names those shops instead of
  # printing a number it does not have.
  defp domestic_row(shop) do
    %{
      name: shop.name,
      shipping: shop.shipping_from,
      free: shop.free_shipping_from,
      pickup: Map.get(shop, :pickup_city),
      in_stock: shop.sealed.in_stock
    }
  end

  # Abroad, delivery is one map per shop and may be nil for a shop that is
  # only listed or whose currency rate is missing. The table shows the shops
  # with something in stock and a known delivery price, cheapest delivery
  # first: a shop with nothing to sell is not a place to buy today.
  defp foreign_rows(abroad) do
    abroad
    |> Enum.filter(&(&1.delivery != nil and &1.sealed.in_stock + &1.singles.in_stock > 0))
    |> Enum.map(fn shop ->
      %{
        name: shop.name,
        shipped_from: Countries.fetch!(shop.country).shipped_from(),
        shipping: shop.delivery.shipping_from
      }
    end)
    |> Enum.sort_by(& &1.shipping, Decimal)
  end

  defp pickup_rows(shops) do
    for shop <- shops, city = Map.get(shop, :pickup_city), do: %{name: shop.name, city: city}
  end

  @impl true
  def blocks(%{domestic: []}) do
    [
      {:lead, "Za Hrvatsku danas ne pratimo nijednu trgovinu koja šalje Pokémon karte."}
    ]
  end

  def blocks(data) do
    [
      {:lead, lead(data)},
      stock_note(data),
      {:h2, "Dostava iz hrvatskih trgovina"},
      {:p,
       "Tablica pokazuje cijenu dostave koju trgovina objavljuje za narudžbu u Hrvatsku, " <>
         "te iznos od kojeg je dostava besplatna."},
      delivery_block(data),
      unknown_delivery_sentence(data),
      {:h2, "Osobno preuzimanje"},
      {:p, pickup_sentence(data)},
      {:h2, "Trgovine iz inozemstva"},
      foreign_intro(data),
      foreign_block(data),
      foreign_note(data),
      {:h2, "Što podaci ne pokazuju"},
      {:p, "Podaci ne pokazuju je li proizvod na polici u fizičkoj trgovini."},
      {:p,
       "Sve proizvode koje trgovine danas imaju na stanju vidiš na " <>
         ArticleText.link("popisu proizvoda", data.products_path) <> "."},
      {:h2, "Müller i Tisak"},
      {:p,
       "Na dan #{Format.date(data.facts_checked_on)} u popisu kategorija Müllerova " <>
         "internetskog kataloga nema Pokémona, a pretraga web-mjesta Tisak za „pokemon” " <>
         "ne daje rezultata. To ne znači da karata nema na policama."},
      {:h2, "Izvori"},
      {:sources, sources()}
    ]
    |> Enum.reject(&(&1 in [nil, false]))
  end

  # The answer: what the read covers, which domestic shops have sealed stock
  # today, and the cheapest delivery among those shops only. No "samo": the
  # sentence is about the shops the guide follows, not about Croatia.
  defp lead(%{domestic: domestic} = data) do
    stocked = for shop <- domestic, shop.in_stock > 0, do: shop.name

    read_sentence(domestic) <>
      stock_sentence(stocked) <> singles_sentence(data) <> delivery_sentence(domestic, stocked)
  end

  # How wide the read is, so "these shops" is never read as "Croatia".
  defp read_sentence(domestic) do
    count = length(domestic)

    "Pratimo #{Format.number(count)} " <>
      ArticleText.plural(count, ["hrvatsku trgovinu", "hrvatske trgovine", "hrvatskih trgovina"]) <>
      ": čitamo cijene i uvjete dostave koje objavljuju."
  end

  defp stock_sentence([]),
    do: " Nijedna od njih danas nema zapečaćenih Pokémon proizvoda na stanju."

  defp stock_sentence(stocked) do
    count = length(stocked)

    count_phrase =
      if count == 1,
        do: "ima na stanju 1 trgovina: ",
        else:
          "imaju na stanju #{Format.number(count)} " <>
            ArticleText.plural(count, ["trgovina", "trgovine", "trgovina"]) <> ": "

    " Zapečaćene Pokémon proizvode (boostere, ETB-ove, kutije) danas " <>
      count_phrase <> name_list(stocked) <> "."
  end

  defp singles_sentence(%{singles_abroad?: true, cards_path: path}),
    do:
      " Ponude pojedinačnih karata dolaze iz trgovina iz inozemstva; " <>
        ArticleText.link("popis karata", path) <> " prikazuje Cardmarketov trend."

  defp singles_sentence(_no_foreign_singles), do: ""

  defp delivery_sentence(domestic, stocked) do
    stocked = MapSet.new(stocked)

    domestic
    |> Enum.filter(&MapSet.member?(stocked, &1.name))
    |> Enum.min_by(&(&1.shipping || Decimal.new(9999)), Decimal, fn -> nil end)
    |> case do
      %{shipping: %Decimal{} = shipping, name: name} = cheapest ->
        " Među trgovinama koje imaju proizvode na stanju, najnižu dostavu ima #{name}: " <>
          "#{Format.price(shipping)}." <> free_sentence(cheapest)

      _no_delivery ->
        ""
    end
  end

  # A shop without an offer today is still in the table for its delivery
  # terms; say so once, so the list does not read as "these shops have it".
  defp stock_note(%{domestic: domestic}) do
    stocked? = Enum.any?(domestic, &(&1.in_stock > 0))
    missing? = Enum.any?(domestic, &(&1.in_stock == 0))

    stocked? && missing? &&
      {:p, "Ostale trgovine iz popisa danas nemaju zapečaćenih proizvoda na stanju."}
  end

  defp free_sentence(%{free: %Decimal{} = free}),
    do: " Dostava je besplatna od #{Format.price(free)}."

  defp free_sentence(_no_threshold), do: ""

  defp delivery_block(%{domestic: domestic}) do
    rows =
      for shop <- domestic, shop.shipping != nil do
        [shop.name, Format.price(shop.shipping), free_cell(shop.free)]
      end

    rows != [] && {:table, ["Trgovina", "Dostava od", "Besplatno od"], rows}
  end

  defp free_cell(%Decimal{} = free), do: Format.price(free)
  defp free_cell(_no_threshold), do: "nije poznato"

  defp unknown_delivery_sentence(%{domestic: domestic}) do
    unknown = for shop <- domestic, shop.shipping == nil, do: shop.name

    unknown != [] &&
      {:p,
       "Cijenu dostave ne objavljuju #{name_list(unknown)}; njihova se dostava vidi tek " <>
         "u košarici."}
  end

  defp pickup_sentence(%{pickup: []}),
    do: "Nijedna trgovina u popisu ne navodi osobno preuzimanje."

  defp pickup_sentence(%{pickup: pickup}) do
    places = name_list(Enum.map(pickup, &"#{&1.name} (#{&1.city})"))

    "Osobno preuzimanje nude #{places}."
  end

  defp foreign_intro(%{foreign: []}) do
    {:p, "Danas nijedna trgovina iz inozemstva nema proizvoda na stanju."}
  end

  defp foreign_intro(_foreign) do
    {:p,
     "Ako proizvod nije u hrvatskoj trgovini, ostaje narudžba iz inozemstva. Tablica " <>
       "pokazuje trgovine koje danas imaju proizvode na stanju, cijenu dostave u " <>
       "Hrvatsku, od najniže, i odakle šalju. U cijeni proizvoda iz inozemstva dostava je " <>
       "uračunata; cijena pojedinačne karte iz inozemstva je bez dostave, a dostava stoji " <>
       "uz ponudu."}
  end

  defp foreign_block(%{foreign: []}), do: false

  # A delivery charge, not a delivered price: the header carries the fee, the
  # first cell names the shop and where it sends from, and the narrow last cell
  # holds only the fee, so a phone shows both.
  defp foreign_block(%{foreign: foreign}) do
    {:table, ["Trgovina", "Dostava od"],
     Enum.map(foreign, fn shop ->
       ["#{shop.name}, #{shop.shipped_from}", Format.price(shop.shipping)]
     end)}
  end

  defp foreign_note(%{abroad_path: path}) when is_binary(path) do
    {:p,
     "Za pošiljke izvan Europske unije vrijede carinska pravila: " <>
       ArticleText.link("kupnja iz inozemstva i carina", path) <> "."}
  end

  defp foreign_note(_no_article), do: false

  defp name_list([]), do: ""
  defp name_list([one]), do: one

  defp name_list(names),
    do: Enum.join(Enum.drop(names, -1), ", ") <> " i " <> List.last(names)

  defp sources do
    [
      {"Müller: sitemap kategorija i brendova bez Pokémona",
       "https://www.mueller.hr/sitemaps/category-sitemap-1"},
      {"Tisak: pretraga „pokemon” bez rezultata", "https://www.tisak.hr/?s=pokemon"}
    ]
  end
end
