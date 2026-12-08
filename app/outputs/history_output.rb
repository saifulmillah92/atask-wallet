# One page of a wallet's history (WalletService#history): each ledger entry
# with the balance right after it, plus where this page sits.
class HistoryOutput < ApplicationOutput
  def initialize(entries, page:, per_page:, total:)
    super(entries)
    @page = page
    @per_page = per_page
    @total = total
  end

  def format
    { transactions: object.map { |entry| row(entry) }, page: @page, per_page: @per_page, total: @total }
  end

  private
    def row(entry)
      movement = entry.wallet_transaction
      {
        id: movement.id,
        type: movement.type,
        direction: entry.direction,
        amount: money(entry.amount),
        running_balance: money(entry.running_balance),
        description: movement.description,
        created_at: entry.created_at
      }
    end
end
