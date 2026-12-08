# The test database is built from db/schema.rb, which can't hold the ledger's
# immutability triggers, so install them before any spec runs. Same file
# db/seeds.rb uses in development and production.
RSpec.configure do |config|
  config.before(:suite) do
    load Rails.root.join("db/seeders/ledger_immutability.rb")
  end
end
