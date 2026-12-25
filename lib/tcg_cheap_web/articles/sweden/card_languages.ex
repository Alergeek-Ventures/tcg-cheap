defmodule TcgCheapWeb.Articles.Sweden.CardLanguages do
  @moduledoc """
  Sweden's "5 kort eller 10?": how many cards a Pokémon booster pack holds, by
  language and product, and where the counts come from.

  The counts are third-party facts, checked by hand on @facts_checked_on and
  linked under "Källor": Bulbapedia's booster pack page for the English pack,
  the Japanese pack and a Japanese special set, its 30th Celebration page for
  that set, and the publisher's own High Class Pack page. None is turned into
  arithmetic: a box is recorded in boosters, not in cards, so the page counts
  no cards per box.

  The English and the Japanese pack stand side by side above the table, each
  with the picture its shop carries and the cheapest offer a shop of the market
  gives it: `TcgCheapWeb.Article.Rows.edition_pair/1` reads one booster of each
  edition from the catalogue, the guide's booster read prices the English
  edition only. The pair is an example of each edition, not a claim about the
  counts in the table.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Sealed.Shops
  alias TcgCheapWeb.Article.Rows
  alias TcgCheapWeb.Format

  # Pack contents are publisher facts, not prices: checked by hand.
  @facts_checked_on ~D[2026-12-11]

  @description "En vanlig engelsk booster har tio kort och ett energikort, en japansk oftast fem kort, ett High Class Pack tio; 30th Celebration fem och ett energikort."

  @impl true
  def topic, do: :card_languages

  @impl true
  def slug, do: "pokemon-booster-5-eller-10-kort"

  @impl true
  def title(_data), do: "5 kort eller 10? Så många kort är det i ett boosterpack"

  @impl true
  def description(_data), do: @description

  # The home page's cover: the English pack the pair above the table shows.
  @impl true
  def cover(%{pair: pair}) do
    case Enum.find_value([pair[:en], pair[:ja]], &(&1 && &1.image)) do
      nil -> nil
      image -> %{picture: image}
    end
  end

  # The pair's prices are today's, so the page's date is today; the counts keep
  # their own checked date in the note above the sources.
  @impl true
  def updated_on(_data), do: Date.utc_today()

  @impl true
  def data(region, _now) do
    %{facts_checked_on: @facts_checked_on, pair: Rows.edition_pair(region)}
  end

  @impl true
  def blocks(data) do
    [
      {:lead,
       "En vanlig engelsk booster har tio kort och ett energikort. En japansk booster har oftast fem, " <>
         "ett japanskt High Class Pack tio och ett japanskt specialset sju till elva. " <>
         "30th Celebration har fem kort och ett energikort."}
    ] ++
      pair_section(data.pair) ++
      [
        {:h2, "Kort i förpackningen"},
        {:table, ["Produkt", "Kort i paketet"], rows()},
        {:note,
         "Kortantalet och innehållet är kontrollerade " <>
           Format.date(data.facts_checked_on) <> "."},
        {:h2, "Källor"},
        {:sources, sources()}
      ]
  end

  # The two packs the page compares, as the shops sell them today: one English,
  # one Japanese booster, each with its own picture and its cheapest offer. A
  # pack whose picture no shop carries is named instead, so the pair is never
  # a box with nothing in it.
  defp pair_section(pair) do
    rows = [pair[:en], pair[:ja]] |> Enum.reject(&is_nil/1)

    cond do
      rows == [] ->
        [{:p, "I katalogen finns i dag ingen booster i något av de två utgåvorna."}]

      Enum.any?(rows, &is_nil(&1.image)) ->
        [
          {:p,
           "Vi saknar bilder av de här boostrarna, så vi anger namnen: " <>
             pair_names(rows) <> "."}
        ]

      true ->
        [
          {:h2, "Ett paket av varje"},
          {:p, "Ett engelskt och ett japanskt boosterpack som butikerna vi läser har i dag."},
          {:products, Enum.map(rows, &pair_tile/1)}
        ]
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

  defp pair_price(%{price: nil}), do: "inget pris"
  defp pair_price(%{price: price}), do: Format.price(price)

  # The tile's second line carries the edition and, when a shop sells it, that
  # shop's price basis; a booster no shop offers says so where the price is.
  defp pair_note(%{price: nil} = row), do: edition_label(row.edition)

  defp pair_note(row) do
    note = edition_label(row.edition) <> " · " <> Shops.name(row.shop) <> pair_basis(row.basis)

    if row.stocked, do: note, else: note <> " · tillfälligt slut"
  end

  defp pair_basis(:abroad), do: " · med frakt till Sverige"
  defp pair_basis(_domestic), do: " · utan frakt"

  defp edition_label(:en), do: "engelsk utgåva"
  defp edition_label(:ja), do: "japansk utgåva"

  defp rows do
    [
      ["Engelsk booster", "10 kort + 1 energikort"],
      ["Japansk booster", "5 kort (oftast)"],
      ["Japanskt High Class Pack", "10 kort"],
      ["Japanskt specialset", "7–11 kort"],
      ["30th Celebration", "5 kort + 1 energikort"]
    ]
  end

  defp sources do
    [
      {"Bulbapedia: Booster pack – tio kort och ett energikort i en engelsk booster, oftast fem i en japansk, " <>
         "7–11 i ett japanskt specialset",
       "https://bulbapedia.bulbagarden.net/wiki/Booster_pack_(TCG)"},
      {"Bulbapedia: 30th Celebration – fem kort plus ett energikort",
       "https://bulbapedia.bulbagarden.net/wiki/30th_Celebration_(TCG)"},
      {"Pokémon: Terastal Festival ex – ett japanskt High Class Pack med tio kort",
       "https://www.pokemon-card.com/products/sv/sv8a.html"}
    ]
  end
end
