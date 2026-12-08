class CreateWalletTransactions < ActiveRecord::Migration[8.1]
  def change
    # One row per money movement. `type` is the STI class: Credit (deposit),
    # Debit (withdrawal) or Transfer. Each row is posted to the ledger as two
    # ledger_entries (see the next migration).
    create_table :wallet_transactions do |t|
      t.string :type, null: false
      t.references :source_wallet, foreign_key: { to_table: :wallets }
      t.references :target_wallet, foreign_key: { to_table: :wallets }
      t.decimal :amount, precision: 20, scale: 2, null: false
      t.string :idempotency_key, null: false
      t.string :description
      t.references :initiated_by, foreign_key: { to_table: :users }
      t.jsonb :metadata, null: false, default: {}

      t.datetime :created_at, null: false
    end

    add_index :wallet_transactions, :idempotency_key, unique: true

    add_check_constraint :wallet_transactions, "amount > 0", name: "wallet_transactions_amount_positive"
    # The brief's rule: a Credit has no source wallet, a Debit no target
    # wallet, and a Transfer moves money between two different wallets.
    add_check_constraint :wallet_transactions, <<~SQL.squish, name: "wallet_transactions_wallets_match_type"
      (type = 'Credit'   AND source_wallet_id IS NULL     AND target_wallet_id IS NOT NULL) OR
      (type = 'Debit'    AND source_wallet_id IS NOT NULL AND target_wallet_id IS NULL) OR
      (type = 'Transfer' AND source_wallet_id IS NOT NULL AND target_wallet_id IS NOT NULL
                         AND source_wallet_id <> target_wallet_id)
    SQL
  end
end
