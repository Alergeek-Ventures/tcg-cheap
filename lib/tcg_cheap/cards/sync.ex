defmodule TcgCheap.Cards.Sync do
  @moduledoc """
  Copies the cards of English TCGdex sets that have a Cardmarket expansion
  (`TcgCheap.Cards.Set`) into `TcgCheap.Cards.Card`, for the
  lists of cards on single booster pages. TCGdex's set documents list cards
  without their rarity, so one GraphQL query per set reads every card's
  number, name, rarity, variant flags and printed text, which becomes its
  `play_key`. One REST set document supplies its
  official abbreviation, printed and total card counts and the directory of
  its card images. Sets copied before these identity fields existed are copied
  again once, including old releases.

  Every set is copied once; sets released in the last half year again once
  a day, as TCGdex fills in new sets. An older set is copied again when
  TCGdex's set list counts more cards than we hold, as a promo set grows for
  years; the few sets TCGdex counts more cards for than it lists are copied
  every day. A set TCGdex fails to return, or
  returns with errors or incomplete cards, keeps its cards and is tried
  again. So does an older set returned with fewer cards than we hold, unless
  TCGdex withdrew a few: its count of the set agrees with the shorter list
  and nothing of ours refers to the missing cards, which are then removed. An
  unofficial list recorded before TCGdex had the set stays until
  TCGdex lists as many cards, as it adds a new set's cards over days, or
  until two weeks after release, when TCGdex's list wins whatever its size.

  The GraphQL schema has no prices or Cardmarket ids, so the rest of the run
  asks TCGdex's card document for each card's Cardmarket product id, which
  links it to Cardmarket and to its price (`TcgCheap.Cards.Price`, from
  Cardmarket's price guide). An id never changes, so each card is asked once;
  a card TCGdex gives none is asked again a week later. Cards never asked go
  first, newest sets first. After three failed lookups in a row the rest
  waits for the next run.

  TCGdex's ids are not always right (`TcgCheap.Cards.CheckedCardmarketIds`):
  a checked id wins over TCGdex's, and an id TCGdex gives several cards of
  one set links none of them until it is checked, so no card shows another
  card's price.

  A run stops after five minutes and leaves the rest for the next one.
  """

  import Ecto.Query

  alias TcgCheap.Alerts.PriceAlert
  alias TcgCheap.Cards
  alias TcgCheap.Cards.{Card, CheckedCardmarketIds, DailyPrice, Offer, Refresh, Tcgdex}
  alias TcgCheap.Repo
  alias TcgCheap.Sealed.Product

  require Logger

  # A Pokémon's printed text is asked for with `$text`: a few old cards have an
  # attack without a name, which TCGdex answers with an error for the whole set.
  @query """
  query($id: ID!, $text: Boolean!) {
    cards(filters: {id: $id}) {
      id localId name rarity category
      variants { normal reverse holo firstEdition }
      set { id }
      hp @include(if: $text)
      types @include(if: $text)
      stage @include(if: $text)
      retreat @include(if: $text)
      abilities @include(if: $text) { name effect }
      attacks @include(if: $text) { cost name effect damage }
      weaknesses @include(if: $text) { type value }
      resistances @include(if: $text) { type value }
    }
  }
  """
  @recent_days 183
  @retry_after_hours 20
  @cardmarket_retry_days 7
  @max_lookups 2_000
  @max_failures_in_row 3
  @max_cards 1_000
  @card_timeout 15_000
  @set_timeout 30_000
  @budget_ms :timer.minutes(5)
  @unofficial_days 14
  @max_withdrawn 3

  @spec run(keyword()) ::
          {:ok,
           %{
             synced: non_neg_integer(),
             failed: non_neg_integer(),
             looked_up: non_neg_integer(),
             lookups_failed: non_neg_integer(),
             checked: non_neg_integer(),
             unlinked: non_neg_integer()
           }}
  def run(opts \\ []) do
    now = Keyword.get_lazy(opts, :now, &DateTime.utc_now/0)
    deadline = System.monotonic_time(:millisecond) + Keyword.get(opts, :budget_ms, @budget_ms)

    checked_before = DateTime.add(now, -@retry_after_hours, :hour)

    due =
      Cards.list_sets_due_for_cards!(
        Date.add(DateTime.to_date(now), -@recent_days),
        checked_before
      )

    due = Enum.uniq_by(due ++ grown_sets(checked_before), & &1.id)
    counts = sync_until(due, deadline, now, %{synced: 0, failed: 0})

    cards =
      Cards.list_cards_due_for_cardmarket!(DateTime.add(now, -@cardmarket_retry_days, :day),
        query: [limit: @max_lookups]
      )

    lookups = look_up_until(cards, deadline, %{looked_up: 0, lookups_failed: 0}, 0)

    fixes = %{checked: apply_checked_ids(), unlinked: unlink_shared_ids()}

    if counts.synced > 0, do: Refresh.rematch_unmatched()
    {:ok, counts |> Map.merge(lookups) |> Map.merge(fixes)}
  end

  # Copied sets TCGdex's set list counts more cards for than we hold. Without
  # the list the run goes on with the sets due by their age.
  defp grown_sets(checked_before) do
    case Tcgdex.get("en/sets", @set_timeout) do
      {:ok, %{status: 200, body: listed}} when is_list(listed) ->
        totals =
          for %{"id" => id, "cardCount" => %{"total" => total}} when is_integer(total) <- listed,
              into: %{},
              do: {id, total}

        [
          filter: [
            cardmarket_expansion_id: [is_nil: false],
            cards_checked_at: [less_than: checked_before]
          ],
          load: [:card_count]
        ]
        |> then(&Cards.list_english_sets!(query: &1))
        |> Enum.filter(&(Map.get(totals, &1.tcgdex_id, 0) > &1.card_count))

      other ->
        Logger.warning(
          "TCGdex's set list not read: #{other |> inspect() |> String.slice(0, 200)}"
        )

        []
    end
  end

  # Cards whose id differs from the checked one take it, including cards
  # looked up before it was checked.
  defp apply_checked_ids do
    checked = CheckedCardmarketIds.all()

    [filter: [tcgdex_id: [in: Map.keys(checked)]], select: [:tcgdex_id, :cardmarket_id]]
    |> then(&Cards.list_cards!(query: &1))
    |> Enum.reject(&(&1.cardmarket_id == Map.fetch!(checked, &1.tcgdex_id)))
    |> Enum.count(
      &match?({:ok, _}, Cards.record_card_cardmarket_id(&1, Map.fetch!(checked, &1.tcgdex_id)))
    )
  end

  # One id TCGdex gives several cards of a set names at most one of them (a
  # common and its secret rare share it), and which one is unknown until it
  # is checked, so the unchecked ones lose it: no price beats another card's.
  defp unlink_shared_ids do
    checked = CheckedCardmarketIds.all()

    unlinked =
      [
        filter: [cardmarket_id: [is_nil: false]],
        select: [:tcgdex_set_id, :tcgdex_id, :cardmarket_id]
      ]
      |> then(&Cards.list_cards!(query: &1))
      |> Enum.group_by(&{&1.tcgdex_set_id, &1.cardmarket_id})
      |> Enum.flat_map(fn
        {_key, [_one]} -> []
        {_key, cards} -> Enum.reject(cards, &Map.has_key?(checked, &1.tcgdex_id))
      end)
      |> Enum.filter(&match?({:ok, _}, Cards.record_card_cardmarket_id(&1, nil)))

    if unlinked != [] do
      Logger.warning(
        "TCGdex gives one Cardmarket id to several cards of a set; #{length(unlinked)} unlinked " <>
          "until checked in priv/cardmarket/card_ids.tsv, such as " <>
          Enum.map_join(Enum.take(unlinked, 20), ", ", & &1.tcgdex_id)
      )
    end

    length(unlinked)
  end

  defp sync_until([], _deadline, _now, counts), do: counts

  defp sync_until([set | rest], deadline, now, counts) do
    if System.monotonic_time(:millisecond) < deadline do
      key = if sync(set, now) == :ok, do: :synced, else: :failed
      sync_until(rest, deadline, now, Map.update!(counts, key, &(&1 + 1)))
    else
      counts
    end
  end

  # Failures in a row mean TCGdex is struggling (it answers 503 when busy),
  # so the rest waits for the next run.
  defp look_up_until([], _deadline, counts, _failures), do: counts
  defp look_up_until(_cards, _deadline, counts, @max_failures_in_row), do: counts

  defp look_up_until([card | rest], deadline, counts, failures) do
    cond do
      System.monotonic_time(:millisecond) >= deadline ->
        counts

      look_up(card) == :ok ->
        look_up_until(rest, deadline, Map.update!(counts, :looked_up, &(&1 + 1)), 0)

      true ->
        counts = Map.update!(counts, :lookups_failed, &(&1 + 1))
        look_up_until(rest, deadline, counts, failures + 1)
    end
  end

  # A failed request leaves the card to be asked again in the next run; a
  # card TCGdex has no document for counts as one without an id.
  defp look_up(card) do
    with {:ok, cardmarket_id} <- checked_or_fetched(card),
         {:ok, _card} <- Cards.record_card_cardmarket_id(card, cardmarket_id) do
      :ok
    else
      {:error, reason} ->
        Logger.warning("Cardmarket id of #{card.tcgdex_id} not found: #{inspect(reason)}")
        :error
    end
  end

  # A checked id needs no request.
  defp checked_or_fetched(card) do
    case CheckedCardmarketIds.fetch(card.tcgdex_id) do
      {:ok, cardmarket_id} -> {:ok, cardmarket_id}
      :error -> fetch_cardmarket_id(card.tcgdex_id)
    end
  end

  defp fetch_cardmarket_id(card_id) do
    case Tcgdex.get("en/cards/" <> Tcgdex.segment(card_id), @card_timeout) do
      {:ok, %{status: 200, body: %{"id" => ^card_id} = body}} ->
        {:ok, cardmarket_id(body)}

      {:ok, %{status: 200, body: body}} ->
        {:error, {:unexpected_response, inspect(body, limit: 5)}}

      {:ok, %{status: 404}} ->
        {:ok, nil}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cardmarket_id(%{"pricing" => %{"cardmarket" => %{"idProduct" => id}}})
       when is_integer(id) and id > 0,
       do: id

  defp cardmarket_id(_none), do: nil

  defp sync(set, now) do
    with {:ok, metadata, total} <- fetch_set(set.tcgdex_id),
         {:ok, cards} <- fetch_cards(set.tcgdex_id),
         cards = Enum.map(cards, &subset_rarity(&1, set)),
         :ok <- replaces_unofficial(set, cards, now),
         :ok <- keeps_cards(set, cards, total, now),
         {:ok, _set} <- Cards.record_set_cards(set, cards, metadata) do
      :ok
    else
      {:error, reason} ->
        Logger.warning("TCGdex cards of #{set.tcgdex_id} not copied: #{inspect(reason)}")
        :error
    end
  end

  # TCGdex gives the cards of a Classic Collection subset (the 30th
  # Celebration's) no rarity; the subset is their rarity.
  defp subset_rarity(%{rarity: nil} = card, %{name: "" <> name}) do
    if String.ends_with?(name, "Classic Collection"),
      do: %{card | rarity: "Classic Collection"},
      else: card
  end

  defp subset_rarity(card, _set), do: card

  defp replaces_unofficial(%{cards_source_url: nil}, _cards, _now), do: :ok

  defp replaces_unofficial(set, cards, now) do
    unofficial = set |> Ash.load!(:cards) |> Map.fetch!(:cards) |> length()
    settled? = Date.diff(DateTime.to_date(now), set.released_on) >= @unofficial_days

    if cards != [] and (settled? or length(cards) >= unofficial),
      do: :ok,
      else: {:error, {:fewer_than_unofficial, length(cards), unofficial}}
  end

  # An older set copied again, because it grew or for its cards' play keys, must
  # not lose cards to a short answer. A recent one follows TCGdex's corrections.
  defp keeps_cards(%{cards_source_url: nil} = set, cards, total, now) do
    %{card_count: held} = Ash.load!(set, :card_count, lazy?: true)

    recent? =
      not is_nil(set.released_on) and
        Date.diff(DateTime.to_date(now), set.released_on) <= @recent_days

    cond do
      recent? or length(cards) >= held -> :ok
      length(cards) == total -> withdrawn(set, cards, held)
      true -> {:error, {:fewer_than_held, length(cards), held}}
    end
  end

  defp keeps_cards(_unofficial, _cards, _total, _now), do: :ok

  # TCGdex counts a set's cards from its own list, so a set it broke agrees with
  # itself too: only a few cards may go, and none that something refers to.
  defp withdrawn(set, cards, held) do
    listed = MapSet.new(cards, & &1.tcgdex_id)

    missing =
      set
      |> Ash.load!(:cards)
      |> Map.fetch!(:cards)
      |> Enum.reject(&MapSet.member?(listed, &1.tcgdex_id))

    if length(missing) > @max_withdrawn do
      {:error, {:fewer_than_held, length(cards), held}}
    else
      case referred_to(missing) do
        [] ->
          Logger.info(
            "TCGdex withdrew cards of #{set.tcgdex_id}: #{Enum.map_join(missing, ", ", & &1.tcgdex_id)}"
          )

          :ok

        used ->
          {:error, {:withdrawn_in_use, used}}
      end
    end
  end

  # The cards a shop's offer, a price alert, a stored daily price or a product's
  # contents name; the contents name a card by its TCGdex id at several depths.
  defp referred_to(cards) do
    Repo.all(
      from c in Card,
        as: :card,
        where: c.id in ^Enum.map(cards, & &1.id),
        where:
          exists(from o in Offer, where: o.card_id == parent_as(:card).id) or
            exists(from a in PriceAlert, where: a.card_id == parent_as(:card).id) or
            exists(from d in DailyPrice, where: d.cardmarket_id == parent_as(:card).cardmarket_id) or
            exists(
              from p in Product,
                where:
                  fragment(
                    "strpos(?::text, '\"' || ? || '\"') > 0",
                    p.contents,
                    parent_as(:card).tcgdex_id
                  )
            ),
        order_by: c.tcgdex_id,
        select: c.tcgdex_id
    )
  end

  # TCGdex filters ids by substring, so cards of other sets are dropped. A
  # response with errors or an incomplete card of the set may lack cards, so
  # it is refused rather than replacing the set's cards.
  defp fetch_cards(set_id, text? \\ true) do
    case Tcgdex.graphql(@query, %{id: "#{set_id}-", text: text?}, @set_timeout) do
      {:ok, %{status: 200, body: %{"errors" => [_ | _] = errors}}} ->
        if text? and Enum.all?(errors, &match?(%{"path" => ["cards", _, "attacks" | _]}, &1)),
          do: fetch_cards(set_id, false),
          else: {:error, {:graphql_errors, errors |> inspect() |> String.slice(0, 200)}}

      {:ok, %{status: 200, body: %{"data" => %{"cards" => cards}}}}
      when is_list(cards) and length(cards) <= @max_cards ->
        cards_of_set(cards, set_id)

      {:ok, %{status: 200, body: body}} ->
        {:error, {:unexpected_response, body |> inspect() |> String.slice(0, 200)}}

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_set(id) do
    case Tcgdex.get("en/sets/" <> Tcgdex.segment(id), @set_timeout) do
      {:ok, %{status: 200, body: %{"id" => ^id, "cardCount" => %{"official" => count}} = body}}
      when is_integer(count) and count >= 0 ->
        {:ok,
         %{
           abbreviation: get_in(body, ["abbreviation", "official"]),
           official_card_count: count,
           card_images_url: card_images_url(body["cards"])
         }, body["cardCount"]["total"]}

      {:ok, %{status: status}} ->
        {:error, {:set_metadata, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # The directory of the first card image TCGdex gives. Sets have no image
  # path of their own and many lack a logo, but every card image of a set lies
  # in one directory, named after the card's number.
  defp card_images_url(cards) when is_list(cards) do
    Enum.find_value(cards, fn
      %{"image" => "https://" <> _ = image, "localId" => "" <> number} ->
        if String.ends_with?(image, "/" <> number),
          do: String.replace_suffix(image, "/" <> number, "")

      _card ->
        nil
    end)
  end

  defp card_images_url(_cards), do: nil

  defp variants(flags) when is_map(flags), do: for({key, true} <- flags, do: key)
  defp variants(_flags), do: []

  defp cards_of_set(cards, set_id) do
    cards
    |> Enum.reject(&match?(%{"set" => %{"id" => "" <> id}} when id != set_id, &1))
    |> Enum.reduce_while({:ok, []}, fn card, {:ok, rows} ->
      case card(card, set_id) do
        nil -> {:halt, {:error, {:incomplete_card, card |> inspect() |> String.slice(0, 200)}}}
        row -> {:cont, {:ok, [row | rows]}}
      end
    end)
  end

  defp card(
         %{
           "id" => "" <> id,
           "localId" => "" <> number,
           "name" => "" <> name,
           "set" => %{"id" => set_id}
         } =
           card,
         set_id
       )
       when id != "" and number != "" and name != "",
       do: %{
         tcgdex_id: id,
         number: number,
         name: english_name(name),
         rarity: rarity(card["rarity"]),
         variants: variants(card["variants"]),
         play_key: play_key(card)
       }

  defp card(_incomplete, _set_id), do: nil

  # A Pokémon TCGdex gives no text plays like no other card we could name, so
  # its key is its own id.
  defp play_key(%{"category" => "Pokemon", "id" => id} = card) do
    abilities = for ability <- card["abilities"] || [], do: [ability["name"], ability["effect"]]

    attacks =
      for attack <- card["attacks"] || [],
          do: Enum.map(~w(cost name effect damage), &attack[&1])

    if abilities == [] and attacks == [] do
      id
    else
      against =
        for list <- ~w(weaknesses resistances),
            do: Enum.map(card[list] || [], &[&1["type"], &1["value"]])

      [Enum.map(~w(hp types stage retreat), &card[&1]), abilities, attacks, against]
      |> Jason.encode!()
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)
    end
  end

  defp play_key(%{"category" => category}) when category in ["Trainer", "Energy"], do: category
  defp play_key(%{"id" => id}), do: id

  # TCGdex names a few English cards in Japanese, with the English name in
  # brackets: "ナッシー[Exeggutor]".
  defp english_name(name) do
    case Regex.run(~r/^[\p{Han}\p{Hiragana}\p{Katakana}ー]+\[([^\[\]]+)\]$/u, name) do
      [_name, english] -> english
      nil -> name
    end
  end

  defp rarity("None"), do: nil
  defp rarity("" <> rarity), do: rarity
  defp rarity(_none), do: nil
end
