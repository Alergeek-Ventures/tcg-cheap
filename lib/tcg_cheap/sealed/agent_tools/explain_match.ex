defmodule TcgCheap.Sealed.AgentTools.ExplainMatch do
  @moduledoc """
  Explains automatic matching for a stored offer or a raw title with the
  same index `TcgCheap.Sealed.Refresh` matches with (see `Matcher.explain/3`).
  """

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Action.InvalidArgument
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.AgentTools.Json
  alias TcgCheap.Sealed.{Ean, Matcher, Shops}

  @impl true
  def run(input, _opts, _context) do
    with {:ok, subject, offer} <- subject(input.arguments) do
      products = Sealed.list_products!(query: [select: [:edition | Json.product_fields()]])
      edition = Shops.edition((offer && offer.shop) || input.arguments[:shop])
      index = Matcher.index(products, Sealed.known_eans(), edition)
      explanation = Matcher.explain(subject, index, input.arguments.candidates)
      {:ok, present(explanation, subject, offer, Map.new(products, &{&1.id, &1}))}
    end
  end

  defp subject(args) do
    case {args[:offer_id], args[:title]} do
      {id, nil} when is_binary(id) ->
        case Sealed.get_offer(id, load: [:product]) do
          {:ok, offer} ->
            {:ok, %{title: offer.title, ean: offer.ean, image_url: offer.image_url}, offer}

          _ ->
            invalid(:offer_id, "no offer with this id")
        end

      {nil, title} when is_binary(title) ->
        {:ok, %{title: title, ean: Ean.normalize(args[:ean]), image_url: args[:image_url]}, nil}

      _ ->
        invalid(:title, "give either offer_id or title")
    end
  end

  defp invalid(field, message),
    do: {:error, InvalidArgument.exception(field: field, message: message)}

  defp present(explanation, subject, offer, products) do
    product = &Json.product(Map.get(products, &1))
    {result, matched} = result(explanation.result)
    winners = winners(explanation)

    %{
      offer: offer && Json.offer(offer),
      title: subject.title,
      ean: subject.ean,
      result: result,
      matched_product: matched && product.(matched),
      veto: explanation.veto,
      photo_editions: explanation.photo_editions,
      summary: summary(explanation, offer, products),
      normalized: explanation.normalized,
      exclusion: explanation.exclusion,
      ean_product: explanation.ean_product_id && product.(explanation.ean_product_id),
      tokens: explanation.tokens,
      qualifiers: explanation.qualifiers,
      max_unexplained: explanation.max_unexplained,
      candidates:
        Enum.map(explanation.candidates, fn candidate ->
          %{
            product: product.(candidate.id),
            qualifies: candidate.qualifies?,
            why: why(candidate, explanation, winners),
            product_tokens: candidate.tokens,
            missing_tokens: candidate.missing,
            missing_qualifiers: candidate.missing_qualifiers,
            missing_printing: candidate.missing_printing,
            vetoed: candidate.vetoed?,
            refusal: candidate.refusal,
            shadowed: candidate.shadowed?,
            shadowed_by: candidate.shadowed_by && Enum.join(candidate.shadowed_by, " "),
            unexplained_tokens: candidate.unexplained,
            set_code_tokens: candidate.code_tokens,
            met_qualifiers: candidate.meets
          }
        end)
    }
  end

  defp result({:matched, id}), do: {:matched, id}
  defp result({:excluded, _reason}), do: {:excluded, nil}
  defp result(other), do: {other, nil}

  # The qualifying candidates naming the most title tokens, i.e. the title
  # match (a set's "ex" the title leaves out does not count, as in the matcher).
  defp winners(%{candidates: candidates, tokens: tokens}) do
    named = fn candidate -> Enum.count(candidate.tokens, &(&1 in tokens)) end
    qualifying = Enum.filter(candidates, & &1.qualifies?)
    top = qualifying |> Enum.map(named) |> Enum.max(fn -> 0 end)
    qualifying |> Enum.filter(&(named.(&1) == top)) |> MapSet.new(& &1.id)
  end

  defp summary(%{result: {:excluded, reason}}, _offer, _products),
    do:
      "Excluded outright because the title contains \"#{reason}\"; it never matches automatically."

  defp summary(%{result: {:matched, id}, ean_product_id: id}, offer, products),
    do:
      "Matched by known EAN to #{name(products, id)} (product barcodes or a manual offer assignment)." <>
        manual_note(offer)

  # The title matches another product and contradicts the EAN's one (`Matcher.match/2`).
  defp summary(%{ean_product_id: ean_id} = explanation, offer, products) when ean_id != nil,
    do:
      "Its EAN belongs to #{name(products, ean_id)}, which the title contradicts (another kind, language, pack count, Pokémon or set), so the title decides. " <>
        summary(%{explanation | ean_product_id: nil}, offer, products)

  defp summary(%{result: {:matched, id}}, offer, products),
    do:
      "Matched by title to #{name(products, id)}, the most specific qualifying product." <>
        manual_note(offer)

  defp summary(%{result: :ambiguous}, offer, _products),
    do:
      "Ambiguous: several equally specific products qualify, so it stays unmatched." <>
        manual_note(offer)

  defp summary(%{veto: %{reason: reason, detail: detail}}, offer, _products),
    do:
      "Unmatched: the title vetoes its own match (#{reason}: \"#{detail}\"), so no product is chosen." <>
        manual_note(offer)

  defp summary(%{result: :unmatched}, offer, _products),
    do: "Unmatched: no product name qualifies (see the candidates)." <> manual_note(offer)

  defp manual_note(%{manual?: true}),
    do: " This offer has a manual decision, which automatic matching never changes."

  defp manual_note(%{held_product_id: id}) when id != nil,
    do:
      " The offer is held out of prices, far cheaper than the other shops of its country (list_held_offers)."

  defp manual_note(_offer), do: ""

  defp name(products, id), do: products |> Map.fetch!(id) |> Map.fetch!(:name)

  defp why(%{qualifies?: true, id: id}, %{result: result}, winners) do
    cond do
      match?({:excluded, _}, result) -> "would qualify, but the title is excluded"
      result == {:matched, id} -> "qualifies and wins"
      match?({:matched, _}, result) -> "qualifies, but the EAN or a more specific product wins"
      MapSet.member?(winners, id) -> "qualifies, but ties with an equally specific product"
      true -> "qualifies, but a more specific product wins"
    end
  end

  defp why(candidate, explanation, _winners) do
    [
      veto_line(explanation, candidate),
      candidate.missing != [] &&
        "name tokens missing from the title: #{Enum.join(candidate.missing, ", ")}",
      candidate.missing_qualifiers != [] &&
        "title qualifiers missing from the name: #{Enum.join(candidate.missing_qualifiers, ", ")}",
      candidate.missing_forms != [] &&
        "the title names its Pokémon with a form the name lacks: #{Enum.join(candidate.missing_forms, ", ")}",
      candidate.missing_printing -- candidate.missing_qualifiers != [] &&
        "the title states a printing or packaging its name does not: " <>
          Enum.join(candidate.missing_printing -- candidate.missing_qualifiers, ", "),
      candidate.shadowed_by != nil &&
        "the title names the longer set \"#{Enum.join(candidate.shadowed_by, " ")}\", which holds the product's set",
      not candidate.edition_named? &&
        "an S-Ch product, but the title says neither Chinese nor its set code",
      length(candidate.unexplained) > explanation.max_unexplained &&
        "#{length(candidate.unexplained)} title tokens not in the name (at most #{explanation.max_unexplained}): " <>
          Enum.join(candidate.unexplained, ", ")
    ]
    |> Enum.filter(& &1)
    |> Enum.join("; ")
  end

  defp veto_line(%{veto: %{reason: reason, detail: detail}}, _candidate),
    do: "the title vetoes matching (#{reason}: \"#{detail}\")"

  defp veto_line(_explanation, %{refusal: reason}) when is_binary(reason),
    do: refusal_line(reason)

  defp veto_line(_explanation, _candidate), do: nil

  defp refusal_line("added promo"),
    do: "the title adds a promo card beside a single booster, which holds none"

  defp refusal_line("digital code"),
    do: "the title sells a code for the online game, not the single booster it names"

  defp refusal_line("other edition"),
    do: "the title names another edition's printing, which the product's name does not carry"

  defp refusal_line("container"),
    do:
      "the title names a container its name lacks (\"box\", \"case\", \"display\" or \"karton\")"
end
