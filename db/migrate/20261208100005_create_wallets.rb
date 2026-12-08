class CreateWallets < ActiveRecord::Migration[8.1]
  def change
    create_table :wallets do |t|
      # Polymorphic so any model (User, Team, Stock, or a future one) can own
      # a wallet. Null only for system wallets, which carry a `code` instead.
      t.references :owner, polymorphic: true, null: true, index: false
      t.string :code
      t.string :currency, null: false, default: "IDR", limit: 3

      t.timestamps
    end

    # One wallet per owner, and one system wallet per code.
    add_index :wallets, [ :owner_type, :owner_id ], unique: true, where: "owner_id IS NOT NULL",
      name: "index_wallets_on_owner"
    add_index :wallets, :code, unique: true, where: "owner_id IS NULL",
      name: "index_wallets_on_system_code"

    # owner_type and owner_id are set together or not at all...
    add_check_constraint :wallets, "(owner_type IS NULL) = (owner_id IS NULL)",
      name: "wallets_owner_complete"
    # An empty string is not NULL, so it would slip past the check above.
    add_check_constraint :wallets, "owner_type <> ''", name: "wallets_owner_type_not_blank"
    # ...and a wallet has exactly one of: an owner, or a system code.
    add_check_constraint :wallets, "(owner_id IS NULL) = (code IS NOT NULL)",
      name: "wallets_owner_or_code"
    add_check_constraint :wallets, "currency ~ '^[A-Z]{3}$'", name: "wallets_currency_format"
  end
end
