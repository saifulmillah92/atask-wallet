require "rails_helper"

RSpec.describe LatestStockPrice::Client do
  let(:configuration) do
    LatestStockPrice::Configuration.new.tap { |config| config.api_key = "test-key" }
  end
  let(:client) { described_class.new(configuration) }
  let(:url) { "https://live-share-price-for-stocks.p.rapidapi.com/IntradayLivePrice" }

  def fixture(name)
    file_fixture("latest_stock_price/#{name}.json").read
  end

  def stub_price(symbol, body: fixture("intraday_live_price"), status: 200)
    stub_request(:get, url).with(query: { exchange: "NSE", stock_code: "#{symbol}.NS" })
      .to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  describe "#price" do
    it "returns the latest minute's price as a Quote" do
      stub_price("TCS")

      quote = client.price("TCS")

      expect(quote).to eq(LatestStockPrice::Quote.new(symbol: "TCS", price: BigDecimal("2673.0"),
        as_of: Time.utc(2026, 12, 8, 9, 59)))
    end

    it "sends the RapidAPI key and host headers" do
      stub_price("TCS")

      client.price("TCS")

      expect(WebMock).to have_requested(:get, url).with(query: hash_including({}),
        headers: { "x-rapidapi-key" => "test-key", "x-rapidapi-host" => "live-share-price-for-stocks.p.rapidapi.com" })
    end

    it "uses the BSE suffix when configured for BSE" do
      configuration.exchange = "BSE"
      stub_request(:get, url).with(query: { exchange: "BSE", stock_code: "TCS.BO" }).to_return(body: fixture("intraday_live_price"))

      expect(client.price("TCS").price).to eq(BigDecimal("2673.0"))
    end

    it "raises NotFoundError when the API has no records (it still answers HTTP 200)" do
      stub_price("NOPE", body: fixture("no_records"))

      expect { client.price("NOPE") }.to raise_error(LatestStockPrice::NotFoundError, /No records found/)
    end

    it "raises NotFoundError when the API returns no price points" do
      stub_price("TCS", body: { status: "SUCCESS", message: "", data: [] }.to_json)

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::NotFoundError, "No prices for TCS")
    end

    it "raises Error when the API reports a bad request" do
      stub_price("TCS", body: fixture("missing_parameter"))

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::Error, /stock_code is missing/)
    end

    it "raises Error for a response with an unknown status" do
      stub_price("TCS", body: { message: "Something new" }.to_json)

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::Error, "Something new")
    end

    it "maps HTTP 401 and 403 to AuthError" do
      [ 401, 403 ].each do |status|
        stub_price("TCS", status: status, body: { message: "You are not subscribed to this API." }.to_json)

        expect { client.price("TCS") }.to raise_error(LatestStockPrice::AuthError, "You are not subscribed to this API.")
      end
    end

    it "raises RateLimitError when the daily quota is used up (reported inside HTTP 200)" do
      stub_price("TCS", body: fixture("daily_limit"))

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::RateLimitError, /Max limit reached/)
    end

    it "maps HTTP 429 to RateLimitError" do
      stub_price("TCS", status: 429, body: { message: "Too many requests" }.to_json)

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::RateLimitError, "Too many requests")
    end

    it "raises Error for other HTTP failures, even with a non-JSON body" do
      stub_price("TCS", status: 500, body: "Internal Server Error")

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::Error, "HTTP 500: Internal Server Error")
    end

    it "raises TimeoutError when the API doesn't answer in time" do
      stub_request(:get, url).with(query: hash_including({})).to_timeout

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::TimeoutError)
    end

    it "raises Error for invalid JSON" do
      stub_price("TCS", body: "not json")

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::Error, "The API returned invalid JSON")
    end

    it "raises AuthError without calling the API when no key is set" do
      configuration.api_key = nil

      expect { client.price("TCS") }.to raise_error(LatestStockPrice::AuthError, "api_key is not set")
      expect(WebMock).not_to have_requested(:get, url).with(query: hash_including({}))
    end
  end

  describe "#prices and #price_all" do
    it "return one Quote per symbol, in order" do
      stub_price("TCS")
      stub_price("INFY")

      expect(client.prices(%w[TCS INFY]).map(&:symbol)).to eq(%w[TCS INFY])
      expect(client.price_all(%w[TCS INFY]).map(&:symbol)).to eq(%w[TCS INFY])
    end
  end
end
