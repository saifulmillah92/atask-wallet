require "rails_helper"

# The database enforces the same rules as the models, so bad rows are
# rejected even when written without Rails (raw SQL, bulk imports, a bug).
# Each example inserts with plain SQL, skipping validations, callbacks and
# `normalizes`.
RSpec.describe "Database constraints" do
  def insert(model, **attributes)
    attributes = attributes.merge(created_at: Time.current, updated_at: Time.current)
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

  describe "stocks" do
    it "rejects a lower-case symbol" do
      expect { insert(Stock, symbol: "tcs", name: "Tata") }
        .to raise_error(ActiveRecord::CheckViolation, /stocks_symbol_upper_case/)
    end
  end
end
