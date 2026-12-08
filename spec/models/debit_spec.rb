require "rails_helper"

RSpec.describe Debit do
  let(:wallet) { create(:user).wallet }

  def build_debit(**attributes)
    described_class.new(amount: 40, idempotency_key: SecureRandom.uuid, **attributes)
  end

  it "needs a source wallet" do
    debit = build_debit

    expect(debit).not_to be_valid
    expect(debit.errors[:source_wallet]).to include("can't be blank")
  end

  it "must not have a target wallet (money leaves the system)" do
    deposit!(wallet, 100)
    debit = build_debit(source_wallet: wallet, target_wallet: create(:user).wallet)

    expect(debit).not_to be_valid
    expect(debit.errors[:target_wallet]).to include("must be blank")
  end

  it "debits the source and credits the external wallet" do
    deposit!(wallet, 100)
    debit = withdraw!(wallet, 40)

    expect(debit.ledger_entries.debit.sole.wallet).to eq(wallet)
    expect(debit.ledger_entries.credit.sole.wallet).to eq(Wallet.external)
  end

  it "takes the amount off the source balance" do
    deposit!(wallet, 100)

    expect { withdraw!(wallet, 40) }.to change(wallet, :balance).from(100).to(60)
  end

  it "can withdraw the whole balance" do
    deposit!(wallet, 100)

    expect { withdraw!(wallet, 100) }.to change(wallet, :balance).to(0)
  end

  it "can't withdraw more than the balance" do
    deposit!(wallet, 100)
    debit = build_debit(source_wallet: wallet, amount: "100.01")

    expect(debit).not_to be_valid
    expect(debit.errors[:amount]).to include("exceeds the source wallet balance")
  end
end
