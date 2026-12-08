# Demo data for development. Idempotent: safe to run any number of times.
# There is no sign-up, so these are the users you sign in as (passwords are
# added in Phase 4). Every User, Team and Stock gets its wallet automatically.

ActiveRecord::Base.transaction do
  Wallet.external

  admin = User.find_or_create_by!(email: "admin@example.com") do |user|
    user.name = "Ada Admin"
    user.role = :admin
  end

  alice = User.find_or_create_by!(email: "alice@example.com") { |user| user.name = "Alice Manager" }
  bob = User.find_or_create_by!(email: "bob@example.com") { |user| user.name = "Bob Member" }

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

  puts "Seeded #{User.count} users (admin: #{admin.email}), #{Team.count} team, " \
       "#{Stock.count} stocks and #{Wallet.count} wallets."
end
