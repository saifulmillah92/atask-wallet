require "rails_helper"

RSpec.describe "Unknown routes" do
  it "returns the JSON error envelope with 404" do
    post "/api/v1/does-not-exist"

    expect(response).to have_http_status(:not_found)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body).to eq(
      "error" => {
        "code" => "not_found",
        "message" => "No route matches POST /api/v1/does-not-exist",
        "details" => {}
      }
    )
  end
end
