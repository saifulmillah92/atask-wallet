require "bigdecimal"
require "json"
require "net/http"
require "time"
require "uri"

require_relative "latest_stock_price/version"
require_relative "latest_stock_price/errors"
require_relative "latest_stock_price/configuration"
require_relative "latest_stock_price/quote"
require_relative "latest_stock_price/client"

# Client for the "Live Share Price for Stocks" API on RapidAPI (Indian NSE
# and BSE stocks). Laid out like a gem and built on the standard library
# only, so it could be extracted and published with no changes.
#
#   LatestStockPrice.configure do |config|
#     config.api_key = ENV["RAPIDAPI_KEY"]
#   end
#
#   client = LatestStockPrice.client
#   client.price("TCS")                       # one Quote
#   client.prices(%w[TCS INFY])               # array of Quotes
#   client.price_all(%w[TCS INFY RELIANCE])   # see Client#price_all
module LatestStockPrice
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield configuration
    end

    def client
      Client.new(configuration)
    end
  end
end
