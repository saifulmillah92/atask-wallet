# One movement with its two ledger entries, which the caller passes in.
class TransactionOutput < ApplicationOutput
  def initialize(movement, entries:)
    super(movement)
    @entries = entries
  end

  def format
    {
      id: object.id,
      type: object.type,
      amount: money(object.amount),
      source_wallet_id: object.source_wallet_id,
      target_wallet_id: object.target_wallet_id,
      description: object.description,
      initiated_by_id: object.initiated_by_id,
      created_at: object.created_at,
      entries: @entries.map { |entry| entry_json(entry) }
    }
  end

  private
    def entry_json(entry)
      { wallet_id: entry.wallet_id, direction: entry.direction, amount: money(entry.amount) }
    end
end
