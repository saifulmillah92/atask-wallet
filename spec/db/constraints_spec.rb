require "rails_helper"

# The database enforces the same rules as the models, so bad rows are
# rejected even when written without Rails (raw SQL, bulk imports, a bug).
# Each example inserts with plain SQL, skipping validations, callbacks and
# `normalizes`.
RSpec.describe "Database constraints" do
  def insert(model, **attributes)
    timestamps = %w[created_at updated_at].intersection(model.column_names).index_with { Time.current }
    attributes = timestamps.symbolize_keys.merge(attributes)
    sql = model.sanitize_sql_array([
      "INSERT INTO #{model.table_name} (#{attributes.keys.join(", ")}) VALUES (?)", attributes.values
    ])
    model.connection.execute(sql)
  end

  describe "wallets" do
    let(:user) { create(:user) }

    it "allows one wallet per owner" do
      expect { insert(Wallet, owner_type: "User", owner_id: user.id) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "allows one system wallet per code" do
      Wallet.external

      expect { insert(Wallet, code: "external") }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects a wallet with both an owner and a code" do
      other = create(:team)
      other.wallet.delete

      expect { insert(Wallet, owner_type: "Team", owner_id: other.id, code: "external") }
        .to raise_error(ActiveRecord::CheckViolation, /wallets_owner_or_code/)
    end

    it "rejects a wallet with neither an owner nor a code" do
      expect { insert(Wallet, currency: "IDR") }
        .to raise_error(ActiveRecord::CheckViolation, /wallets_owner_or_code/)
    end

    it "rejects half an owner reference" do
      expect { insert(Wallet, owner_type: "User", code: "half") }
        .to raise_error(ActiveRecord::CheckViolation, /wallets_owner_complete/)
    end

    it "rejects an empty owner_type, which is not NULL and would pass the pairing check" do
      expect { insert(Wallet, owner_type: "", owner_id: user.id) }
        .to raise_error(ActiveRecord::CheckViolation, /wallets_owner_type_not_blank/)
    end

    it "rejects a malformed currency" do
      expect { insert(Wallet, code: "fx", currency: "idr") }
        .to raise_error(ActiveRecord::CheckViolation, /wallets_currency_format/)
    end
  end

  describe "users" do
    it "rejects an unknown role" do
      expect { insert(User, email: "x@example.com", name: "X", role: "owner") }
        .to raise_error(ActiveRecord::CheckViolation, /users_role_check/)
    end

    it "rejects an email that differs only in case" do
      create(:user, email: "ada@example.com")

      expect { insert(User, email: "ADA@example.com", name: "Ada") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "teams" do
    it "rejects a name that differs only in case" do
      create(:team, name: "Engineering")

      expect { insert(Team, name: "ENGINEERING") }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "team memberships" do
    let(:membership) { create(:team_membership) }

    it "rejects the same user twice in one team" do
      expect { insert(TeamMembership, user_id: membership.user_id, team_id: membership.team_id) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects an unknown role" do
      expect { insert(TeamMembership, user_id: create(:user).id, team_id: membership.team_id, role: "owner") }
        .to raise_error(ActiveRecord::CheckViolation, /team_memberships_role_check/)
    end

    it "rejects a membership for a user that does not exist" do
      expect { insert(TeamMembership, user_id: 0, team_id: membership.team_id) }
        .to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  describe "wallet transactions" do
    let(:alice) { create(:user).wallet }
    let(:bob) { create(:user).wallet }

    def movement(type, source: nil, target: nil, amount: 10)
      insert(WalletTransaction, type: type, source_wallet_id: source&.id, target_wallet_id: target&.id,
        amount: amount, idempotency_key: SecureRandom.uuid)
    end

    it "accepts the three valid shapes" do
      expect { movement("Credit", target: alice) }.not_to raise_error
      expect { movement("Debit", source: alice) }.not_to raise_error
      expect { movement("Transfer", source: alice, target: bob) }.not_to raise_error
    end

    {
      "a Credit with a source wallet" => [ "Credit", { source: :alice, target: :bob } ],
      "a Credit without a target wallet" => [ "Credit", {} ],
      "a Debit with a target wallet" => [ "Debit", { source: :alice, target: :bob } ],
      "a Debit without a source wallet" => [ "Debit", {} ],
      "a Transfer without a target wallet" => [ "Transfer", { source: :alice } ],
      "a Transfer to the same wallet" => [ "Transfer", { source: :alice, target: :alice } ],
      "an unknown type" => [ "Refund", { source: :alice, target: :bob } ]
    }.each do |description, (type, wallets)|
      it "rejects #{description}" do
        expect { movement(type, **wallets.transform_values { |name| public_send(name) }) }
          .to raise_error(ActiveRecord::CheckViolation, /wallet_transactions_wallets_match_type/)
      end
    end

    it "rejects a zero or negative amount" do
      expect { movement("Credit", target: alice, amount: 0) }
        .to raise_error(ActiveRecord::CheckViolation, /wallet_transactions_amount_positive/)
    end

    it "rejects a reused idempotency key" do
      insert(WalletTransaction, type: "Credit", target_wallet_id: alice.id, amount: 1, idempotency_key: "k")

      expect { insert(WalletTransaction, type: "Credit", target_wallet_id: alice.id, amount: 1, idempotency_key: "k") }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "rejects a wallet that does not exist" do
      expect { insert(WalletTransaction, type: "Credit", target_wallet_id: 0, amount: 1, idempotency_key: "k") }
        .to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end

  describe "ledger entries" do
    let(:transaction_id) { deposit!(create(:user).wallet, 10).id }

    it "rejects an unknown direction" do
      expect { insert(LedgerEntry, wallet_transaction_id: transaction_id, wallet_id: Wallet.external.id, direction: "sideways", amount: 1) }
        .to raise_error(ActiveRecord::CheckViolation, /ledger_entries_direction_check/)
    end

    it "rejects a zero amount" do
      expect { insert(LedgerEntry, wallet_transaction_id: transaction_id, wallet_id: Wallet.external.id, direction: "debit", amount: 0) }
        .to raise_error(ActiveRecord::CheckViolation, /ledger_entries_amount_positive/)
    end

    it "rejects a second leg in the same direction for one transaction" do
      expect { insert(LedgerEntry, wallet_transaction_id: transaction_id, wallet_id: Wallet.external.id, direction: "debit", amount: 10) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  # The database itself refuses to change money history, even when Rails is
  # bypassed entirely.
  describe "ledger immutability" do
    let!(:movement) { deposit!(create(:user).wallet, 10) }

    [ WalletTransaction, LedgerEntry ].each do |model|
      context model.table_name do
        it "rejects an UPDATE" do
          expect { model.connection.execute("UPDATE #{model.table_name} SET amount = 999") }
            .to raise_error(ActiveRecord::StatementInvalid, /#{model.table_name} rows are immutable: UPDATE is not allowed/)
        end

        it "rejects a DELETE" do
          expect { model.connection.execute("DELETE FROM #{model.table_name}") }
            .to raise_error(ActiveRecord::StatementInvalid, /#{model.table_name} rows are immutable: DELETE is not allowed/)
        end

        it "rejects update_all, which skips readonly? and callbacks" do
          expect { model.update_all(amount: 999) }.to raise_error(ActiveRecord::StatementInvalid, /immutable/)
        end
      end
    end

    it "leaves the history unchanged after every attempt" do
      attempts = [ "UPDATE ledger_entries SET amount = 1", "DELETE FROM wallet_transactions" ]
      attempts.each do |sql|
        WalletTransaction.transaction(requires_new: true) { WalletTransaction.connection.execute(sql) }
      rescue ActiveRecord::StatementInvalid
        nil
      end

      expect(movement.reload.amount).to eq(10)
      expect(movement.ledger_entries.pluck(:amount)).to all(eq(10))
    end
  end

  describe "stocks" do
    it "rejects a lower-case symbol" do
      expect { insert(Stock, symbol: "tcs", name: "Tata") }
        .to raise_error(ActiveRecord::CheckViolation, /stocks_symbol_upper_case/)
    end
  end
end
