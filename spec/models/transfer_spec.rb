require "rails_helper"

RSpec.describe Transfer do
  let(:from) { create(:user).wallet }
  let(:to) { create(:team).wallet }

  before { deposit!(from, 100) }

  def build_transfer(**attributes)
    described_class.new(amount: 30, idempotency_key: SecureRandom.uuid, **attributes)
  end

  it "needs both wallets" do
    transfer = build_transfer

    expect(transfer).not_to be_valid
    expect(transfer.errors[:source_wallet]).to include("can't be blank")
    expect(transfer.errors[:target_wallet]).to include("can't be blank")
  end

  it "can't move money to the same wallet" do
    transfer = build_transfer(source_wallet: from, target_wallet: from)

    expect(transfer).not_to be_valid
    expect(transfer.errors[:target_wallet]).to include("must be different from the source wallet")
  end

  it "can't move more than the source balance" do
    transfer = build_transfer(source_wallet: from, target_wallet: to, amount: 101)

    expect(transfer).not_to be_valid
    expect(transfer.errors[:amount]).to include("exceeds the source wallet balance")
  end

  it "needs both wallets in the same currency" do
    to.update_column(:currency, "USD")
    transfer = build_transfer(source_wallet: from, target_wallet: to)

    expect(transfer).not_to be_valid
    expect(transfer.errors[:target_wallet]).to include("must use the same currency as the source wallet")
  end

  it "debits the source and credits the target, never touching external" do
    transfer = transfer!(from, to, 30)

    expect(transfer.ledger_entries.debit.sole.wallet).to eq(from)
    expect(transfer.ledger_entries.credit.sole.wallet).to eq(to)
    expect { transfer!(from, to, 1) }.not_to change(Wallet.external, :balance)
  end

  it "moves the amount between the balances" do
    expect { transfer!(from, to, 30) }
      .to change(from, :balance).from(100).to(70)
      .and change(to, :balance).from(0).to(30)
  end

  it "works between any kinds of owners" do
    stock = create(:stock).wallet

    transfer!(from, stock, 10)
    transfer!(stock, to, 4)

    expect([ from.balance, stock.balance, to.balance ]).to eq([ 90, 6, 4 ])
  end
end
