# A wallet with its balance. The caller passes the balance (a SUM over the
# ledger) and loads the owner, so rendering runs no queries.
class WalletOutput < ApplicationOutput
  def initialize(wallet, balance:)
    super(wallet)
    @balance = balance
  end

  def format
    { id: object.id, code: object.code, owner: owner, currency: object.currency, balance: money(@balance) }
  end

  private
    def owner
      object.owner && { type: object.owner_type, id: object.owner_id, name: object.owner.name }
    end
end
