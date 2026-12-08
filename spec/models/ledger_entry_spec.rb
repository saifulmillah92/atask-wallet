require "rails_helper"

RSpec.describe LedgerEntry do
  let(:leg) { deposit!(create(:user).wallet, 100).ledger_entries.first }

  describe "associations" do
    subject { leg }

    it { is_expected.to belong_to(:wallet_transaction) }
    it { is_expected.to belong_to(:wallet) }
  end

  it { is_expected.to define_enum_for(:direction).with_values(debit: "debit", credit: "credit").backed_by_column_of_type(:string).validating }

  it "can't be updated once saved" do
    expect { leg.update!(amount: 1) }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it "can't be destroyed once saved" do
    expect { leg.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end
end
