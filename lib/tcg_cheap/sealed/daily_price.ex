defmodule TcgCheap.Sealed.DailyPrice do
  @moduledoc """
  One product's prices on one day: the lowest in-stock price in shops (a shop
  abroad's with delivery, `TcgCheap.Sealed.Shops.compared_price/2`; nil, with
  `shops_in_stock` zero, when no shop had it) and the Cardmarket
  trend in EUR. Shop fetches and the catalogue import each write their own
  columns.
  """

  use Ash.Resource,
    otp_app: :tcg_cheap,
    domain: TcgCheap.Sealed,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "sealed_daily_prices"
    repo TcgCheap.Repo

    references do
      reference :product, on_delete: :delete
    end

    custom_indexes do
      index [:date]
    end
  end

  actions do
    defaults [:read]

    create :record_shop_price do
      accept [:product_id, :date, :lowest_price, :shops_in_stock]
      upsert? true
      upsert_identity :product_day
      upsert_fields [:lowest_price, :shops_in_stock, :updated_at]
    end

    create :record_cardmarket_trend do
      accept [:product_id, :date, :cardmarket_trend]
      upsert? true
      upsert_identity :product_day
      upsert_fields [:cardmarket_trend, :updated_at]
    end

    read :on do
      argument :date, :date, allow_nil?: false
      filter expr(date == ^arg(:date))
    end

    read :last_stocked do
      description "The latest day on which some shop had the product."
      argument :product_id, :uuid, allow_nil?: false
      filter expr(product_id == ^arg(:product_id) and not is_nil(lowest_price))
      prepare build(sort: [date: :desc], limit: 1)
    end

    read :on_dates do
      description "The stored days of one product, of the given days."
      argument :product_id, :uuid, allow_nil?: false
      argument :dates, {:array, :date}, allow_nil?: false
      filter expr(product_id == ^arg(:product_id) and date in ^arg(:dates))
    end

    update :clear_shop_price do
      description """
      Removes the day's shop price, as on a day no shop had the product, and
      keeps the Cardmarket trend the catalogue import wrote.
      """

      change set_attribute(:lowest_price, nil)
      change set_attribute(:shops_in_stock, 0)
    end

    read :history do
      argument :product_id, :uuid, allow_nil?: false
      argument :since, :date, allow_nil?: false
      filter expr(product_id == ^arg(:product_id) and date >= ^arg(:since))
      prepare build(sort: [date: :asc])
    end

    read :histories do
      description "The daily prices of several products since a date, for list verdicts."
      argument :product_ids, {:array, :uuid}, allow_nil?: false
      argument :since, :date, allow_nil?: false
      filter expr(product_id in ^arg(:product_ids) and date >= ^arg(:since))
    end
  end

  validations do
    validate compare(:lowest_price, greater_than: 0)
    validate compare(:shops_in_stock, greater_than_or_equal_to: 0)
  end

  attributes do
    uuid_primary_key :id
    attribute :date, :date, allow_nil?: false, public?: true
    attribute :lowest_price, :decimal, public?: true
    attribute :shops_in_stock, :integer, allow_nil?: false, default: 0, public?: true
    attribute :cardmarket_trend, :decimal, public?: true
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :product, TcgCheap.Sealed.Product, allow_nil?: false, public?: true
  end

  identities do
    identity :product_day, [:product_id, :date]
  end
end
