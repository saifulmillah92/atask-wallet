# Demo data for development. Idempotent: safe to run any number of times.
# There is no sign-up, so these are the users you sign in as, all with the
# password "password". Every User, Team and Stock gets its wallet automatically.

# Database triggers that keep the ledger append-only (see the file for why
# they aren't in a migration).
load Rails.root.join("db/seeders/ledger_immutability.rb")

ActiveRecord::Base.transaction do
  Wallet.external

  admin = User.find_or_create_by!(email: "admin@example.com") do |user|
    user.name = "Ada Admin"
    user.role = :admin
  end

  alice = User.find_or_create_by!(email: "alice@example.com") { |user| user.name = "Alice Manager" }
  bob = User.find_or_create_by!(email: "bob@example.com") { |user| user.name = "Bob Member" }

  [ admin, alice, bob ].each { |user| user.update!(password: "password") unless user.password_digest }

  engineering = Team.find_or_create_by!(name: "Engineering")
  engineering.team_memberships.find_or_create_by!(user: alice) { |membership| membership.role = :manager }
  engineering.team_memberships.find_or_create_by!(user: bob)

  {
    "TCS" => "Tata Consultancy Services",
    "INFY" => "Infosys",
    "RELIANCE" => "Reliance Industries"
  }.each do |symbol, name|
    Stock.find_or_create_by!(symbol: symbol) { |stock| stock.name = name }
  end

  # Demo money, moved the way the app moves it. The fixed idempotency keys
  # make a second seed run replay these instead of posting them again.
  [
    { type: :credit, target: alice.wallet, amount: 1_000_000, key: "seed-deposit-alice" },
    { type: :credit, target: bob.wallet, amount: 500_000, key: "seed-deposit-bob" },
    { type: :transfer, source: alice.wallet, target: engineering.wallet, amount: 250_000, key: "seed-alice-to-engineering" },
    { type: :debit, source: bob.wallet, amount: 50_000, key: "seed-withdraw-bob" }
  ].each do |movement|
    MoneyMovement.call(actor: admin, idempotency_key: movement.delete(:key), description: "Demo data", **movement)
  end

  puts "Seeded #{User.count} users (admin: #{admin.email}), #{Team.count} team, " \
       "#{Stock.count} stocks, #{Wallet.count} wallets and #{WalletTransaction.count} movements."
end
