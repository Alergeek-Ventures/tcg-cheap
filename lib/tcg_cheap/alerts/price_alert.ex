defmodule TcgCheap.Alerts.PriceAlert do
  @moduledoc """
  One browser waiting for one product in one market: for a good price, or for
  any shop to have it again when nobody had it (`waits_for`, the state the
  visitor saw). It is deleted once its notification is sent, so an alert never
  repeats, and when its browser's subscription has ended.
  """

  use Ash.Resource,
    otp_app: :tcg_cheap,
    domain: TcgCheap.Alerts,
    data_layer: AshPostgres.DataLayer

  alias TcgCheap.Alerts.WebPush

  postgres do
    table "price_alerts"
    repo TcgCheap.Repo

    references do
      reference :product, on_delete: :delete
    end

    custom_indexes do
      index [:market]
    end
  end

  actions do
    defaults [:read, :destroy]

    create :set do
      accept [:endpoint, :p256dh, :auth, :market, :language, :waits_for, :product_id]
      upsert? true
      upsert_identity :one_per_product
      upsert_fields [:p256dh, :auth, :language, :waits_for]
    end

    read :of_browser do
      argument :endpoint, :string, allow_nil?: false
      argument :market, :string, allow_nil?: false
      argument :product_id, :uuid, allow_nil?: false
      get? true

      filter expr(
               endpoint == ^arg(:endpoint) and market == ^arg(:market) and
                 product_id == ^arg(:product_id)
             )
    end

    read :of_market do
      argument :market, :string, allow_nil?: false
      filter expr(market == ^arg(:market))
      prepare build(sort: [created_at: :asc, id: :asc])
    end
  end

  validations do
    # The server posts to this address, so only a browser's push service may be one.
    validate fn changeset, _context ->
      if WebPush.push_service?(Ash.Changeset.get_attribute(changeset, :endpoint)),
        do: :ok,
        else: {:error, field: :endpoint, message: "is not a browser's push service"}
    end

    validate fn changeset, _context ->
      p256dh = Ash.Changeset.get_attribute(changeset, :p256dh)
      auth = Ash.Changeset.get_attribute(changeset, :auth)

      if WebPush.keys?(p256dh, auth),
        do: :ok,
        else: {:error, field: :p256dh, message: "are not a push subscription's keys"}
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :endpoint, :string do
      allow_nil? false
      sensitive? true
      constraints max_length: 1_000
    end

    attribute :p256dh, :string, allow_nil?: false, sensitive?: true
    attribute :auth, :string, allow_nil?: false, sensitive?: true
    attribute :market, :string, allow_nil?: false
    attribute :language, :string, allow_nil?: false

    attribute :waits_for, :atom do
      allow_nil? false
      constraints one_of: [:good_price, :in_stock]
    end

    create_timestamp :created_at
  end

  relationships do
    belongs_to :product, TcgCheap.Sealed.Product, allow_nil?: false
  end

  identities do
    identity :one_per_product, [:endpoint, :market, :product_id]
  end
end
