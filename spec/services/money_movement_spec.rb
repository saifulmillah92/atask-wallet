require "rails_helper"

RSpec.describe MoneyMovement do
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }

  def move(type, actor: alice, idempotency_key: SecureRandom.uuid, **options)
    described_class.call(type: type, actor: actor, idempotency_key: idempotency_key, **options)
  end

  describe "posting" do
    it "deposits: one Credit, debited from external, credited to the wallet" do
      credit = move(:credit, target: alice.wallet, amount: 100)

      expect(credit).to be_a(Credit).and be_persisted
      expect(credit.ledger_entries.map { |entry| [ entry.wallet, entry.direction ] })
        .to contain_exactly([ Wallet.external, "debit" ], [ alice.wallet, "credit" ])
      expect(alice.wallet.balance).to eq(100)
    end

    it "withdraws: one Debit, debited from the wallet, credited to external" do
      move(:credit, target: alice.wallet, amount: 100)
      debit = move(:debit, source: alice.wallet, amount: 40)

      expect(debit).to be_a(Debit)
      expect(alice.wallet.balance).to eq(60)
      expect(Wallet.external.balance).to eq(60)
    end

    it "transfers: one Transfer between the two wallets, external untouched" do
      move(:credit, target: alice.wallet, amount: 100)

      expect { move(:transfer, source: alice.wallet, target: bob.wallet, amount: 30) }
        .to change { [ alice.wallet.balance, bob.wallet.balance, Wallet.external.balance ] }
        .from([ 100, 0, 100 ]).to([ 70, 30, 100 ])
    end

    it "records who did it, with the description and metadata" do
      credit = move(:credit, target: alice.wallet, amount: 5, description: "Top-up", metadata: { "channel" => "bank" })

      expect(credit.reload).to have_attributes(initiated_by: alice, description: "Top-up", metadata: { "channel" => "bank" })
    end
  end

  describe "who may move money" do
    it "refuses a withdrawal from someone else's wallet" do
      move(:credit, target: bob.wallet, amount: 50, actor: bob)

      expect { move(:debit, source: bob.wallet, amount: 10) }.to raise_error(ApiError::Forbidden)
      expect(bob.wallet.balance).to eq(50)
    end

    it "refuses a direct deposit into someone else's wallet" do
      expect { move(:credit, target: bob.wallet, amount: 10) }.to raise_error(ApiError::Forbidden)
    end

    it "allows a transfer to anyone's wallet, since receiving needs no permission" do
      move(:credit, target: alice.wallet, amount: 50)

      expect { move(:transfer, source: alice.wallet, target: bob.wallet, amount: 10) }.not_to raise_error
    end

    it "refuses a team member taking money out of the team wallet" do
      team = create(:team)
      create(:team_membership, user: alice, team: team)
      move(:credit, target: team.wallet, amount: 100)

      expect { move(:transfer, source: team.wallet, target: alice.wallet, amount: 10) }.to raise_error(ApiError::Forbidden)
    end

    it "checks the policy before looking at the idempotency key" do
      move(:credit, target: bob.wallet, amount: 50, actor: bob, idempotency_key: "bobs-key")

      expect { move(:credit, target: bob.wallet, amount: 50, idempotency_key: "bobs-key") }.to raise_error(ApiError::Forbidden)
    end
  end

  describe "idempotency" do
    it "returns the original movement when the same request is repeated" do
      first = move(:credit, target: alice.wallet, amount: 100, idempotency_key: "req-1")

      expect { @again = move(:credit, target: alice.wallet, amount: "100.00", idempotency_key: "req-1") }
        .not_to change { [ WalletTransaction.count, LedgerEntry.count ] }
      expect(@again).to eq(first)
      expect(alice.wallet.balance).to eq(100)
    end

    it "raises a conflict when the key is reused for a different movement" do
      move(:credit, target: alice.wallet, amount: 100, idempotency_key: "req-1")

      [
        { type: :credit, target: alice.wallet, amount: 99 },
        { type: :transfer, source: alice.wallet, target: bob.wallet, amount: 100 },
        { type: :debit, source: alice.wallet, amount: 100 }
      ].each do |different|
        expect { move(different.delete(:type), idempotency_key: "req-1", **different) }
          .to raise_error(ApiError::IdempotencyConflict)
      end
    end

    it "raises a conflict when another user reuses the key" do
      admin = create(:user, :admin)
      move(:credit, target: alice.wallet, amount: 100, idempotency_key: "req-1")

      expect { move(:credit, target: alice.wallet, amount: 100, idempotency_key: "req-1", actor: admin) }
        .to raise_error(ApiError::IdempotencyConflict)
    end

    it "replays when the duplicate is only caught by the unique index (a concurrent request won)" do
      original = move(:credit, target: alice.wallet, amount: 100, idempotency_key: "req-1")
      service = described_class.new(type: :credit, target: alice.wallet, amount: 100, idempotency_key: "req-1", actor: alice)
      # Simulate the race: the first replay check runs before the other request commits.
      calls = 0
      allow(service).to receive(:replay).and_wrap_original { |m| (calls += 1) == 1 ? nil : m.call }

      expect(service.call).to eq(original)
    end
  end

  describe "failures" do
    it "raises InsufficientFunds, with details, when the source balance is too low" do
      move(:credit, target: alice.wallet, amount: 10)

      expect { move(:debit, source: alice.wallet, amount: "10.01") }.to raise_error(ApiError::InsufficientFunds) { |error|
        expect(error.to_h).to eq(error: { code: "insufficient_funds", message: "The source wallet balance is too low",
          details: { amount: [ "exceeds the source wallet balance" ] } })
        expect(error.status).to eq(:unprocessable_content)
      }
    end

    it "reports every failed rule, not just the balance, when there is more than one" do
      expect { move(:transfer, source: alice.wallet, target: alice.wallet, amount: 1) }
        .to raise_error(ActiveRecord::RecordInvalid) { |error|
          expect(error.record.errors.attribute_names).to contain_exactly(:target_wallet, :amount)
        }
    end

    it "raises RecordInvalid for other rule violations" do
      move(:credit, target: alice.wallet, amount: 10)

      expect { move(:transfer, source: alice.wallet, target: alice.wallet, amount: 1) }
        .to raise_error(ActiveRecord::RecordInvalid, /must be different from the source wallet/)
      expect { move(:credit, target: alice.wallet, amount: 0) }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "lets a missing wallet fail validation rather than the policy" do
      expect { move(:debit, amount: 1) }.to raise_error(ActiveRecord::RecordInvalid, /Source wallet can't be blank/)
    end

    it "rejects an unknown type or a missing actor" do
      expect { move(:refund, target: alice.wallet, amount: 1) }.to raise_error(ArgumentError, /unknown movement type/)
      expect { move(:credit, target: alice.wallet, amount: 1, actor: nil) }.to raise_error(ArgumentError, /actor/)
    end

    it "saves nothing when the movement fails, without breaking the caller's transaction" do
      ActiveRecord::Base.transaction do
        expect { move(:debit, source: alice.wallet, amount: 1) }.to raise_error(ApiError::InsufficientFunds)
        expect(move(:credit, target: alice.wallet, amount: 5)).to be_persisted
      end

      expect(alice.wallet.balance).to eq(5)
    end
  end

  describe "locking" do
    def lock_queries
      queries = []
      callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("FOR NO KEY UPDATE") }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield }
      queries
    end

    before { move(:credit, target: alice.wallet, amount: 100) }

    it "locks only the source wallet, whose balance is checked" do
      queries = lock_queries do
        move(:transfer, source: alice.wallet, target: bob.wallet, amount: 1)
        move(:debit, source: alice.wallet, amount: 1)
      end

      expect(queries.size).to eq(2)
      expect(queries).to all(match(/FROM "wallets" WHERE "wallets"\."id" = \$1 .*FOR NO KEY UPDATE/))
    end

    it "locks nothing for a deposit, so deposits never queue behind each other" do
      expect(lock_queries { move(:credit, target: alice.wallet, amount: 1) }).to be_empty
    end
  end
end
