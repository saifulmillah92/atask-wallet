require "rails_helper"

RSpec.describe "Money movement API" do
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }

  def headers(user = alice, key: SecureRandom.uuid)
    auth_headers(user, idempotency_key: key)
  end

  describe "POST /api/v1/wallets/:wallet_id/deposits" do
    def deposit(wallet = alice.wallet, amount: "100.50", **options)
      post "/api/v1/wallets/#{wallet.id}/deposits", params: { amount: amount, description: "Top-up" }, as: :json,
        headers: options.fetch(:headers) { headers }
    end

    it "creates a Credit and returns it with its two entries" do
      deposit

      expect(response).to have_http_status(:created)
      expect(json).to include("type" => "Credit", "amount" => "100.50", "source_wallet_id" => nil,
        "target_wallet_id" => alice.wallet.id, "description" => "Top-up", "initiated_by_id" => alice.id)
      expect(json["entries"]).to contain_exactly(
        { "wallet_id" => Wallet.external.id, "direction" => "debit", "amount" => "100.50" },
        { "wallet_id" => alice.wallet.id, "direction" => "credit", "amount" => "100.50" }
      )
      expect(alice.wallet.balance).to eq(BigDecimal("100.50"))
    end

    it "replays a repeated Idempotency-Key instead of depositing twice" do
      key_headers = headers(key: "dep-1")
      deposit(headers: key_headers)
      first = json

      deposit(headers: key_headers)

      expect(json).to eq(first)
      expect(alice.wallet.balance).to eq(BigDecimal("100.50"))
    end

    it "returns 409 when the key is reused with a different amount" do
      key_headers = headers(key: "dep-1")
      deposit(headers: key_headers)

      deposit(amount: "5", headers: key_headers)

      expect_error(:conflict, "idempotency_conflict")
    end

    it "returns 400 without an Idempotency-Key header" do
      deposit(headers: auth_headers(alice))

      expect_error(:bad_request, "bad_request")
      expect(json.dig("error", "message")).to eq("The Idempotency-Key header is required")
    end

    it "returns 400 without an amount" do
      post "/api/v1/wallets/#{alice.wallet.id}/deposits", params: {}, as: :json, headers: headers

      expect_error(:bad_request, "bad_request")
    end

    it "returns 422 validation_failed, per field, for a bad amount" do
      deposit(amount: "10.005")

      expect_error(:unprocessable_content, "validation_failed")
      expect(json.dig("error", "details", "amount")).to eq([ "can have at most 2 decimal places" ])
    end

    it "returns 403 for a deposit straight into someone else's wallet" do
      deposit(bob.wallet)

      expect_error(:forbidden, "forbidden")
    end

    it "returns 404 for an unknown wallet" do
      post "/api/v1/wallets/0/deposits", params: { amount: 1 }, as: :json, headers: headers

      expect_error(:not_found, "not_found")
    end

    it "returns 401 without a token" do
      deposit(headers: { "Idempotency-Key" => "x" })

      expect_error(:unauthorized, "unauthenticated")
    end
  end

  describe "POST /api/v1/wallets/:wallet_id/withdrawals" do
    before { deposit!(alice.wallet, 100) }

    def withdraw(wallet = alice.wallet, amount: 40, user: alice)
      post "/api/v1/wallets/#{wallet.id}/withdrawals", params: { amount: amount }, as: :json, headers: headers(user)
    end

    it "creates a Debit" do
      withdraw

      expect(response).to have_http_status(:created)
      expect(json).to include("type" => "Debit", "amount" => "40.00", "source_wallet_id" => alice.wallet.id, "target_wallet_id" => nil)
      expect(alice.wallet.balance).to eq(60)
    end

    it "returns 422 insufficient_funds when the balance is too low" do
      withdraw(amount: "100.01")

      expect_error(:unprocessable_content, "insufficient_funds")
      expect(json.dig("error", "details", "amount")).to eq([ "exceeds the source wallet balance" ])
    end

    it "returns 403 for someone else's wallet" do
      withdraw(user: bob)

      expect_error(:forbidden, "forbidden")
      expect(alice.wallet.balance).to eq(100)
    end
  end

  describe "POST /api/v1/transfers" do
    before { deposit!(alice.wallet, 100) }

    def transfer(source: alice.wallet, target: bob.wallet, amount: 30, user: alice)
      post "/api/v1/transfers", params: { source_wallet_id: source&.id, target_wallet_id: target&.id, amount: amount }.compact,
        as: :json, headers: headers(user)
    end

    it "moves money to any wallet, even one the sender can't see" do
      transfer

      expect(response).to have_http_status(:created)
      expect(json).to include("type" => "Transfer", "source_wallet_id" => alice.wallet.id, "target_wallet_id" => bob.wallet.id)
      expect([ alice.wallet.balance, bob.wallet.balance ]).to eq([ 70, 30 ])
    end

    it "returns 403 when taking money from someone else's wallet" do
      transfer(source: bob.wallet, target: alice.wallet)

      expect_error(:forbidden, "forbidden")
    end

    it "returns 422 insufficient_funds when the balance is too low" do
      transfer(amount: 101)

      expect_error(:unprocessable_content, "insufficient_funds")
    end

    it "returns 422 validation_failed for a transfer to the same wallet" do
      transfer(target: alice.wallet)

      expect_error(:unprocessable_content, "validation_failed")
      expect(json.dig("error", "details", "target_wallet")).to eq([ "must be different from the source wallet" ])
    end

    it "returns 400 when a wallet id is missing" do
      transfer(target: nil)

      expect_error(:bad_request, "bad_request")
    end

    it "returns 404 for an unknown target wallet" do
      post "/api/v1/transfers", params: { source_wallet_id: alice.wallet.id, target_wallet_id: 0, amount: 1 },
        as: :json, headers: headers

      expect_error(:not_found, "not_found")
    end
  end
end
