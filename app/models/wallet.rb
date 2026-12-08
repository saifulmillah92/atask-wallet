# Holds money for one owner (any model that includes HasWallet), or, for
# system wallets, for the platform itself.
#
# A wallet stores no balance: it is always calculated by summing its ledger
# entries (see #balance).
#
# System wallets have no owner and are identified by `code` instead. The only
# one is `external`: the other side of every deposit (money entering the
# system) and every withdrawal (money leaving it).
class Wallet < ApplicationRecord
  EXTERNAL_CODE = "external".freeze

  belongs_to :owner, polymorphic: true, optional: true, inverse_of: :wallet
  has_many :ledger_entries, inverse_of: :wallet, dependent: :restrict_with_exception
  has_many :outgoing_transactions, class_name: "WalletTransaction", foreign_key: :source_wallet_id,
    inverse_of: :source_wallet, dependent: :restrict_with_exception
  has_many :incoming_transactions, class_name: "WalletTransaction", foreign_key: :target_wallet_id,
    inverse_of: :target_wallet, dependent: :restrict_with_exception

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
  #
  # When the other process commits between our lookup and our insert, the
  # model's uniqueness validation sees its row and fails before the database
  # does, so that case is rescued here too.
  def self.external
    find_by(code: EXTERNAL_CODE) || create_or_find_by!(code: EXTERNAL_CODE)
  rescue ActiveRecord::RecordInvalid => error
    raise unless error.record.errors.of_kind?(:code, :taken)

    find_by!(code: EXTERNAL_CODE)
  end

  # Always calculated from the ledger, never stored. Credits add money to an
  # owned wallet and debits remove it. The external wallet reads the other
  # way round, so its balance is the total money held in the system.
  def balance
    signed = ledger_entries.sum(Arel.sql("CASE WHEN direction = 'credit' THEN amount ELSE -amount END")).to_d
    system? ? -signed : signed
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
