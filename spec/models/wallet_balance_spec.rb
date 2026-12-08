require "rails_helper"

RSpec.describe "Wallet#balance" do
  let(:alice) { create(:user).wallet }
  let(:bob) { create(:user).wallet }

  it "is zero for a new wallet" do
    expect(alice.balance).to eq(0)
  end

  it "is calculated from the ledger, not stored" do
    expect(Wallet.column_names).not_to include("balance")
  end

  it "keeps cents exact" do
    deposit!(alice, "0.10")
    deposit!(alice, "0.20")

    expect(alice.balance).to eq(BigDecimal("0.30"))
  end

  # The walkthrough from the TSD: deposit 100, transfer 30, withdraw 10.
  context "after a deposit, a transfer and a withdrawal" do
    before do
      deposit!(alice, 100)
      transfer!(alice, bob, 30)
      withdraw!(bob, 10)
    end

    it "gives each wallet its own balance" do
      expect(alice.balance).to eq(70)
      expect(bob.balance).to eq(20)
    end

    it "makes the external wallet the total money held in the system" do
      expect(Wallet.external.balance).to eq(90)
      expect(Wallet.external.balance).to eq(alice.balance + bob.balance)
    end

    it "keeps total debits equal to total credits" do
      expect(LedgerEntry.debit.sum(:amount)).to eq(LedgerEntry.credit.sum(:amount))
    end

    it "writes two legs per movement" do
      expect(LedgerEntry.count).to eq(2 * WalletTransaction.count)
    end
  end
end
