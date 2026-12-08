require "rails_helper"

RSpec.describe "Transactions API" do
  let(:alice) { create(:user) }
  let(:bob) { create(:user) }
  let!(:movement) do
    deposit!(alice.wallet, 100)
    transfer!(alice.wallet, bob.wallet, 30)
  end

  it "returns one movement with its two ledger entries" do
    get "/api/v1/transactions/#{movement.id}", headers: auth_headers(alice)

    expect(response).to have_http_status(:ok)
    expect(json).to include("id" => movement.id, "type" => "Transfer", "amount" => "30.00")
    expect(json["entries"]).to contain_exactly(
      { "wallet_id" => alice.wallet.id, "direction" => "debit", "amount" => "30.00" },
      { "wallet_id" => bob.wallet.id, "direction" => "credit", "amount" => "30.00" }
    )
  end

  it "is visible to the receiver too" do
    get "/api/v1/transactions/#{movement.id}", headers: auth_headers(bob)

    expect(response).to have_http_status(:ok)
  end

  it "returns 403 to someone who can see neither wallet" do
    get "/api/v1/transactions/#{movement.id}", headers: auth_headers(create(:user))

    expect_error(:forbidden, "forbidden")
  end

  it "lets an admin see any movement" do
    get "/api/v1/transactions/#{movement.id}", headers: auth_headers(create(:user, :admin))

    expect(response).to have_http_status(:ok)
  end

  it "returns 404 for an unknown movement" do
    get "/api/v1/transactions/0", headers: auth_headers(alice)

    expect_error(:not_found, "not_found")
  end
end
