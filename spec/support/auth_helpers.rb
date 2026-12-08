# Request spec helpers: sign a user in without going through POST /auth.
module AuthHelpers
  def auth_headers(user, idempotency_key: nil)
    _session, token = Session.start!(user, ip_address: "127.0.0.1", user_agent: "rspec")
    headers = { "Authorization" => "Bearer #{token}" }
    headers["Idempotency-Key"] = idempotency_key if idempotency_key
    headers
  end

  def json
    response.parsed_body
  end

  def expect_error(status, code)
    expect(response).to have_http_status(status)
    expect(json.dig("error", "code")).to eq(code)
  end
end

RSpec.configure do |config|
  config.include AuthHelpers, type: :request
end
