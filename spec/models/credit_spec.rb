require "rails_helper"

RSpec.describe Credit do
  let(:wallet) { create(:user).wallet }

  def build_credit(**attributes)
    described_class.new(amount: 100, idempotency_key: SecureRandom.uuid, **attributes)
  end

  it "needs a target wallet" do
    credit = build_credit

    expect(credit).not_to be_valid
    expect(credit.errors[:target_wallet]).to include("can't be blank")
  end

  it "must not have a source wallet (money comes from outside the system)" do
    credit = build_credit(target_wallet: wallet, source_wallet: create(:user).wallet)

    expect(credit).not_to be_valid
    expect(credit.errors[:source_wallet]).to include("must be blank")
  end

  it "debits the external wallet and credits the target" do
    credit = deposit!(wallet, 100)

    expect(credit.ledger_entries.debit.sole.wallet).to eq(Wallet.external)
    expect(credit.ledger_entries.credit.sole.wallet).to eq(wallet)
  end

  it "adds the amount to the target balance" do
    expect { deposit!(wallet, 100) }.to change(wallet, :balance).from(0).to(100)
  end

  it "needs no balance anywhere" do
    expect(build_credit(target_wallet: wallet)).to be_valid
  end
end
