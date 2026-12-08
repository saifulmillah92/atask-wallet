require "rails_helper"

# Rules shared by Credit, Debit and Transfer. Each subclass has its own spec
# for its wallet rules and legs.
RSpec.describe WalletTransaction do
  let(:wallet) { create(:user).wallet }

  def credit(**attributes)
    Credit.new(target_wallet: wallet, amount: 100, idempotency_key: SecureRandom.uuid, **attributes)
  end

  describe "associations" do
    subject { described_class.new }

    it { is_expected.to belong_to(:source_wallet).class_name("Wallet").optional }
    it { is_expected.to belong_to(:target_wallet).class_name("Wallet").optional }
    it { is_expected.to belong_to(:initiated_by).class_name("User").optional }
    it { is_expected.to have_many(:ledger_entries).dependent(:restrict_with_exception) }
  end

  describe "type" do
    it "must be one of the STI subclasses" do
      movement = described_class.new(amount: 1, idempotency_key: "k")

      expect(movement).not_to be_valid
      expect(movement.errors[:type]).to include("must be one of Credit, Debit or Transfer")
    end

    it "loads each row as its subclass" do
      id = deposit!(wallet, 100).id

      expect(described_class.find(id)).to be_a(Credit)
    end
  end

  describe "amount" do
    it "must be greater than zero" do
      expect(credit(amount: 0)).not_to be_valid
      expect(credit(amount: -5)).not_to be_valid
    end

    it "accepts up to two decimal places" do
      expect(credit(amount: "10.25")).to be_valid
    end

    it "rejects more than two decimal places instead of rounding them away" do
      movement = credit(amount: "10.005")

      expect(movement).not_to be_valid
      expect(movement.errors[:amount]).to include("can have at most 2 decimal places")
    end

    it "rejects text that is not a number" do
      expect(credit(amount: "ten")).not_to be_valid
    end
  end

  describe "idempotency_key" do
    it "is required" do
      expect(credit(idempotency_key: nil)).not_to be_valid
    end

    it "must be unique" do
      deposit!(wallet, 10, idempotency_key: "same-key")

      expect(credit(idempotency_key: "same-key")).not_to be_valid
    end
  end

  it "limits the description to 255 characters" do
    expect(credit(description: "x" * 256)).not_to be_valid
  end

  it "rejects a system wallet as source or target" do
    movement = credit(target_wallet: Wallet.external)

    expect(movement).not_to be_valid
    expect(movement.errors[:target_wallet]).to include("can't be a system wallet")
  end

  describe "posting to the ledger" do
    it "writes one debit and one credit leg of the full amount" do
      movement = deposit!(wallet, 100)

      expect(movement.ledger_entries.map { |leg| [ leg.direction, leg.amount ] })
        .to contain_exactly([ "debit", 100 ], [ "credit", 100 ])
    end

    it "saves nothing at all when a leg can't be written" do
      allow(LedgerEntry).to receive(:new).and_wrap_original do |original, *args, **kwargs|
        original.call(*args, **kwargs).tap { |leg| leg.amount = 0 if leg.credit? }
      end

      expect { deposit!(wallet, 100) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(described_class.count).to eq(0)
      expect(LedgerEntry.count).to eq(0)
    end
  end

  describe "immutability" do
    let(:movement) { deposit!(wallet, 100) }

    it "can't be updated once saved" do
      expect { movement.update!(amount: 999) }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end

    it "can't be destroyed once saved" do
      # Its ledger legs block the delete first (restrict_with_exception);
      # readonly? and the database trigger would stop it after that.
      expect { movement.destroy! }.to raise_error(ActiveRecord::DeleteRestrictionError)
      expect(described_class.exists?(movement.id)).to be(true)
    end
  end
end
