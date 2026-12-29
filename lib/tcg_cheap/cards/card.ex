defmodule TcgCheap.Cards.Card do
  @moduledoc """
  One card of an English TCGdex set, with its number and rarity, for the
  list of cards a booster can hold, and its Cardmarket product id, which
  links it to Cardmarket and to its price (`TcgCheap.Cards.Price`).
  Copied from TCGdex by `TcgCheap.Cards.Sync`.
  """

  use Ash.Resource,
    otp_app: :tcg_cheap,
    domain: TcgCheap.Cards,
    data_layer: AshPostgres.DataLayer

  postgres do
    table "sealed_tcgdex_cards"
    repo TcgCheap.Repo

    references do
      reference :tcgdex_set, on_delete: :delete
    end

    # The substring search of `Guide.browse/3`: each word matches a name,
    # a number or the number without leading zeros, which Postgres combines.
    custom_indexes do
      index ["name gin_trgm_ops"], name: "sealed_tcgdex_cards_name_trgm_index", using: "gin"
      index ["number gin_trgm_ops"], name: "sealed_tcgdex_cards_number_trgm_index", using: "gin"
      index ["ltrim(number, '0')"], name: "sealed_tcgdex_cards_number_digits_index"
    end

    custom_statements do
      # ParadeDB full-text index for misspelt card names in `Guide.browse/3`.
      statement :sealed_tcgdex_cards_name_search_index do
        up "CREATE INDEX sealed_tcgdex_cards_name_search_index ON sealed_tcgdex_cards USING paradedb (id, name)"
        down "DROP INDEX sealed_tcgdex_cards_name_search_index"
      end
    end
  end

  actions do
    defaults [:read]

    create :record do
      accept [:tcgdex_set_id, :tcgdex_id, :number, :name, :rarity, :variants, :play_key]
      upsert? true
      upsert_identity :tcgdex_id
      upsert_fields [:number, :name, :rarity, :variants, :play_key, :updated_at]
    end

    create :record_unofficial do
      description """
      Records a card of an unofficial list (`TcgCheap.Cards.Set`'s
      `record_unofficial_cards`) with the Cardmarket product id read from
      Cardmarket's catalogue, as TCGdex has no document for it yet. The list
      is recorded whole, so an id left out clears one recorded before; TCGdex's
      cards keep the id when they replace the list.
      """

      accept [:tcgdex_set_id, :tcgdex_id, :number, :name, :rarity, :variants, :cardmarket_id]
      upsert? true
      upsert_identity :tcgdex_id
      upsert_fields [:number, :name, :rarity, :variants, :cardmarket_id, :updated_at]
    end

    read :cardmarket_due do
      description """
      Cards without a Cardmarket product id never looked up, or looked up
      before `checked_before`, never looked up first, then of the newest sets.
      Cards of an unofficial list wait for TCGdex's, which TCGdex has documents for.
      """

      argument :checked_before, :utc_datetime_usec, allow_nil?: false

      filter expr(
               is_nil(cardmarket_id) and is_nil(tcgdex_set.cards_source_url) and
                 (is_nil(cardmarket_checked_at) or cardmarket_checked_at < ^arg(:checked_before))
             )

      prepare build(
                sort: [
                  cardmarket_checked_at: :asc_nils_first,
                  set_released_on: :desc_nils_last,
                  tcgdex_id: :asc
                ]
              )
    end

    update :record_cardmarket_id do
      description "Records the card's Cardmarket product id (TCGdex's or a checked one), nil when none or unlinked."
      accept [:cardmarket_id]
      change set_attribute(:cardmarket_checked_at, &DateTime.utc_now/0)
    end

    destroy :prune do
      description "Removes a card TCGdex no longer lists in its set."
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :tcgdex_id, :string do
      description "The TCGdex card id, e.g. sv09-011."
      allow_nil? false
      public? true
      constraints max_length: 60
    end

    attribute :number, :string do
      description "The number printed on the card, TCGdex's localId, e.g. 011 or TG05."
      allow_nil? false
      public? true
      constraints max_length: 20
    end

    attribute :name, :string, allow_nil?: false, public?: true, constraints: [max_length: 200]

    attribute :rarity, :string do
      description "TCGdex's rarity, nil when it gives none."
      public? true
      constraints max_length: 60
    end

    attribute :variants, {:array, :string}, public?: true, default: []

    attribute :play_key, :string do
      description """
      Cards of one name with one key play the same: a Pokémon's is made of its
      printed text, a Trainer's or an Energy's is the same for all. Nil in an
      unofficial list and until the set is copied again.
      """

      constraints max_length: 64
    end

    attribute :cardmarket_id, :integer do
      description """
      The Cardmarket product id TCGdex gives the card (or an unofficial list,
      from Cardmarket's catalogue), or the checked one
      (`TcgCheap.Cards.CheckedCardmarketIds`); nil when unknown or when
      TCGdex gives it to another card of the set too.
      """

      public? true
      constraints min: 1
    end

    attribute :cardmarket_checked_at, :utc_datetime_usec do
      description "When TCGdex was last asked for the Cardmarket product id."
      public? true
    end

    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :tcgdex_set, TcgCheap.Cards.Set, allow_nil?: false, public?: true

    has_one :cardmarket_price, TcgCheap.Cards.Price do
      source_attribute :cardmarket_id
      destination_attribute :cardmarket_id
      public? true
    end
  end

  aggregates do
    first :set_released_on, :tcgdex_set, :released_on
  end

  identities do
    identity :tcgdex_id, [:tcgdex_set_id, :tcgdex_id]
  end
end
