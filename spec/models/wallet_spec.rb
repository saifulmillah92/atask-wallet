require "rails_helper"

RSpec.describe Wallet do
  describe "an owned wallet" do
    let(:user) { create(:user) }

    it "belongs to its owner and has no code" do
      expect(user.wallet).to have_attributes(owner: user, code: nil, system?: false)
    end

    it "rejects a second wallet for the same owner" do
      second = described_class.new(owner: user)

      expect(second).not_to be_valid
      expect(second.errors[:owner_id]).to include("has already been taken")
    end

    it "rejects a code" do
      user.wallet.code = "anything"

      expect(user.wallet).not_to be_valid
      expect(user.wallet.errors[:code]).to include("must be blank")
    end
  end

  describe "owner integrity" do
    let(:user) { create(:user) }

    it "rejects half an owner reference" do
      wallet = described_class.new(owner_type: "User", owner_id: "")

      expect(wallet).not_to be_system
      expect(wallet).not_to be_valid
      expect(wallet.errors[:owner]).to include("can't be blank")
    end

    it "treats an empty owner_type as no owner, so a code is required" do
      wallet = described_class.new(owner_type: "", owner_id: "")

      expect(wallet).to be_system
      expect(wallet).not_to be_valid
      expect(wallet.errors[:code]).to include("can't be blank")
    end

    it "rejects an empty owner_type paired with an id" do
      wallet = described_class.new(owner_type: "", owner_id: user.id)

      expect(wallet).not_to be_valid
      expect(wallet.errors[:owner_type]).to include("is not a model that holds wallets")
    end

    it "rejects an owner record that does not exist" do
      wallet = described_class.new(owner_type: "User", owner_id: 0)

      expect(wallet).not_to be_valid
      expect(wallet.errors[:owner]).to include("can't be blank")
    end

    it "rejects an owner_type that is not a model" do
      wallet = described_class.new(owner_type: "Kernel", owner_id: user.id)

      expect(wallet).not_to be_valid
      expect(wallet.errors[:owner_type]).to include("is not a model that holds wallets")
    end

    it "rejects a model that does not include HasWallet" do
      membership = create(:team_membership)
      # Assigning `owner: membership` is refused outright (TeamMembership has no
      # :wallet association), so set the columns the way raw input would.
      wallet = described_class.new(owner_type: "TeamMembership", owner_id: membership.id)

      expect(wallet).not_to be_valid
      expect(wallet.errors[:owner_type]).to include("is not a model that holds wallets")
    end

    it "treats an empty owner_id as no owner (integer columns cast \"\" to nil)" do
      expect(described_class.new(owner_id: "").owner_id).to be_nil
    end
  end

  describe "a system wallet" do
    it "requires a code" do
      wallet = described_class.new

      expect(wallet).to be_system
      expect(wallet).not_to be_valid
      expect(wallet.errors[:code]).to include("can't be blank")
    end
  end

  describe "currency" do
    it "defaults to IDR" do
      expect(described_class.new.currency).to eq("IDR")
    end

    it "must be a three-letter upper-case code" do
      wallet = create(:user).wallet

      expect(wallet).to allow_value("USD").for(:currency)
      expect(wallet).not_to allow_value("idr", "RUPIAH", "", nil).for(:currency)
    end
  end

  describe ".external" do
    it "creates the external system wallet on first use" do
      expect { described_class.external }.to change(described_class, :count).by(1)
      expect(described_class.external).to have_attributes(code: "external", owner: nil, system?: true)
    end

    it "returns the same wallet on every later call" do
      first = described_class.external

      expect { 3.times { described_class.external } }.not_to change(described_class, :count)
      expect(described_class.external).to eq(first)
    end

    it "finds the row another process created after the lookup missed" do
      other_process_row = described_class.external
      # Simulate the race: our lookup ran before the other process committed,
      # so it found nothing and our insert hits the unique index.
      allow(described_class).to receive(:find_by).and_return(nil)
      allow(described_class).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)

      expect(described_class.external).to eq(other_process_row)
      expect(described_class.count).to eq(1)
    end
  end
end
