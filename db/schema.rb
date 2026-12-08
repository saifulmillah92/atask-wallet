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

ActiveRecord::Schema[8.1].define(version: 2026_12_08_100005) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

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
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
    t.check_constraint "role::text = ANY (ARRAY['member'::character varying, 'admin'::character varying]::text[])", name: "users_role_check"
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

  add_foreign_key "team_memberships", "teams"
  add_foreign_key "team_memberships", "users"
end
