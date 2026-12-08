require "rails_helper"

RSpec.describe "Stocks API" do
  let(:user) { create(:user) }
  let(:headers) { auth_headers(user) }
  let(:url) { "https://live-share-price-for-stocks.p.rapidapi.com/IntradayLivePrice" }

  around do |example|
    LatestStockPrice.configuration.api_key = "test-key"
    example.run
  ensure
    LatestStockPrice.configuration.api_key = nil
  end

  def stub_price(symbol, body: file_fixture("latest_stock_price/intraday_live_price.json").read, status: 200)
    stub_request(:get, url).with(query: { exchange: "NSE", stock_code: "#{symbol}.NS" })
      .to_return(status: status, body: body)
  end

  describe "GET /api/v1/stocks/:symbol/price" do
    it "returns the latest price, as a string, and when it was traded" do
      stub_price("TCS")

      get "/api/v1/stocks/tcs/price", headers: headers

      expect(response).to have_http_status(:ok)
      expect(json).to eq("symbol" => "TCS", "price" => "2673.00", "as_of" => "2026-12-08T09:59:00.000Z")
    end

    it "caches the price for 60 seconds" do
      request = stub_price("TCS")

      2.times { get "/api/v1/stocks/TCS/price", headers: headers }
      expect(request).to have_been_requested.once

      travel 61.seconds do
        get "/api/v1/stocks/TCS/price", headers: headers
      end
      expect(request).to have_been_requested.twice
    end

    it "returns 404 when the API has no prices for the symbol" do
      stub_price("NOPE", body: file_fixture("latest_stock_price/no_records.json").read)

      get "/api/v1/stocks/NOPE/price", headers: headers

      expect_error(:not_found, "not_found")
    end

    it "returns 502 when the API fails or times out" do
      stub_price("TCS", status: 429, body: { message: "Too many requests" }.to_json)
      get "/api/v1/stocks/TCS/price", headers: headers
      expect_error(:bad_gateway, "upstream_error")

      stub_request(:get, url).with(query: hash_including({})).to_timeout
      get "/api/v1/stocks/INFY/price", headers: headers
      expect_error(:bad_gateway, "upstream_error")
    end

    it "returns 401 without a token" do
      get "/api/v1/stocks/TCS/price"

      expect_error(:unauthorized, "unauthenticated")
    end
  end

  describe "GET /api/v1/stocks/prices" do
    it "returns the prices of the given symbols" do
      stub_price("TCS")
      stub_price("INFY")

      get "/api/v1/stocks/prices", params: { symbols: "TCS, infy" }, headers: headers

      expect(response).to have_http_status(:ok)
      expect(json["prices"].pluck("symbol")).to eq(%w[TCS INFY])
    end

    it "returns every stock in the stocks table without symbols" do
      create(:stock, symbol: "RELIANCE")
      create(:stock, symbol: "INFY")
      stub_price("INFY")
      stub_price("RELIANCE")

      get "/api/v1/stocks/prices", headers: headers

      expect(json["prices"].pluck("symbol")).to eq(%w[INFY RELIANCE])
    end

    it "returns 502 when the API fails" do
      stub_price("TCS", status: 500, body: "oops")

      get "/api/v1/stocks/prices", params: { symbols: "TCS" }, headers: headers

      expect_error(:bad_gateway, "upstream_error")
    end
  end
end
