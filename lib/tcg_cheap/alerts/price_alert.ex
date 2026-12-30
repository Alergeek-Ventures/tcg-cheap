defmodule TcgCheap.Alerts.PriceAlert do
  @moduledoc """
  One browser waiting for one sealed product or one card in one market: for a
  good price, or for any shop to have it again when nobody had it (`waits_for`,
  the state the visitor saw).

  It lasts until the visitor turns it off or the browser's subscription ends.
  Once its notification is sent it stops `waiting` until that state is over, so
  a good price that stays good is said once; the next one is said again.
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
      reference :card, on_delete: :delete
    end

    custom_indexes do
      index [:market]
    end
  end

  actions do
    defaults [:read, :destroy]

    create :set do
      accept [:endpoint, :p256dh, :auth, :market, :language, :waits_for, :product_id, :card_id]
      upsert? true
      upsert_identity :one_per_item
      upsert_fields [:p256dh, :auth, :language, :waits_for]
    end

    update :notified do
      accept []
      change set_attribute(:waiting, false)
      change set_attribute(:notified_at, &DateTime.utc_now/0)
    end

    update :wait_again do
      accept []
      change set_attribute(:waiting, true)
    end

    read :of_browser do
      argument :endpoint, :string, allow_nil?: false
      argument :market, :string, allow_nil?: false
      filter expr(endpoint == ^arg(:endpoint) and market == ^arg(:market))
    end

    read :of_market do
      argument :market, :string, allow_nil?: false
      filter expr(market == ^arg(:market))
      prepare build(sort: [created_at: :asc, id: :asc])
    end
  end

  validations do
    validate present([:product_id, :card_id], exactly: 1), on: [:create]

    # The server posts to this address, so only a browser's push service may be one.
    validate fn changeset, _context ->
               if WebPush.push_service?(Ash.Changeset.get_attribute(changeset, :endpoint)),
                 do: :ok,
                 else: {:error, field: :endpoint, message: "is not a browser's push service"}
             end,
             on: [:create]

    validate fn changeset, _context ->
               p256dh = Ash.Changeset.get_attribute(changeset, :p256dh)
               auth = Ash.Changeset.get_attribute(changeset, :auth)

               if WebPush.keys?(p256dh, auth),
                 do: :ok,
                 else: {:error, field: :p256dh, message: "are not a push subscription's keys"}
             end,
             on: [:create]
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

    attribute :waiting, :boolean, allow_nil?: false, default: true
    attribute :notified_at, :utc_datetime_usec

    create_timestamp :created_at
  end

  relationships do
    belongs_to :product, TcgCheap.Sealed.Product
    belongs_to :card, TcgCheap.Cards.Card
  end

  identities do
    identity :one_per_item, [:endpoint, :market, :product_id, :card_id], nils_distinct?: false
  end
end
