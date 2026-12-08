# Holds money for one owner (any model that includes HasWallet), or, for
# system wallets, for the platform itself.
#
# A wallet stores no balance. From Phase 2 the balance is always calculated
# by summing its transaction records.
#
# System wallets have no owner and are identified by `code` instead. The only
# one is `external`: the other side of every deposit (money entering the
# system) and every withdrawal (money leaving it).
class Wallet < ApplicationRecord
  EXTERNAL_CODE = "external".freeze

  belongs_to :owner, polymorphic: true, optional: true, inverse_of: :wallet

  validates :currency, presence: true, format: { with: /\A[A-Z]{3}\z/ }
  validates :code, presence: true, uniqueness: true, if: :system?
  validates :code, absence: true, unless: :system?

  # An owned wallet must point at a real record of a model that holds
  # wallets. The database can't check this one: a polymorphic owner has no
  # foreign key, so a missing or deleted owner would otherwise go unnoticed.
  validate :owner_type_must_hold_wallets, unless: :system?
  validates :owner, presence: true, unless: -> { system? || errors.include?(:owner_type) }
  validates :owner_id, uniqueness: { scope: :owner_type }, if: :owner_id?

  # The system wallet on the other side of deposits and withdrawals, created
  # on first use. The plain lookup covers the normal case (the uniqueness
  # validation would reject a second create before the database is asked);
  # `create_or_find_by!` covers two processes creating it at the same moment,
  # where the unique index makes one insert fail and that one finds the row.
  def self.external
    find_by(code: EXTERNAL_CODE) || create_or_find_by!(code: EXTERNAL_CODE)
  end

  # No owner at all. Blank counts as missing, so an empty owner_type is never
  # mistaken for a real owner.
  def system?
    owner_type.blank? && owner_id.blank?
  end

  private
    def owner_type_must_hold_wallets
      owner_class = owner_type.presence&.safe_constantize
      return if owner_class.is_a?(Class) && owner_class < ApplicationRecord && owner_class.include?(HasWallet)

      errors.add(:owner_type, "is not a model that holds wallets")
    end
end
