class CreateTeamMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :team_memberships do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :team, null: false, foreign_key: true
      t.string :role, null: false, default: "member"

      t.timestamps
    end

    add_index :team_memberships, [ :user_id, :team_id ], unique: true
    add_check_constraint :team_memberships, "role IN ('member', 'manager')", name: "team_memberships_role_check"
  end
end
