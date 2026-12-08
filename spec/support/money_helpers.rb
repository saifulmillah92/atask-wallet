# Money records are created only through these helpers, never factories, so
# every spec builds them the way the app does: through the STI models, with
# their validations and ledger posting. (From Phase 3 they will go through
# MoneyMovement.)
module MoneyHelpers
  def deposit!(wallet, amount, **attributes)
    Credit.create!(target_wallet: wallet, amount: amount, idempotency_key: SecureRandom.uuid, **attributes)
  end

  def withdraw!(wallet, amount, **attributes)
    Debit.create!(source_wallet: wallet, amount: amount, idempotency_key: SecureRandom.uuid, **attributes)
  end

  def transfer!(from, to, amount, **attributes)
    Transfer.create!(source_wallet: from, target_wallet: to, amount: amount, idempotency_key: SecureRandom.uuid, **attributes)
  end
end

RSpec.configure do |config|
  config.include MoneyHelpers
end
