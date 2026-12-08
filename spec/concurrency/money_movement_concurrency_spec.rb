require "rails_helper"

# Real parallel threads against PostgreSQL, each on its own connection.
# Transactional tests are off for this file: every thread must see the
# others' committed rows and really wait on their row locks. The tables are
# emptied after each example instead.
RSpec.describe "MoneyMovement under concurrency" do
  self.use_transactional_tests = false

  after do
    connection = ActiveRecord::Base.connection
    connection.truncate_tables(*(connection.tables - %w[schema_migrations ar_internal_metadata]))
  end

  # Starts `count` threads, releases them at the same instant, and returns
  # what each block returned (or the class of the error it raised).
  def in_parallel(count)
    start = Concurrent::CountDownLatch.new(1)
    threads = Array.new(count) do |index|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          start.wait
          yield index
        rescue StandardError => error
          error.class
        end
      end
    end
    start.count_down
    threads.map(&:value)
  end

  before { money_admin } # created once, before the threads share it

  it "lets exactly 5 of 10 parallel withdrawals of 100 through a balance of 500" do
    wallet = create(:user).wallet
    deposit!(wallet, 500)

    results = in_parallel(10) { withdraw!(wallet, 100) && :ok }

    expect(results.tally).to eq(ok: 5, ApiError::InsufficientFunds => 5)
    expect(wallet.balance).to eq(0)
    expect_balanced_ledger
  end

  it "finishes transfers in opposite directions without deadlocking" do
    a = create(:user).wallet
    b = create(:user).wallet
    deposit!(a, 1000)
    deposit!(b, 1000)

    results = in_parallel(20) { |index| (index.even? ? transfer!(a, b, 10) : transfer!(b, a, 10)) && :ok }

    expect(results).to all(eq(:ok))
    expect([ a.balance, b.balance ]).to eq([ 1000, 1000 ])
    expect_balanced_ledger
  end

  it "creates the external wallet only once when the first requests arrive together" do
    ids = in_parallel(15) { Wallet.external.id }

    expect(ids).to all(be_a(Integer))
    expect(ids.uniq.size).to eq(1)
    expect(Wallet.where(owner_id: nil).count).to eq(1)
  end

  it "moves money once when the same request arrives 10 times at once" do
    wallet = create(:user).wallet

    results = in_parallel(10) { deposit!(wallet, 50, idempotency_key: "same-request").id }

    expect(results.uniq.size).to eq(1)
    expect(results.first).to be_a(Integer)
    expect(WalletTransaction.count).to eq(1)
    expect(wallet.balance).to eq(50)
    expect_balanced_ledger
  end
end
