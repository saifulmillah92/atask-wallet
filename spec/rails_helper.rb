require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "webmock/rspec"

Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |f| require f }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.use_transactional_fixtures = true

  # Every example runs in a transaction that is rolled back, so the suite only
  # has to start from empty tables once. This also clears rows that did not
  # come from specs (e.g. seeds loaded by `db:prepare` on a fresh database).
  config.before(:suite) do
    connection = ActiveRecord::Base.connection
    connection.truncate_tables(*connection.tables)
  end
  config.include ActiveSupport::Testing::TimeHelpers
  config.before { Rails.cache.clear } # e.g. the sign-in rate limit counter
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
end
