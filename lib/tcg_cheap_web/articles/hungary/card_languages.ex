defmodule TcgCheapWeb.Articles.Hungary.CardLanguages do
  @moduledoc """
  Hungary's "Angol vagy japán Pokémon kártya?": which edition to buy for play
  and which for collecting, with one English and one Japanese booster side by
  side at today's price.

  The pair is `TcgCheapWeb.Article.Rows.edition_pair/1`: the cheapest booster
  of each edition the market prices, in stock with a stored photo first, a
  photo out of stock next, a name alone last. Each tile names its edition, its
  shop and the price's basis; a booster no shop offers says so where the price
  is. The page draws the pair only when both carry a photo.

  The tournament rule is one organiser's written rule, checked by hand on
  @facts_checked_on and linked in "Források"; that the Japanese edition is an
  official product, not a counterfeit, is linked there too.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  # The tournament rule and the Japanese edition's status were checked by hand,
  # not read from the database; the page dates them separately.
  @facts_checked_on ~D[2026-12-11]

  @description "Angol kártya játékra, japán gyűjtésre: mindkettő eredeti kiadás. " <>
                 "Megnézzük, mit árazunk, és mit kér a magyar versenykiírás."

  @impl true
  def topic, do: :card_languages

  @impl true
  def slug, do: "angol-vagy-japan-pokemon-kartya"

  @impl true
  def title(_data), do: "Angol vagy japán Pokémon kártya?"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    %{
      today: Date.utc_today(),
      pair: Rows.edition_pair(region),
      fakes_path: Paths.page_path(region, {:article, :fakes}),
      facts_checked_on: @facts_checked_on
    }
  end

  # The Japanese pack first: the English booster is what the where-to-buy page
  # beside this one shows, and this page's point is that the Japanese edition is
  # a separate product.
  @impl true
  def cover(%{pair: pair}) do
    case Enum.find_value([pair[:ja], pair[:en]], &(&1 && &1.image)) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  def cover(_no_data), do: nil

  @impl true
  def blocks(data) do
    [{:lead, lead()}] ++
      pair_section(data.pair) ++
      choice_section() ++
      myth_section(data.fakes_path) ++
      [
        {:note, facts_note(data.facts_checked_on)},
        {:h2, "Források"},
        {:sources, sources()}
      ]
  end

  defp lead do
    "Játékra az angol kiadás a biztos: a magyar versenykiírás csak hivatalos, angol " <>
      "kártyát enged. A japán kiadás ugyanolyan eredeti, de külön termék: saját " <>
      "sorszám, ritkaságjel és szettnév."
  end

  defp pair_section(pair) do
    rows = [pair[:en], pair[:ja]] |> Enum.reject(&is_nil/1)

    if rows == [] do
      [
        {:h2, "Angol és japán booster egymás mellett"},
        {:p, "A katalógusban ma nincs booster egyik kiadásból sem."}
      ]
    else
      [
        {:h2, "Angol és japán booster egymás mellett"},
        {:p,
         "A legolcsóbb angol és a legolcsóbb japán booster a mai készletből, a kisebb " <>
           "csomagok (például Fun Pack) nélkül."}
      ] ++ pair_tiles(rows)
    end
  end

  # Two boosters, one of each edition, from the catalogue itself: the picture
  # the product really carries, its name, its edition and today's price on the
  # row's basis. Without a picture for either, one line names them instead of
  # tiles that would all fall back to the same placeholder.
  defp pair_tiles(rows) do
    if Enum.any?(rows, &is_nil(&1.image)) do
      [{:p, "A képeket nem tároljuk, ezért a neveket adjuk meg: " <> pair_names(rows) <> "."}]
    else
      [{:products, Enum.map(rows, &pair_tile/1)}]
    end
  end

  defp pair_names(rows) do
    Enum.map_join(rows, "; ", &(&1.name <> " (" <> edition_label(&1.edition) <> ")"))
  end

  defp pair_tile(row) do
    %{
      image: row.image,
      placeholder: row.placeholder,
      kind: :booster,
      name: row.name,
      price: pair_price(row),
      note: pair_note(row),
      path: row.path
    }
  end

  defp pair_price(%{price: nil}), do: "nincs bolti ajánlat"
  defp pair_price(%{price: price}), do: Format.price(price)

  # The tile's second line carries the edition and, when a shop sells it, that
  # shop's price basis; a booster no shop offers says so where the price is.
  defp pair_note(%{price: nil} = row), do: edition_label(row.edition)

  defp pair_note(row) do
    note = edition_label(row.edition) <> " · " <> Shops.name(row.shop) <> pair_basis(row.basis)

    if row.stocked, do: note, else: note <> " · átmenetileg nem kapható"
  end

  defp pair_basis(:abroad), do: " · szállítással"
  defp pair_basis(_domestic), do: " · szállítási díj nélkül"

  defp edition_label(:en), do: "angol kiadás"
  defp edition_label(:ja), do: "japán kiadás"

  defp choice_section do
    [
      {:h2, "Melyiket válaszd"},
      {:compare,
       %{
         columns: ["Angol", "Japán"],
         rows: [
           [
             "Játékra",
             "Csak hivatalos, angol kártya a versenykiírás szerint.",
             "Nevezés előtt kérdezd meg a szervezőt."
           ],
           [
             "Gyűjtésre",
             "Angol szettlista, számok és ritkaságjelek.",
             "Saját sorszám, ritkaságjel és szettnév; ugyanolyan eredeti."
           ],
           [
             "Hol kapod",
             "Magyar boltok.",
             "A figyelt boltok japán készlete, a bolt saját árán."
           ]
         ]
       }}
    ]
  end

  defp myth_section(fakes_path) do
    [
      {:h2, "Amit ne higgy el"},
      {:p,
       "A japán felirat nem hamisítványjel: a japán kiadás ugyanolyan hivatalos, mint az angol. " <>
         "A hamis kártya jeleit a " <>
         link_if(fakes_path, "hamis kártyákról szóló cikkünk") <> " mutatja."}
    ]
  end

  defp link_if(nil, label), do: label
  defp link_if(path, label), do: ArticleText.link(label, path)

  defp facts_note(checked_on) do
    Format.sentence(
      "A versenyszabályra és a japán kiadásra vonatkozó adatok ellenőrzése: " <>
        Format.date(checked_on)
    )
  end

  defp sources do
    [
      {"Cardverse: Pokémon TCG Standard verseny",
       "https://www.cardverse.hu/versenyek/pokemon-tcg-standard-verseny-3/"},
      {"KaijuBolt: Hamis vagy eredeti Pokémon kártya?",
       "https://www.kaijubolt.hu/hamis-vagy-eredeti-pokemon-kartya"}
    ]
  end
end
