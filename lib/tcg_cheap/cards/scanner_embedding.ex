defmodule TcgCheap.Cards.ScannerEmbedding do
  @moduledoc """
  One card's embedding for one version of the scanner's model
  (`TcgCheap.Cards.ScannerModel`): the reference picture's vector, L2-normalised
  and stored as int8 values with the row's scale, so a value is
  `int8 * scale`. A new model writes new rows; old ones stay until a cleanup
  removes them. The browser compares its own embedding with the index these
  rows build (`TcgCheap.Cards.ScannerIndex`).
  """

  use Ash.Resource,
    otp_app: :tcg_cheap,
    domain: TcgCheap.Cards,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "sealed_tcgdex_card_scanner_embeddings"
    repo TcgCheap.Repo

    references do
      reference :card, on_delete: :delete
    end
  end

  actions do
    defaults [:read]

    create :record do
      accept [:card_id, :model, :vector, :scale]
      upsert? true
      upsert_identity :card_model
      upsert_fields [:vector, :scale, :updated_at]
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :model, :string do
      description "The model version (model.json's version) this vector was made with."
      allow_nil? false
      public? true
      constraints max_length: 100
    end

    attribute :vector, :binary do
      description "The L2-normalised embedding as int8 values; a value is int8 * scale."
      allow_nil? false
      public? true
    end

    attribute :scale, :float do
      description "The row's scale: the largest absolute value divided by 127."
      allow_nil? false
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :card, TcgCheap.Cards.Card, allow_nil?: false, public?: true
  end

  identities do
    identity :card_model, [:card_id, :model]
  end
end
