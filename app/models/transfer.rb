# Moves money from one wallet to another, e.g. a user paying their team.
class Transfer < WalletTransaction
  validates :source_wallet, :target_wallet, presence: true
  validate :wallets_differ

  def legs
    [ source_wallet, target_wallet ]
  end

  private
    def wallets_differ
      return unless source_wallet && source_wallet == target_wallet

      errors.add(:target_wallet, "must be different from the source wallet")
    end
end
