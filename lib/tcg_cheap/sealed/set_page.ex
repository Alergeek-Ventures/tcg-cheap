defmodule TcgCheap.Sealed.SetPage do
  @moduledoc """
  What an expansion's page shows besides its products, in the market's
  currency (`TcgCheap.Sealed.Market`).
  """

  alias TcgCheap.Cards
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Market, Product, Summary}

  @doc """
  What an expansion's page shows besides its products: its English single
  booster (`booster`, a summary, nil when there is none) and the set's pull
  rates and cards as on that booster's page with the card count and the most
  valuable card (`set`, nil when we have neither).
  `name` is the expansion's name. The booster, the Cardmarket boxes and the
  cards are in the market's currency.
  """
  @spec read(integer(), String.t(), DateTime.t(), Market.t()) :: %{
          set: map() | nil,
          booster: Summary.t() | nil,
          cardmarket: [%{kind: atom(), price: Decimal.t()}]
        }
  def read(id, name, %DateTime{} = now, %Market{} = market \\ Market.poland()) do
    set = Cards.SetCards.read(id, market)
    booster = booster(id, name, now, market)

    %{
      set: Cards.SetCards.with_singles(set, booster, market),
      booster: booster,
      cardmarket: cardmarket_boxes(id, name, now, market)
    }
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
      load: [
        :stored_photo_small_url,
        :stored_photo_card_url,
        :stored_photo_page_url,
        :photo_placeholder
      ]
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
