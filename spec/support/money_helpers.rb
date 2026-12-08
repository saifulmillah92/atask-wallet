# Money records are created only through these helpers, never factories, so
# every spec builds them the way the app does: through MoneyMovement, with
# the policy, locks, validations and ledger posting. The actor defaults to
# an admin, who may move any wallet's money; pass `actor:` to test the policy.
module MoneyHelpers
  def deposit!(wallet, amount, **options)
    move!(:credit, target: wallet, amount: amount, **options)
  end

  def withdraw!(wallet, amount, **options)
    move!(:debit, source: wallet, amount: amount, **options)
  end

  def transfer!(from, to, amount, **options)
    move!(:transfer, source: from, target: to, amount: amount, **options)
  end

  def money_admin
    @money_admin ||= create(:user, :admin)
  end

  # The double-entry invariants: every movement has exactly two entries, and
  # total debits equal total credits.
  def expect_balanced_ledger
    expect(LedgerEntry.group(:wallet_transaction_id).count.values).to all(eq(2))
    expect(LedgerEntry.count).to eq(2 * WalletTransaction.count)
    expect(LedgerEntry.debit.sum(:amount)).to eq(LedgerEntry.credit.sum(:amount))
  end

  private
    def move!(type, actor: money_admin, idempotency_key: SecureRandom.uuid, **options)
      MoneyMovement.call(type: type, actor: actor, idempotency_key: idempotency_key, **options)
    end
end

RSpec.configure do |config|
  config.include MoneyHelpers
end
