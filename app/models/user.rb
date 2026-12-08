# A person who signs in to the API (Phase 4) and owns a personal wallet.
# Admins can act on every wallet; members only on their own and their teams'.
class User < ApplicationRecord
  include HasWallet

  has_many :team_memberships, dependent: :destroy
  has_many :teams, through: :team_memberships

  enum :role, { member: "member", admin: "admin" }, default: :member, validate: true

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
end
