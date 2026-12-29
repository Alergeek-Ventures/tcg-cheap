defmodule TcgCheap.Sealed.AgentTools.OfferList do
  @moduledoc """
  One page of current unmatched offers, current automatically matched offers,
  current held offers or manual decisions (`list:` option), filtered by shop,
  title and product. Everything but the title, which is compared normalized, is
  filtered in the database: an audit asks for one shop after another, and every
  shop's offers read for each answer would hold the pool's connections.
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
      |> offers(now, wanted(args))
      |> Enum.filter(&title_wanted?(&1, args))
      |> Enum.sort_by(&{&1.shop, &1.title, &1.id})

    {:ok, page(opts[:list], offers, args, now)}
  end

  defp offers(:unmatched, now, wanted) do
    unmatched = [product_id: [is_nil: true], held_product_id: [is_nil: true], manual?: false]
    Sealed.current_offers(now, :all, filter: [and: [unmatched | wanted]])
  end

  defp offers(:held, now, wanted) do
    held = [held_product_id: [is_nil: false]]
    Sealed.current_offers(now, :all, filter: [and: [held | wanted]])
  end

  defp offers(:matched, now, wanted) do
    matched = [product_id: [is_nil: false], manual?: false]
    Sealed.current_offers(now, :all, filter: [and: [matched | wanted]])
  end

  defp offers(:manual, _now, wanted),
    do: Sealed.list_manual_offers!(query: [filter: [and: [[manual?: true] | wanted]]])

  defp wanted(args), do: shop(args[:shop]) ++ product(args[:product_id])

  defp shop(nil), do: []
  defp shop(shop), do: [[shop: shop]]

  defp product(nil), do: []
  defp product(id), do: [[or: [[product_id: id], [held_product_id: id]]]]

  defp title_wanted?(offer, args) do
    is_nil(args[:title]) or
      String.contains?(Matcher.normalize(offer.title), Matcher.normalize(args.title))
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
    today = DateTime.to_date(now)
    rate = Market.eur_pln(today)

    slice =
      offers |> Enum.slice(args.offset, args.limit) |> Ash.load!(:held_product, domain: Sealed)

    # The offers of the same products, which the references are made of.
    ids = slice |> Enum.map(& &1.held_product_id) |> Enum.uniq()

    current =
      Sealed.current_offers(now, :all,
        select: [:price, :in_stock, :product_id, :held_product_id],
        filter: [or: [[product_id: [in: ids]], [held_product_id: [in: ids]]]]
      )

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
    slice = offers |> Enum.slice(args.offset, args.limit) |> Ash.load!(:product, domain: Sealed)

    current =
      now
      |> Sealed.current_offers(:all, select: [], filter: [id: [in: Enum.map(slice, & &1.id)]])
      |> MapSet.new(& &1.id)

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
