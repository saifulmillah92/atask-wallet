# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_09_100002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "ledger_entries", force: :cascade do |t|
    t.bigint "wallet_transaction_id", null: false
    t.bigint "wallet_id", null: false
    t.string "direction", null: false
    t.decimal "amount", precision: 20, scale: 2, null: false
    t.datetime "created_at", null: false
    t.index ["wallet_id", "direction"], name: "index_ledger_entries_on_wallet_id_and_direction", include: ["amount"]
    t.index ["wallet_transaction_id", "direction"], name: "index_ledger_entries_one_leg_per_direction", unique: true
    t.index ["wallet_transaction_id"], name: "index_ledger_entries_on_wallet_transaction_id"
    t.check_constraint "amount > 0::numeric", name: "ledger_entries_amount_positive"
    t.check_constraint "direction::text = ANY (ARRAY['debit'::character varying, 'credit'::character varying]::text[])", name: "ledger_entries_direction_check"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "token_digest", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_sessions_on_token_digest", unique: true
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "stocks", force: :cascade do |t|
    t.string "symbol", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["symbol"], name: "index_stocks_on_symbol", unique: true
    t.check_constraint "symbol::text = upper(symbol::text)", name: "stocks_symbol_upper_case"
  end

  create_table "team_memberships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "team_id", null: false
    t.string "role", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["team_id"], name: "index_team_memberships_on_team_id"
    t.index ["user_id", "team_id"], name: "index_team_memberships_on_user_id_and_team_id", unique: true
    t.check_constraint "role::text = ANY (ARRAY['member'::character varying, 'manager'::character varying]::text[])", name: "team_memberships_role_check"
  end

  create_table "teams", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_teams_on_lower_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "name", null: false
    t.string "role", default: "member", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "password_digest"
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['member'::character varying, 'admin'::character varying]::text[])", name: "users_role_check"
  end

  create_table "wallet_transactions", force: :cascade do |t|
    t.string "type", null: false
    t.bigint "source_wallet_id"
    t.bigint "target_wallet_id"
    t.decimal "amount", precision: 20, scale: 2, null: false
    t.string "idempotency_key", null: false
    t.string "description"
    t.bigint "initiated_by_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["idempotency_key"], name: "index_wallet_transactions_on_idempotency_key", unique: true
    t.index ["initiated_by_id"], name: "index_wallet_transactions_on_initiated_by_id"
    t.index ["source_wallet_id"], name: "index_wallet_transactions_on_source_wallet_id"
    t.index ["target_wallet_id"], name: "index_wallet_transactions_on_target_wallet_id"
    t.check_constraint "amount > 0::numeric", name: "wallet_transactions_amount_positive"
    t.check_constraint "type::text = 'Credit'::text AND source_wallet_id IS NULL AND target_wallet_id IS NOT NULL OR type::text = 'Debit'::text AND source_wallet_id IS NOT NULL AND target_wallet_id IS NULL OR type::text = 'Transfer'::text AND source_wallet_id IS NOT NULL AND target_wallet_id IS NOT NULL AND source_wallet_id <> target_wallet_id", name: "wallet_transactions_wallets_match_type"
  end

  create_table "wallets", force: :cascade do |t|
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "code"
    t.string "currency", limit: 3, default: "IDR", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_wallets_on_system_code", unique: true, where: "(owner_id IS NULL)"
    t.index ["owner_type", "owner_id"], name: "index_wallets_on_owner", unique: true, where: "(owner_id IS NOT NULL)"
    t.check_constraint "(owner_id IS NULL) = (code IS NOT NULL)", name: "wallets_owner_or_code"
    t.check_constraint "(owner_type IS NULL) = (owner_id IS NULL)", name: "wallets_owner_complete"
    t.check_constraint "currency::text ~ '^[A-Z]{3}$'::text", name: "wallets_currency_format"
    t.check_constraint "owner_type::text <> ''::text", name: "wallets_owner_type_not_blank"
  end

  add_foreign_key "ledger_entries", "wallet_transactions"
  add_foreign_key "ledger_entries", "wallets"
  add_foreign_key "sessions", "users"
  add_foreign_key "team_memberships", "teams"
  add_foreign_key "team_memberships", "users"
  add_foreign_key "wallet_transactions", "users", column: "initiated_by_id"
  add_foreign_key "wallet_transactions", "wallets", column: "source_wallet_id"
  add_foreign_key "wallet_transactions", "wallets", column: "target_wallet_id"
end
