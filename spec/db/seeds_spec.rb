require "rails_helper"

RSpec.describe "db/seeds.rb" do
  before { allow($stdout).to receive(:write) } # keep the seed summary out of the spec output

  def seed = Rails.application.load_seed

  it "creates the demo users, team, stocks and every wallet" do
    seed

    expect(User.pluck(:email)).to contain_exactly("admin@example.com", "alice@example.com", "bob@example.com")
    expect(User.find_by(email: "admin@example.com")).to be_admin
    expect(Team.find_by(name: "Engineering").team_memberships.manager.map(&:user).map(&:email))
      .to eq([ "alice@example.com" ])
    expect(Stock.pluck(:symbol)).to contain_exactly("TCS", "INFY", "RELIANCE")
    expect(Wallet.count).to eq(User.count + Team.count + Stock.count + 1)
    expect(Wallet.external).to be_persisted
  end

  it "can run again without creating duplicates" do
    seed

    expect { seed }.not_to change { [ User.count, Team.count, TeamMembership.count, Stock.count, Wallet.count ] }
  end
end
