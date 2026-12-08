require "rails_helper"

RSpec.describe WalletPolicy do
  let(:user) { create(:user) }
  let(:policy) { described_class.new(user) }

  def allows(wallet)
    [ policy.deposit?(wallet), policy.withdraw?(wallet) ]
  end

  it "lets a user deposit into and withdraw from their own wallet" do
    expect(allows(user.wallet)).to eq([ true, true ])
  end

  it "lets a user do neither on another user's wallet (they can only send it a transfer)" do
    expect(allows(create(:user).wallet)).to eq([ false, false ])
  end

  describe "a team wallet" do
    let(:team) { create(:team) }

    it "lets any member deposit, but not withdraw" do
      create(:team_membership, user: user, team: team)

      expect(allows(team.wallet)).to eq([ true, false ])
    end

    it "lets a manager deposit and withdraw" do
      create(:team_membership, :manager, user: user, team: team)

      expect(allows(team.wallet)).to eq([ true, true ])
    end

    it "lets a manager of another team do neither" do
      create(:team_membership, :manager, user: user, team: create(:team))

      expect(allows(team.wallet)).to eq([ false, false ])
    end

    it "lets a non-member do neither" do
      expect(allows(team.wallet)).to eq([ false, false ])
    end
  end

  it "lets only admins touch a stock wallet" do
    stock_wallet = create(:stock).wallet

    expect(allows(stock_wallet)).to eq([ false, false ])
    expect(described_class.new(create(:user, :admin)).deposit?(stock_wallet)).to be(true)
    expect(described_class.new(create(:user, :admin)).withdraw?(stock_wallet)).to be(true)
  end

  it "lets an admin act on every owned wallet" do
    admin = described_class.new(create(:user, :admin))
    wallets = [ create(:user).wallet, create(:team).wallet, create(:stock).wallet ]

    expect(wallets.map { |wallet| [ admin.deposit?(wallet), admin.withdraw?(wallet) ] }).to all(eq([ true, true ]))
  end
end
