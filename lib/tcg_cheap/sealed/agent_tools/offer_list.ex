defmodule TcgCheap.Sealed.AgentTools.OfferList do
  @moduledoc """
  One page of current unmatched offers, current automatically matched offers,
  current held offers or manual decisions (`list:` option), filtered by shop,
  title and product.
  """

  use Ash.Resource.Actions.Implementation

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.AgentTools.Json
  alias TcgCheap.Sealed.{Market, Matcher, Plausibility, Shops}

  @impl true
  def run(input, opts, _context) do
    args = input.arguments
    now = DateTime.utc_now()

    offers =
      opts[:list]
      |> offers(now)
      |> Enum.filter(&wanted?(&1, args))
      |> Enum.sort_by(&{&1.shop, &1.title, &1.id})

    {:ok, page(opts[:list], offers, args, now)}
  end

  defp offers(:unmatched, now),
    do:
      now
      |> Sealed.current_offers()
      |> Enum.reject(&(&1.product_id || &1.held_product_id || &1.manual?))

  defp offers(:held, now), do: now |> Sealed.current_offers() |> Enum.filter(& &1.held_product_id)

  defp offers(:matched, now),
    do: now |> Sealed.current_offers() |> Enum.filter(&(&1.product_id && not &1.manual?))

  defp offers(:manual, _now), do: Sealed.list_manual_offers!()

  defp wanted?(offer, args) do
    (is_nil(args[:shop]) or offer.shop == args.shop) and
      (is_nil(args[:product_id]) or
         args.product_id in [offer.product_id, offer.held_product_id]) and
      (is_nil(args[:title]) or
         String.contains?(Matcher.normalize(offer.title), Matcher.normalize(args.title)))
  end

  defp page(:unmatched, offers, args, _now) do
    {kept, excluded} = Enum.split_with(offers, &(not Matcher.excluded?(&1.title)))
    listed = if args.include_excluded, do: offers, else: kept
    slice = Enum.slice(listed, args.offset, args.limit)

    indexes =
      if slice != [],
        do:
          Matcher.indexes(
            Sealed.list_products!(query: [select: [:name, :set_name, :edition, :kind]]),
            Sealed.known_eans(),
            Enum.map(slice, &Shops.edition(&1.shop))
          )

    %{
      total: length(listed),
      excluded_total: length(excluded),
      limit: args.limit,
      offset: args.offset,
      offers:
        Enum.map(slice, fn offer ->
          index = Map.fetch!(indexes, Shops.edition(offer.shop))
          Map.merge(Json.offer(offer), matcher(Matcher.match(offer, index)))
        end)
    }
  end

  defp page(:matched, offers, args, _now) do
    slice = offers |> Enum.slice(args.offset, args.limit) |> Ash.load!(:product, domain: Sealed)
    paged(offers, slice, args, &Json.offer/1)
  end

  # Each with the product it is held from and the reference price it was
  # judged against, and that reference's source: the other shops' median
  # (`shops`) or the product's Cardmarket trend (`cardmarket`), nil when
  # neither can judge it.
  defp page(:held, offers, args, now) do
    current = Sealed.current_offers(now)
    today = DateTime.to_date(now)
    rate = Market.eur_pln(today)

    slice =
      offers |> Enum.slice(args.offset, args.limit) |> Ash.load!(:held_product, domain: Sealed)

    paged(offers, slice, args, fn offer ->
      reference =
        offer.held_product &&
          Plausibility.reference(current, offer.held_product, offer.shop, today, rate)

      Map.merge(Json.offer(offer), %{
        held_product: Json.product(offer.held_product),
        reference_price: reference && reference.price,
        reference_source: reference && reference.source
      })
    end)
  end

  defp page(:manual, offers, args, now) do
    current = now |> Sealed.current_offers(:all, select: []) |> MapSet.new(& &1.id)
    slice = offers |> Enum.slice(args.offset, args.limit) |> Ash.load!(:product, domain: Sealed)
    paged(offers, slice, args, &Map.put(Json.offer(&1), :current, MapSet.member?(current, &1.id)))
  end

  defp paged(offers, slice, args, to_json) do
    %{
      total: length(offers),
      limit: args.limit,
      offset: args.offset,
      offers: Enum.map(slice, to_json)
    }
  end

  defp matcher({:excluded, reason}), do: %{matcher: :excluded, reason: reason}
  defp matcher({:matched, _id}), do: %{matcher: :matched}
  defp matcher(result), do: %{matcher: result}
end
