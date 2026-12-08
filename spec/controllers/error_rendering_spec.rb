require "rails_helper"

RSpec.describe ErrorRendering, type: :controller do
  controller(ApplicationController) do
    def index
      case params[:failure]
      when "api_error"     then raise ApiError::BadRequest.new("Amount is missing", details: { field: "amount" })
      when "not_found"     then raise ActiveRecord::RecordNotFound.new("gone", "Wallet")
      when "invalid"       then raise ActiveRecord::RecordInvalid, Widget.new.tap(&:validate)
      when "missing_param" then params.require(:wallet)
      when "unexpected"    then raise "boom"
      end
    end
  end

  # A stand-in model, so validation errors can be tested before Phase 1
  # adds real ones.
  before do
    stub_const("Widget", Class.new {
      include ActiveModel::Model
      attr_accessor :name
      validates :name, presence: true
    })
  end

  def error_body = response.parsed_body.fetch("error")

  it "renders an ApiError with its own status, code, message and details" do
    get :index, params: { failure: "api_error" }

    expect(response).to have_http_status(:bad_request)
    expect(error_body).to eq(
      "code" => "bad_request", "message" => "Amount is missing", "details" => { "field" => "amount" }
    )
  end

  it "maps a missing record to 404 not_found" do
    get :index, params: { failure: "not_found" }

    expect(response).to have_http_status(:not_found)
    expect(error_body).to include("code" => "not_found", "message" => "Wallet not found")
  end

  it "maps an invalid record to 422 validation_failed with per-field details" do
    get :index, params: { failure: "invalid" }

    expect(response).to have_http_status(:unprocessable_content)
    expect(error_body).to eq(
      "code" => "validation_failed",
      "message" => "Name can't be blank",
      "details" => { "name" => [ "can't be blank" ] }
    )
  end

  it "maps a missing parameter to 400 bad_request" do
    get :index, params: { failure: "missing_param" }

    expect(response).to have_http_status(:bad_request)
    expect(error_body).to include("code" => "bad_request")
    expect(error_body["message"]).to include("wallet")
  end

  it "re-raises unexpected errors outside production so the stack trace is kept" do
    expect { get :index, params: { failure: "unexpected" } }.to raise_error(RuntimeError, "boom")
  end

  it "hides unexpected errors behind a 500 internal_error in production" do
    allow(Rails.env).to receive(:local?).and_return(false)
    allow(Rails.error).to receive(:report)

    get :index, params: { failure: "unexpected" }

    expect(response).to have_http_status(:internal_server_error)
    expect(error_body).to eq("code" => "internal_error", "message" => "Something went wrong", "details" => {})
    expect(Rails.error).to have_received(:report).with(an_instance_of(RuntimeError), handled: true)
  end
end
