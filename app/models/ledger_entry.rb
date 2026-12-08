# One leg of a money movement: a debit or a credit of the movement's amount
# on one wallet. Every WalletTransaction writes exactly one of each, so total
# debits always equal total credits across the whole ledger.
#
# Written only by WalletTransaction#post_to_ledger!, and never changed after.
class LedgerEntry < ApplicationRecord
  belongs_to :wallet_transaction, inverse_of: :ledger_entries
  belongs_to :wallet, inverse_of: :ledger_entries

  enum :direction, { debit: "debit", credit: "credit" }, validate: true

  validates :amount, numericality: { greater_than: 0 }

  def readonly?
    persisted? || super
  end
end
