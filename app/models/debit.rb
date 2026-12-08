# A withdrawal: money leaves a wallet to outside the system. Per the brief
# it has no target wallet; the ledger gives the money to the `external`
# system wallet instead.
class Debit < WalletTransaction
  validates :source_wallet, presence: true
  validates :target_wallet, absence: true

  def legs
    [ source_wallet, Wallet.external ]
  end
end
