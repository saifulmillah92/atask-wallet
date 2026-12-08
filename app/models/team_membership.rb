# Links a user to a team, with the role they hold in that team.
class TeamMembership < ApplicationRecord
  belongs_to :user
  belongs_to :team

  enum :role, { member: "member", manager: "manager" }, default: :member, validate: true

  validates :user_id, uniqueness: { scope: :team_id, message: "is already in this team" }
end
