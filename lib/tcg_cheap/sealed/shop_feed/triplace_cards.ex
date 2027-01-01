defmodule TcgCheap.Sealed.ShopFeed.TriplaceCards do
  @moduledoc """
  Reads the English single cards in stock at Triplace Cards
  (triplacecards.com, Setúbal), a shop of its own make.

  Its listing (the one path in the shop's `singles_categories`) shows a tile
  per card with its cheapest copy, whatever the copy's language and print, so
  it is read twice with the listing's own filters: English copies without foil
  and English foil ones. A tile then states the cheapest copy of that print
  ("NM · English · foil · 0,95 €": condition, language, print, price). "Foil"
  is the reverse holo of a card that also has another print; the shop does not
  mark a card printed only as a holo.

  A page holds 48 cards in order of name and leads to the next one with its
  "Mostrar mais" button, whose address carries a cursor; the last page has no
  button. The distinct cards read must equal the total the pages state
  ("1 704 cartas"). A card may be sold or added between two requests, so any
  number between the lowest and the highest total stated will do. A listing of
  more than `max_pages` pages fails the fetch, as does a page with a tile that
  cannot be read or that shows a copy the filters should have left out.

  Coins stand among the cards ("Brilliant Stars: Blastoise Coin"), with neither
  a set nor a condition (" · English · 0,68 €"). Such a tile is no card and is
  passed over, though it counts in the stated total; a page of nothing else
  fails the fetch.

  The set is the offer's category. The card's number stands only in its link
  (`/pokemon/carta/<set>-<number>-<name>`), after the original set's code for a
  prize pack card (`…-series-five-par-160-counter-catcher`), whose title says
  that it is one. Energies without a number (a year stands there) and another
  version of a card under the same number (`…-16-scorbunny-v2`), which
  the shop does not describe, get no number and so match no card. Both prints of
  a card share its link, which is longer than a shop product id may be, so an
  offer's id is a hash of the link and the print. The card's photo is named
  after its Cardmarket product (`/api/v1/imagens/pokemon/851055`), which goes
  before the hash: `TcgCheap.Cards.Matcher` tells by it a version of a card the
  shop does not mark. Tiles carry no EAN. See `TcgCheap.Sealed.ShopFeed` for the
  shared limits.
  """

  @behaviour TcgCheap.Sealed.ShopFeed

  alias TcgCheap.Sealed.{Shop, ShopFeed}
  alias TcgCheap.Sealed.ShopFeed.HtmlListing

  @pause_ms 3_000
  # The values of the listing's `foil` filter: without foil, foil only.
  @prints ["nao", "sim"]
  @total ~r/\ACartas em stock · ([0-9 ]{1,9}) cartas?\z/u
  @cursor ~r/[?&]cursor=([A-Za-z0-9%_-]{1,300})(?:&|\z)/
  @card_path ~r/\A\/pokemon\/carta\/([a-z0-9]+(?:-[a-z0-9]+)*)\z/
  @price ~r/\A([0-9]{1,6}),([0-9]{2}) €\z/u
  # "164-absol", "gg01-…", "par-160-…"; not the year of "2020-fire-energy".
  @number ~r/\A(?:([a-z]{2,4})-)?([a-z]{0,4}[0-9]{1,3})-/
  @version ~r/-v[0-9]\z/
  @photo ~r/\A\/api\/v1\/imagens\/pokemon\/([0-9]{1,8})\z/

  # Cardmarket's conditions, which the shop uses, in the words
  # `TcgCheap.Cards.Matcher` reads.
  @conditions %{
    "MT" => "Mint",
    "NM" => "NM",
    "EX" => "EX",
    "GD" => "GD",
    "LP" => "LP",
    "PL" => "Played",
    "PO" => "Poor"
  }

  @impl true
  def fetch(%Shop{singles_categories: [path]} = shop, req_options) do
    read = &read_pages(shop, "#{path}?idioma=English&foil=#{&1}", &1, nil, 1, [], req_options)

    case HtmlListing.read_paths(@prints, read) do
      {:ok, []} -> {:error, :empty_listing}
      {:ok, cards} -> {:ok, ShopFeed.offers(shop, cards, &offer(shop, &1))}
      {:error, reason} -> {:error, reason}
    end
  end

  defp read_pages(shop, _path, _foil, _cursor, number, _pages, _req_options)
       when number > shop.max_pages,
       do: {:error, :too_many_pages}

  defp read_pages(shop, path, foil, cursor, number, pages, req_options) do
    address = if cursor, do: "#{path}&cursor=#{cursor}", else: path

    with {:ok, document} <- HtmlListing.page(shop, address, req_options, pause_ms: @pause_ms),
         {:ok, page} <- page(document, foil) do
      pages = [page | pages]

      if page.next,
        do: read_pages(shop, path, foil, page.next, number + 1, pages, req_options),
        else: complete(pages)
    end
  end

  defp complete(pages) do
    cards = pages |> Enum.reverse() |> Enum.flat_map(& &1.cards)
    read = cards |> MapSet.new(& &1.slug) |> MapSet.size()
    {lowest, highest} = pages |> Enum.map(& &1.total) |> Enum.min_max()

    if read in lowest..highest,
      do: {:ok, cards},
      else: {:error, {:incomplete_listing, read, highest}}
  end

  defp page(document, foil) do
    cards = document |> Floki.find("main .grelha .carta") |> Enum.map(&card(&1, foil))

    with {:ok, total} <- total(document),
         {:ok, next} <- next(document),
         true <- Enum.all?(cards),
         true <- Enum.any?(cards, & &1.card?) or (cards == [] and total == 0) do
      {:ok, %{cards: cards, total: total, next: next}}
    else
      _ -> {:error, :unrecognised_listing}
    end
  end

  defp total(document) do
    document
    |> Floki.find("main p.sub")
    |> Enum.find_value(:error, fn line ->
      case Regex.run(@total, HtmlListing.text(line) || "") do
        [_, total] -> {:ok, total |> String.replace(" ", "") |> String.to_integer()}
        nil -> nil
      end
    end)
  end

  # Only the button: on every page the links to the site's other languages
  # carry the page's own cursor.
  defp next(document) do
    case HtmlListing.attr(document, "main a.btn-p[href*='cursor=']", "href") do
      nil ->
        {:ok, nil}

      href ->
        case Regex.run(@cursor, href) do
          [_, cursor] -> {:ok, cursor}
          nil -> :error
        end
    end
  end

  # nil for a tile that cannot be read.
  defp card(tile, foil) do
    with [_, slug] <- Regex.run(@card_path, HtmlListing.attr(tile, "a", "href") || ""),
         name when is_binary(name) <- tile |> HtmlListing.first(".nome") |> HtmlListing.text(),
         [_ | _] = edition <- Floki.find(tile, ".ed"),
         set = HtmlListing.text(edition) || "",
         {:ok, condition, price} <-
           tile |> HtmlListing.attr("button.juntar", "title") |> copy(foil),
         # A tile without one of them alone is a card that cannot be read.
         true <- set == "" == (condition == nil) do
      %{
        slug: slug,
        card?: set != "",
        # A foil card's name is followed by a "✨" badge.
        name: name |> String.replace("✨", "") |> String.trim(),
        set: set,
        foil: foil == "sim",
        cardmarket_id: cardmarket_id(tile),
        condition: condition,
        price: price
      }
    else
      _ -> nil
    end
  end

  defp cardmarket_id(tile) do
    case Regex.run(@photo, HtmlListing.attr(tile, "img.foto", "src") || "") do
      [_, id] -> id
      nil -> nil
    end
  end

  # The copy the tile's button puts in the cart: an English one of the print
  # asked for.
  defp copy(nil, _foil), do: :error

  defp copy(text, foil) do
    with {condition, price} <- fields(String.split(text, " · "), foil),
         {:ok, condition} <- condition(condition),
         [_, whole, cents] <- Regex.run(@price, price) do
      {:ok, condition, whole <> "." <> cents}
    else
      _ -> :error
    end
  end

  # nil where none is stated.
  defp condition(""), do: {:ok, nil}
  defp condition(code), do: Map.fetch(@conditions, code)

  defp fields([condition, "English", price], "nao"), do: {condition, price}
  defp fields([condition, "English", "foil", price], "sim"), do: {condition, price}
  defp fields(_other, _foil), do: nil

  defp offer(_shop, %{card?: false}), do: :ignore

  defp offer(shop, card) do
    url = "https://#{shop.host}/pokemon/carta/#{card.slug}"

    with {:ok, title} <- ShopFeed.title(title(card)),
         {:ok, category} <- ShopFeed.title(card.set),
         {:ok, price} <- ShopFeed.decimal_price(card.price, :single),
         {:ok, _uri} <- ShopFeed.https_url(url, [shop.host]) do
      {:ok,
       [
         %{
           shop_product_id: product_id(card),
           title: title,
           url: url,
           image_url: nil,
           ean: nil,
           price: price,
           in_stock: true,
           kind: :single,
           category: category
         }
       ]}
    else
      _ -> :invalid
    end
  end

  defp title(card) do
    release = if card.set =~ "Prize Pack", do: " (Prize Pack)", else: ""
    print = if card.foil, do: " (Reverse Holo)", else: ""
    numbered_name(card) <> release <> print <> " (#{card.condition})"
  end

  defp numbered_name(card) do
    set = slug(card.set) <> "-"
    rest = String.replace_prefix(card.slug, set, "")

    with true <- rest != card.slug and not Regex.match?(@version, rest),
         [_, code, number] <- Regex.run(@number, rest) do
      number = String.upcase(number)

      if code == "",
        do: "#{number} #{card.name}",
        else: "#{card.name} (#{String.upcase(code)} #{number})"
    else
      _ -> card.name
    end
  end

  # As the shop writes names in its links: "McDonald's Collection" is
  # "mcdonalds-collection", "Pokémon GO" "pokemon-go".
  defp slug(name) do
    name
    |> String.normalize(:nfd)
    |> String.replace(~r/[\p{Mn}'’]/u, "")
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end

  # At most the 40 characters an offer's id may have.
  defp product_id(card) do
    hash =
      :sha256
      |> :crypto.hash([card.slug, if(card.foil, do: " foil", else: "")])
      |> Base.encode16(case: :lower)

    if card.cardmarket_id,
      do: "cardmarket#{card.cardmarket_id}-" <> binary_part(hash, 0, 20),
      else: binary_part(hash, 0, 32)
  end
end
