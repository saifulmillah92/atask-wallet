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

  it "posts the demo money through MoneyMovement, with a healthy ledger" do
    seed
    wallet = ->(email) { User.find_by(email: email).wallet }

    expect(wallet["alice@example.com"].balance).to eq(750_000)
    expect(wallet["bob@example.com"].balance).to eq(450_000)
    expect(Team.find_by(name: "Engineering").wallet.balance).to eq(250_000)
    expect(Wallet.external.balance).to eq(1_450_000)
    expect_balanced_ledger
  end

  # A database built from db/schema.rb has no triggers, so the seeds must put
  # them back. DDL is transactional in PostgreSQL: the drop is rolled back
  # after this example like any other change.
  it "installs the ledger immutability triggers" do
    connection = ActiveRecord::Base.connection
    connection.execute("DROP TRIGGER wallet_transactions_immutable ON wallet_transactions")
    connection.execute("DROP TRIGGER ledger_entries_immutable ON ledger_entries")

    seed

    triggers = connection.select_values("SELECT tgname FROM pg_trigger WHERE NOT tgisinternal")
    expect(triggers).to include("wallet_transactions_immutable", "ledger_entries_immutable")
  end

  it "can run again without creating duplicates" do
    seed

    expect { seed }.not_to change { [ User.count, Team.count, TeamMembership.count, Stock.count, Wallet.count, WalletTransaction.count ] }
  end
end
