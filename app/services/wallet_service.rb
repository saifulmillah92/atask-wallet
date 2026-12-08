# Reads wallets and their movements for a signed-in user. Every read checks
# WalletPolicy first and raises ApiError::Forbidden when it refuses.
#
#   service = WalletService.new(current_user)
#   service.find(id)
#   entries, total = service.history(id, page: 1, per_page: 20)
#   service.find_transaction(id)
class WalletService
  def initialize(user)
    @policy = WalletPolicy.new(user)
  end

  def find(id)
    Wallet.includes(:owner).find(id).tap { |wallet| policy.view!(wallet) }
  end

  # One page of the wallet's ledger entries, newest first, and the total
  # number of entries. Each entry carries a `running_balance`: the wallet's
  # balance right after it.
  def history(id, page:, per_page:)
    wallet = find(id)
    entries = LedgerEntry.from(with_running_balance(wallet), :ledger_entries)
      .includes(:wallet_transaction).strict_loading.order(id: :desc).limit(per_page).offset((page - 1) * per_page)

    [ entries, wallet.ledger_entries.count ]
  end

  def find_transaction(id)
    WalletTransaction.find(id).tap { |movement| policy.view_transaction!(movement) }
  end

  private
    attr_reader :policy

    # The running total over all of the wallet's entries, oldest first, so
    # every page shows true balances. Same sign flip as Wallet#balance.
    def with_running_balance(wallet)
      sign = wallet.system? ? -1 : 1
      wallet.ledger_entries.select(<<~SQL.squish)
        ledger_entries.*,
        #{sign} * SUM(CASE WHEN direction = 'credit' THEN amount ELSE -amount END) OVER (ORDER BY id) AS running_balance
      SQL
    end
end
