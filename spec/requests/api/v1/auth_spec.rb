require "rails_helper"

RSpec.describe "Auth API" do
  let!(:user) { create(:user, email: "alice@example.com", password: "s3cret-pass") }

  describe "POST /api/v1/auth (sign in)" do
    def sign_in(email: user.email, password: "s3cret-pass")
      post "/api/v1/auth", params: { email: email, password: password }, as: :json
    end

    it "returns a token, its expiry, the user and their wallet" do
      sign_in

      expect(response).to have_http_status(:created)
      expect(json["token"]).to be_present
      expect(json["user"]).to eq("id" => user.id, "email" => "alice@example.com", "name" => user.name, "role" => "member")
      expect(json["wallet"]).to include("id" => user.wallet.id, "balance" => "0.00")
      expect(Time.zone.parse(json["expires_at"])).to be_within(1.minute).of(12.hours.from_now)
      expect(Session.find_active(json["token"]).user).to eq(user)
    end

    it "accepts the email in any case and with spaces" do
      sign_in(email: "  ALICE@example.com ")

      expect(response).to have_http_status(:created)
    end

    it "gives the same 401 for a wrong password and an unknown email" do
      sign_in(password: "wrong")
      wrong_password = json

      sign_in(email: "nobody@example.com")

      expect_error(:unauthorized, "unauthenticated")
      expect(json).to eq(wrong_password)
      expect(json.dig("error", "message")).to eq("Invalid email or password")
    end

    it "returns 400 when email or password is missing" do
      post "/api/v1/auth", params: { email: user.email }, as: :json

      expect_error(:bad_request, "bad_request")
    end

    it "returns 429 after 10 attempts in 3 minutes from one IP" do
      10.times { sign_in(password: "wrong") }
      sign_in

      expect_error(:too_many_requests, "rate_limited")

      travel 3.minutes + 1.second do
        sign_in
        expect(response).to have_http_status(:created)
      end
    end
  end

  describe "GET /api/v1/auth (check the token)" do
    it "returns the user, their wallet, their teams and the expiry" do
      team = create(:team, name: "Engineering")
      create(:team_membership, :manager, user: user, team: team)

      get "/api/v1/auth", headers: auth_headers(user)

      expect(response).to have_http_status(:ok)
      expect(json["user"]["id"]).to eq(user.id)
      expect(json["wallet"]).to include("id" => user.wallet.id, "balance" => "0.00", "currency" => "IDR")
      expect(json["teams"]).to eq([ { "id" => team.id, "name" => "Engineering", "role" => "manager" } ])
      expect(json["expires_at"]).to be_present
    end

    it "returns 401 without a token, or with a malformed, unknown, expired or revoked one" do
      headers = auth_headers(user)
      session = Session.last

      [ {}, { "Authorization" => "Token abc" }, { "Authorization" => "Bearer unknown" } ].each do |bad|
        get "/api/v1/auth", headers: bad
        expect_error(:unauthorized, "unauthenticated")
      end

      travel 13.hours do
        get "/api/v1/auth", headers: headers
        expect_error(:unauthorized, "unauthenticated")
      end

      session.revoke!
      get "/api/v1/auth", headers: headers
      expect_error(:unauthorized, "unauthenticated")
    end
  end

  describe "DELETE /api/v1/auth (sign out)" do
    it "revokes the current token only" do
      headers = auth_headers(user)
      other_headers = auth_headers(user)

      delete "/api/v1/auth", headers: headers

      expect(response).to have_http_status(:no_content)
      get "/api/v1/auth", headers: headers
      expect_error(:unauthorized, "unauthenticated")
      get "/api/v1/auth", headers: other_headers
      expect(response).to have_http_status(:ok)
    end

    it "returns 401 without a token" do
      delete "/api/v1/auth"

      expect_error(:unauthorized, "unauthenticated")
    end
  end
end
