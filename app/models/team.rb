# A group of users sharing one team wallet. Members can deposit into it;
# only managers can withdraw or transfer out (enforced from Phase 3).
class Team < ApplicationRecord
  include HasWallet

  has_many :team_memberships, dependent: :destroy
  has_many :users, through: :team_memberships

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
