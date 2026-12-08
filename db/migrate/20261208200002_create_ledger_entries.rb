class CreateLedgerEntries < ActiveRecord::Migration[8.1]
  def change
    # Double-entry legs: every wallet_transaction writes exactly one debit and
    # one credit of its amount. A wallet's balance is the sum of its legs.
    create_table :ledger_entries do |t|
      t.references :wallet_transaction, null: false, foreign_key: true
      t.references :wallet, null: false, foreign_key: true, index: false
      t.string :direction, null: false
      t.decimal :amount, precision: 20, scale: 2, null: false

      t.datetime :created_at, null: false
    end

    # Balance queries sum one wallet's legs; this keeps them index-only.
    add_index :ledger_entries, [ :wallet_id, :direction ], include: :amount
    # A transaction has at most one leg in each direction.
    add_index :ledger_entries, [ :wallet_transaction_id, :direction ], unique: true,
      name: "index_ledger_entries_one_leg_per_direction"

    add_check_constraint :ledger_entries, "amount > 0", name: "ledger_entries_amount_positive"
    add_check_constraint :ledger_entries, "direction IN ('debit', 'credit')", name: "ledger_entries_direction_check"
  end
end
