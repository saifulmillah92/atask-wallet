require "rails_helper"

RSpec.describe "Wallets API" do
  let(:alice) { create(:user, name: "Alice") }
  let(:wallet) { alice.wallet }

  describe "GET /api/v1/wallets/:id" do
    it "returns the owner, currency and live balance, with the amount as a string" do
      deposit!(wallet, "1234.5")

      get "/api/v1/wallets/#{wallet.id}", headers: auth_headers(alice)

      expect(response).to have_http_status(:ok)
      expect(json).to eq(
        "id" => wallet.id, "code" => nil, "currency" => "IDR", "balance" => "1234.50",
        "owner" => { "type" => "User", "id" => alice.id, "name" => "Alice" }
      )
    end

    it "lets a team member see the team wallet" do
      team = create(:team)
      create(:team_membership, user: alice, team: team)

      get "/api/v1/wallets/#{team.wallet.id}", headers: auth_headers(alice)

      expect(json["owner"]).to include("type" => "Team", "id" => team.id)
    end

    it "returns 403 for someone else's wallet" do
      get "/api/v1/wallets/#{create(:user).wallet.id}", headers: auth_headers(alice)

      expect_error(:forbidden, "forbidden")
    end

    it "returns 404 for an unknown wallet" do
      get "/api/v1/wallets/0", headers: auth_headers(alice)

      expect_error(:not_found, "not_found")
      expect(json.dig("error", "message")).to eq("Wallet not found")
    end

    it "returns 401 without a token" do
      get "/api/v1/wallets/#{wallet.id}"

      expect_error(:unauthorized, "unauthenticated")
    end
  end

  describe "GET /api/v1/wallets/:id/transactions" do
    before do
      deposit!(wallet, 100, description: "Salary")
      transfer!(wallet, create(:user).wallet, 30)
      withdraw!(wallet, 10)
    end

    it "lists the history newest first, with direction and the balance after each entry" do
      get "/api/v1/wallets/#{wallet.id}/transactions", headers: auth_headers(alice)

      expect(response).to have_http_status(:ok)
      expect(json["transactions"].map { |row| row.values_at("type", "direction", "amount", "running_balance") }).to eq([
        [ "Debit", "debit", "10.00", "60.00" ],
        [ "Transfer", "debit", "30.00", "70.00" ],
        [ "Credit", "credit", "100.00", "100.00" ]
      ])
      expect(json["transactions"].last["description"]).to eq("Salary")
      expect(json).to include("page" => 1, "per_page" => 20, "total" => 3)
    end

    it "paginates, keeping each running balance correct" do
      get "/api/v1/wallets/#{wallet.id}/transactions", params: { page: 2, per_page: 2 }, headers: auth_headers(alice)

      expect(json["transactions"].map { |row| row["running_balance"] }).to eq([ "100.00" ])
      expect(json).to include("page" => 2, "per_page" => 2, "total" => 3)
    end

    it "falls back to the defaults when page or per_page isn't a plain value" do
      get "/api/v1/wallets/#{wallet.id}/transactions", params: { page: { x: 1 }, per_page: "abc" }, headers: auth_headers(alice)

      expect(response).to have_http_status(:ok)
      expect(json).to include("page" => 1, "per_page" => 20)
    end

    it "caps per_page at 100" do
      get "/api/v1/wallets/#{wallet.id}/transactions", params: { per_page: 1000 }, headers: auth_headers(alice)

      expect(json["per_page"]).to eq(100)
    end

    it "returns 403 for someone else's wallet" do
      get "/api/v1/wallets/#{wallet.id}/transactions", headers: auth_headers(create(:user))

      expect_error(:forbidden, "forbidden")
    end

    it "returns 404 for an unknown wallet" do
      get "/api/v1/wallets/0/transactions", headers: auth_headers(alice)

      expect_error(:not_found, "not_found")
    end
  end
end
