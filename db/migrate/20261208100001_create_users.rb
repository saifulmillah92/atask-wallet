class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :name, null: false
      t.string :role, null: false, default: "member"

      t.timestamps
    end

    # Emails are stored lower-cased by the model; the expression index also
    # blocks case-only duplicates written outside it.
    add_index :users, "lower(email)", unique: true, name: "index_users_on_lower_email"
    add_check_constraint :users, "role IN ('member', 'admin')", name: "users_role_check"
  end
end
