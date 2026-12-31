defmodule TcgCheap.Sealed.SetPage do
  @moduledoc """
  What an expansion's page shows besides its products, in the market's
  currency (`TcgCheap.Sealed.Market`).
  """

  alias TcgCheap.Cards
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{BoosterGuide, Expansions, Market, Product, Summary}

  # The kinds a coming set's cheapest pre-order is named from while its single
  # booster has none; not cases, displays and, of the collections, only the
  # Build & Battle Box.
  @preorder_kinds [:booster_bundle, :collection, :elite_trainer_box, :booster_box, :blister]

  # A list row's photos, for a product the page's banner shows.
  @photos [
    :stored_photo_small_url,
    :stored_photo_card_url,
    :stored_photo_page_url,
    :photo_placeholder
  ]

  @doc """
  What an expansion's page shows besides its products: its English single
  booster (`booster`, a summary, nil when there is none) and the set's pull
  rates and cards as on that booster's page with the card count and the most
  valuable card (`set`, nil when we have neither). A set that is not out yet
  also has its release day (`releases_on`) and, while no shop takes pre-orders
  for its booster, the cheapest pre-order of another kind (`preorder`).
  `name` is the expansion's name. The booster, the Cardmarket boxes and the
  cards are in the market's currency.
  """
  @spec read(integer(), String.t(), DateTime.t(), Market.t()) :: %{
          set: map() | nil,
          booster: Summary.t() | nil,
          releases_on: Date.t() | nil,
          preorder: Summary.t() | nil,
          cardmarket: [%{kind: atom(), price: Decimal.t()}]
        }
  def read(id, name, %DateTime{} = now, %Market{} = market \\ Market.poland()) do
    set = Cards.SetCards.read(id, market)
    booster = booster(id, name, now, market)
    releases_on = releases_on(id, DateTime.to_date(now))

    %{
      set: Cards.SetCards.with_singles(set, booster, market),
      booster: booster,
      releases_on: releases_on,
      preorder: if(releases_on && !offered?(booster), do: preorder(id, now, market)),
      cardmarket: cardmarket_boxes(id, name, now, market)
    }
  end

  defp releases_on(id, today) do
    case Expansions.released_on() do
      %{^id => day} -> if Date.after?(day, today), do: day
      _no_day -> nil
    end
  end

  defp offered?(nil), do: false
  defp offered?(booster), do: booster.verdict.cheapest != nil

  defp preorder(id, now, market) do
    [
      query: [
        filter: [cardmarket_expansion_id: id, edition: :en, kind: [in: @preorder_kinds]],
        select: Summary.fields()
      ],
      load: @photos
    ]
    |> Sealed.list_products!()
    |> Enum.reject(&(BoosterGuide.type(&1) == :collection))
    |> Summary.list(now, market)
    |> Enum.filter(& &1.verdict.cheapest)
    |> Enum.min_by(& &1.verdict.cheapest.price, Decimal, fn -> nil end)
  end

  @doc """
  The expansion page's set (`set`) with its cards narrowed to a search's
  matches (`Cards.Guide.matching_ids/2`) and its pull rates pointing at the
  rarity groups that remain; `card_count` stays the set's whole count. `id` is the expansion's
  Cardmarket id; nil without a set.
  """
  @spec search(map() | nil, integer(), String.t()) :: map() | nil
  def search(nil, _id, _query), do: nil

  def search(set, id, query) do
    ids = query |> Cards.Guide.matching_ids(id) |> MapSet.new()
    rarities = Cards.SetCards.only_ids(set.rarities, ids)

    set
    |> Map.put(:rarities, rarities)
    |> Map.update(:pull_rates, nil, fn
      nil -> nil
      pull_rates -> Cards.SetCards.retarget_rates(pull_rates, rarities)
    end)
  end

  @doc """
  An expansion's English single booster as a summary with its list row's
  photos, nil when there is none or the expansion is a promo set, whose cards no
  booster holds. `name` is the expansion's name.
  """
  @spec booster(integer(), String.t(), DateTime.t(), Market.t()) :: Summary.t() | nil
  def booster(id, name, %DateTime{} = now, %Market{} = market) do
    if not Cards.Set.promo?(%{name: name}), do: read_booster(id, name, now, market)
  end

  defp read_booster(id, name, now, market) do
    [
      query: [
        filter: [kind: :booster, edition: :en, cardmarket_expansion_id: id],
        select: Summary.fields()
      ],
      load: @photos
    ]
    |> Sealed.list_products!()
    |> single_booster(name)
    |> List.wrap()
    |> Summary.list(now, market)
    |> List.first()
  end

  # "<set> Booster", else the set's only full-size booster ("Trick or Trade
  # BOOster", "EX Emerald Booster"); none when several could be meant.
  defp single_booster(boosters, name) do
    Enum.find(boosters, &(&1.name == name <> " Booster")) ||
      case Enum.reject(boosters, &Product.pack_size/1) do
        [booster] -> booster
        _boosters -> nil
      end
  end

  # The set's own Booster Box and Elite Trainer Box on Cardmarket (trend in
  # the market's currency, without delivery), for a banner that has no card
  # prices to show.
  defp cardmarket_boxes(id, name, now, market) do
    rate = Market.cardmarket_rate(market, DateTime.to_date(now))

    names = %{
      "#{name} Booster Box" => :booster_box,
      "#{name} Elite Trainer Box" => :elite_trainer_box
    }

    [
      query: [
        filter: [cardmarket_expansion_id: id, edition: :en, name: [in: Map.keys(names)]],
        select: [:name, :cardmarket_trend]
      ]
    ]
    |> Sealed.list_products!()
    |> Enum.map(
      &%{
        kind: Map.fetch!(names, &1.name),
        price: Market.in_market(&1.cardmarket_trend, rate, market)
      }
    )
    # No trend, or no exchange rate yet, leaves a box without a price.
    |> Enum.filter(& &1.price)
    |> Enum.sort_by(&(&1.kind != :booster_box))
  end
end
