# A deposit: money enters a wallet from outside the system. Per the brief it
# has no source wallet; the ledger takes the money from the `external`
# system wallet instead.
class Credit < WalletTransaction
  validates :source_wallet, absence: true
  validates :target_wallet, presence: true

  def legs
    [ Wallet.external, target_wallet ]
  end
end
