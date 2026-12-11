defmodule TcgCheapWeb.Articles.Hungary.CardValue do
  @moduledoc """
  Hungary's "Mennyit ér a Pokémon kártyád?": what the guide's card prices
  say today, how a card is identified and graded, and when PSA grading costs
  more than it returns.

  The prices, the spread and the graded counts are today's, from
  `TcgCheap.Cards.Value.guide/1`, `TcgCheap.Cards.Priciest.market/1` and
  `TcgCheap.Cards.Graded.graded/1` for the region's market. In Hungary those
  reads price English cards at the shops abroad that sell there, which the
  article says, and the hand-checked Cardmarket and PSA facts carry their own
  day in a note.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.{Graded, Priciest, Value}
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-11]

  # The PSA Standard fee and the ECB rate its forint figure is converted at:
  # the fee is a fact, the amount below is computed from the two.
  @psa_standard_usd "59.99"
  @usd_huf "338.67"

  @impl true
  def topic, do: :card_value

  @impl true
  def slug, do: "mennyit-er-a-pokemon-kartyad"

  @impl true
  def title(_data), do: "Mennyit ér a Pokémon kártyád?"

  @impl true
  def description(nil) do
    "A kártyád annyit ér, amennyit ma egy vevő adna érte. Így azonosítsd a " <>
      "lapot, mérd fel az állapotát, és tudd meg, mikor éri meg a gradelés."
  end

  def description(%{spread: spread} = data) when is_map(spread) do
    "A kártyád annyit ér, amennyit ma adnak érte: a tipikus angol lap " <>
      Format.price(spread.median) <>
      " (" <> short_basis(data.basis) <> "), a legdrágább " <> Format.price(spread.max) <> "."
  end

  def description(_no_spread) do
    "A kártyád annyit ér, amennyit ma egy vevő adna érte. Így azonosítsd a " <>
      "lapot, mérd fel az állapotát, és tudd meg, mikor éri meg a gradelés."
  end

  @impl true
  def updated_on(%{today: nil}), do: @facts_checked_on
  def updated_on(%{today: today}), do: today

  # The sitemap reads no data; the page prices today's cards, so it changes daily.
  def updated_on(_no_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    guide = Value.guide(region.market)
    priciest = Priciest.market(region.market, limit: 3)
    graded = Graded.graded(region.market)
    directory = ShopDirectory.directory(region.market)

    abroad_singles =
      directory.abroad
      |> Enum.filter(&(&1.singles.in_stock > 0))
      |> Enum.sort_by(& &1.singles.in_stock, :desc)
      |> Enum.map(& &1.name)

    %{
      today: guide.spread && guide.spread.on,
      spread: guide.spread,
      basis: guide.basis,
      priciest: priciest.cards,
      shop_count: priciest.shop_count,
      abroad_singles: abroad_singles,
      graded: graded.graded,
      raw: graded.raw,
      cards_path: Paths.page_path(region, :cards),
      customs_path: Paths.page_path(region, {:article, :buying_abroad}),
      facts_checked_on: @facts_checked_on
    }
  end

  @impl true
  def blocks(data) do
    [{:lead, lead(data)}] ++
      identity_section() ++
      condition_section() ++
      spread_section(data) ++
      trend_section(data) ++
      hungary_section(data) ++
      grading_section(data) ++
      [
        {:note, facts_note(data)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp lead(%{spread: nil}) do
    "A kártyád annyit ér, amennyit ma egy vevő adna érte. Ehhez ma nincs " <>
      "bolti ár a követett kínálatban: a Cardmarket Price Trendje és a magyar " <>
      "katalógus marad fogódzóként."
  end

  defp lead(%{spread: spread} = data) do
    place(data.basis) <>
      " a " <>
      Format.number(spread.count) <>
      " angol kártya fele " <>
      Format.price(spread.median) <>
      " vagy annál olcsóbb, a legdrágább " <>
      Format.price(spread.max) <>
      ", és csak " <>
      Format.number(spread.over_count) <>
      " lap drágább " <>
      Format.whole_price(spread.over) <>
      "-nál. Az ár a bolt mai ajánlata, nem katalógusérték."
  end

  defp identity_section do
    [
      {:h2, "Először azonosítsd a lapot"},
      {:p,
       "A Pokémon neve önmagában kevés. A KaijuBolt útmutatója szerint a szettet, " <>
         "a gyűjtői sorszámot, a nyelvet és a változatot együtt kell megnézni, " <>
         "mert ugyanaz a Pokémon több szettben és több változatban is megjelent."},
      {:p,
       "A nyelv külön piacot jelent: az angol, a japán és az egyszerűsített kínai " <>
         "kiadás ára eltérhet, ezért mindig ugyanabban a nyelvben hasonlíts."}
    ]
  end

  defp condition_section do
    [
      {:h2, "Az állapot dönt"},
      {:p,
       "A Cardmarket hét fokozatot használ: Mint, Near Mint, Excellent, Good, " <>
         "Light Played, Played, Poor. A saját súgója szerint a besorolás nem " <>
         "egzakt tudomány: ugyanaz a lap lehet az egyik szerint Near Mint, a " <>
         "másik szerint Excellent."},
      {:p,
       "A KaijuBolt útmutatója szerint a felület karcai, a sarkak fehéredése, a szélek " <>
         "kopása, a gyűrődés és a gyenge központosítás mind rontják az állapotot. " <>
         "Erős, semleges fényben nézd meg a lapot, és a fotót nézd, ne a hirdetés " <>
         "szövegét."}
    ]
  end

  defp spread_section(%{spread: nil}), do: []

  defp spread_section(%{spread: spread} = data) do
    [
      {:h2, "A legtöbb kártya keveset ér"},
      {:p,
       place(data.basis) <>
         " ma " <>
         Format.number(spread.count) <>
         " angol kártya van. Közülük " <>
         Format.number(under_200(spread.bins)) <>
         " darab 200 Ft alatt van, tíz közül kilenc " <>
         Format.price(spread.ninetieth) <>
         " vagy annál olcsóbb, és csak " <>
         Format.number(spread.over_count) <>
         " lap drágább " <>
         Format.whole_price(spread.over) <>
         "-nál."},
      {:table, ["Ár", "Hány lap"], price_rows(spread.bins)}
    ]
  end

  defp trend_section(%{priciest: []}), do: []

  defp trend_section(data) do
    [
      {:h2, "A trend és a bolti ár nem ugyanaz"},
      {:p, trend_intro(data.priciest)},
      {:p,
       "A KaijuBolt szerint a hirdetési ár nem piaci érték: attól, hogy valaki " <>
         "100 000 forintért kínál egy lapot, még nem biztos, hogy meg is veszik " <>
         "ennyiért. Értékbecsléshez a tényleges eladásokat nézd, ne az aktív " <>
         "ajánlatokat."},
      {:p,
       "A nyers és a gradelt kártya két külön piac: egy PSA 10-es példány árából " <>
         "nem lehet a gradeletlen (nyers) lap értékére következtetni."}
    ]
  end

  defp hungary_section(data) do
    [
      {:h2, "A magyar kínálat"},
      {:p, hungary_intro(data)},
      {:p,
       "A saját " <>
         ArticleText.link("kártyakatalógusunkban", data.cards_path) <>
         " is megnézheted a szetteket és a lapokat."}
    ] ++ import_note(data)
  end

  # The foreign shops' prices are item prices; a parcel's delivery, and the
  # import charges outside the EU, come on top (see the buying-abroad article).
  defp import_note(%{basis: :abroad, customs_path: path}) do
    [
      {:p,
       "A külföldi boltból rendelt lapra a szállítás jön rá, az EU-n kívüliről pedig " <>
         "behozatali vám és kezelési díj is; erről a " <>
         link_if(path, "külföldi rendelésről szóló cikkünk") <> " szól."}
    ]
  end

  defp import_note(_data), do: []

  defp grading_section(data) do
    [
      {:h2, "Gradelés: mikor éri meg"},
      {:p,
       "A PSA 2026. szeptember 9-i közleménye szerint a Standard szint szeptember " <>
         "14-től 59,99 dollár kártyánként, 90–100 munkanapos átfutással, legfeljebb " <>
         "1 000 dollár biztosított értékig. A 2026. december 10-i jegybanki árfolyamon " <>
         "ez " <>
         Format.price(standard_fee()) <>
         " szállítás nélkül. A fenti adatok a PSA-oldal 2026. november 22-i archív " <>
         "változatából valók."},
      {:p, "A PSA 2026. szeptember 15-től az EU-n belül, Frankfurtban is gradel."},
      {:p, graded_text(data)},
      {:p,
       "A KaijuBolt szerint akkor van értelme a gradelésnek, ha a lap nyers " <>
         "állapotban is jelentős értékű, jó esély van magas osztályzatra, és van " <>
         "kereslet a gradelt példányra. Ha a lap értéke a gradelés költsége alatt " <>
         "van, nem éri meg."}
    ]
  end

  defp place(:shops), do: "A követett magyar boltokban (szállítás nélkül)"
  defp place(_abroad), do: "A követett külföldi boltokban (szállítás nélkül)"

  defp short_basis(:shops), do: "magyar boltok, szállítás nélkül"
  defp short_basis(_abroad), do: "külföldi boltok, szállítás nélkül"

  defp standard_fee do
    @psa_standard_usd
    |> Decimal.new()
    |> Decimal.mult(Decimal.new(@usd_huf))
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp trend_intro(rows) do
    examples = rows |> Enum.map(&trend_example/1) |> Enum.reject(&is_nil/1)

    base =
      "A Cardmarket Price Trend egy referencia, a bolti ár pedig az, amiért a " <>
        "bolt ma kínálja a lapot."

    case examples do
      [] -> base
      parts -> base <> " " <> Enum.join(parts, "; ") <> "."
    end
  end

  defp trend_example(%{cardmarket: nil}), do: nil

  defp trend_example(%{price: price, cardmarket: trend} = row) do
    label(row) <>
      ": " <> Format.price(trend) <> " a trend, " <> Format.price(price) <> " a bolti ár"
  end

  defp label(row), do: row.card.name <> " (" <> row.set.name <> ")"

  defp hungary_intro(%{basis: :shops}),
    do: "A fenti árak a követett magyar boltok kínálatából jönnek."

  defp hungary_intro(%{basis: :abroad, priciest: [], abroad_singles: names}) do
    "A guide a magyar boltoknál lezárt termékeket követ, single kártyát nem, és ma " <>
      "a külföldi boltokban sincs elérhető lap" <>
      names_suffix(names) <> ", ezért bolti árat nem tudunk mutatni."
  end

  defp hungary_intro(%{basis: :abroad, abroad_singles: names}) do
    "A guide a magyar boltoknál lezárt termékeket követ, single kártyát nem, ezért " <>
      "a fenti árak külföldi boltokból jönnek, szállítás nélkül" <>
      names_suffix(names) <> "."
  end

  defp hungary_intro(_data) do
    "A követett boltokban ma nincs eladó single kártya, ezért a cikk nem tud " <>
      "bolti árat mutatni."
  end

  defp names_suffix([]), do: ""
  defp names_suffix(names), do: " (" <> Enum.join(names, ", ") <> ")"

  defp graded_text(%{graded: 0, raw: raw}) do
    "A követett boltokban ma nincs gradelt lap: " <>
      Format.number(raw) <> " nyers kártyát kínálnak, gradelt egyet sem."
  end

  defp graded_text(%{graded: graded, raw: raw}) do
    "A követett boltokban ma " <>
      Format.number(graded) <> " gradelt és " <> Format.number(raw) <> " nyers kártyát kínálnak."
  end

  defp under_200(bins) do
    bins
    |> Enum.filter(&(&1.to && Decimal.lte?(&1.to, 200)))
    |> Enum.map(& &1.count)
    |> Enum.sum()
  end

  defp price_rows(bins) do
    {head, tail} = Enum.split_while(bins, &Decimal.lt?(&1.from, 5000))

    rows =
      Enum.map(head, fn bin ->
        [range_label(bin), Format.number(bin.count)]
      end)

    tail_count = tail |> Enum.map(& &1.count) |> Enum.sum()

    rows ++ [[Format.whole_price(5000) <> "-tól", Format.number(tail_count)]]
  end

  defp range_label(%{from: from, to: nil}), do: Format.band_price(from) <> " felett"
  defp range_label(%{from: from, to: to}), do: Format.band_range(from, to)

  defp facts_note(data) do
    "A Cardmarket-, KaijuBolt- és PSA-adatok ellenőrzése: " <>
      Format.date(data.facts_checked_on) <>
      " A dollár-átváltás a 2026. december 10-i EKB-árfolyamon (1 dollár = 338,67 forint) készült."
  end

  defp sources do
    [
      {"KaijuBolt: mennyit ér egy Pokémon kártya?",
       "https://www.kaijubolt.hu/mennyit-er-egy-pokemon-kartya"},
      {"Cardmarket: kártyaállapot", "https://help.cardmarket.com/en/CardCondition"},
      {"PSA: Standard szint és európai gradelés (archivált oldal)",
       "https://web.archive.org/web/20261122093916/https://www.psacard.com/articles/articleview/15763"},
      {"EKB-árfolyam, 2026. december 10.",
       "https://api.frankfurter.app/2026-12-10?from=USD&to=HUF"}
    ]
  end
end
