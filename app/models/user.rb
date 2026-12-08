# A person who signs in to the API and owns a personal wallet. There is no
# sign-up: users are created by the seeds.
# Admins can act on every wallet; members only on their own and their teams'.
class User < ApplicationRecord
  include HasWallet

  has_many :team_memberships, dependent: :destroy
  has_many :teams, through: :team_memberships
  has_many :sessions, dependent: :destroy

  enum :role, { member: "member", admin: "admin" }, default: :member, validate: true

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true
  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  def password=(password)
    self.password_digest = Password.digest(password)
  end

  def authenticate(password)
    password_digest.present? && Password.matches?(password, password_digest)
  end
end
