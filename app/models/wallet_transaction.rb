# One money movement. The STI subclass says which kind:
#
#   Credit   (deposit)   money enters a wallet from outside: no source wallet
#   Debit    (withdraw)  money leaves a wallet to outside:   no target wallet
#   Transfer             money moves between two wallets:    both, different
#
# Saving a movement posts it to the ledger in the same database transaction:
# one debit leg and one credit leg of the same amount (see #legs). Wallet
# balances are sums of those legs, so they always agree with the history.
#
# Movements are append-only: once saved they can't be changed or deleted,
# here (`readonly?`) or in the database (immutability triggers). A mistake
# is corrected with a new, compensating movement.
class WalletTransaction < ApplicationRecord
  TYPES = %w[Credit Debit Transfer].freeze

  belongs_to :source_wallet, class_name: "Wallet", optional: true, inverse_of: :outgoing_transactions
  belongs_to :target_wallet, class_name: "Wallet", optional: true, inverse_of: :incoming_transactions
  belongs_to :initiated_by, class_name: "User", optional: true
  has_many :ledger_entries, inverse_of: :wallet_transaction, dependent: :restrict_with_exception

  validates :type, inclusion: { in: TYPES, message: "must be one of #{TYPES.to_sentence(last_word_connector: " or ")}" }
  validates :amount, numericality: { greater_than: 0 }
  validate :amount_has_at_most_two_decimal_places
  validates :idempotency_key, presence: true, uniqueness: true, length: { maximum: 255 }
  validates :description, length: { maximum: 255 }
  validate :wallets_are_not_system_wallets
  validate :wallets_share_a_currency
  validate :source_wallet_has_enough_balance

  after_create :post_to_ledger!

  def readonly?
    persisted? || super
  end

  # The two wallets this movement posts to, as [debited, credited].
  def legs
    raise NotImplementedError, "#{self.class.name} must define #legs"
  end

  private
    def post_to_ledger!
      debited, credited = legs
      ledger_entries.create!(wallet: debited, direction: :debit, amount: amount)
      ledger_entries.create!(wallet: credited, direction: :credit, amount: amount)
    end

    # Rails rounds a decimal column to its scale on assignment (10.005
    # becomes 10.01) without complaint. For money that must be an error.
    def amount_has_at_most_two_decimal_places
      raw = amount_before_type_cast
      value = raw.presence && BigDecimal(raw.to_s, exception: false)
      return if value.nil? || value == value.round(2)

      errors.add(:amount, "can have at most 2 decimal places")
    end

    def wallets_are_not_system_wallets
      errors.add(:source_wallet, "can't be a system wallet") if source_wallet&.system?
      errors.add(:target_wallet, "can't be a system wallet") if target_wallet&.system?
    end

    def wallets_share_a_currency
      return unless source_wallet && target_wallet
      return if source_wallet.currency == target_wallet.currency

      errors.add(:target_wallet, "must use the same currency as the source wallet")
    end

    # MoneyMovement runs this under a row lock on the source wallet, so two
    # concurrent movements can't both pass it against the same balance.
    # The :insufficient_funds type lets MoneyMovement tell it apart from
    # other amount errors.
    def source_wallet_has_enough_balance
      return unless source_wallet && amount.is_a?(Numeric) && amount.positive?
      return if source_wallet.balance >= amount

      errors.add(:amount, :insufficient_funds, message: "exceeds the source wallet balance")
    end
end
