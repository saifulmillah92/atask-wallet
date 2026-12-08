module LatestStockPrice
  class Configuration
    attr_accessor :api_key, :host, :exchange, :open_timeout, :read_timeout

    def initialize
      @host = "live-share-price-for-stocks.p.rapidapi.com"
      @exchange = "NSE" # or "BSE"
      @open_timeout = 3 # seconds
      @read_timeout = 5
    end
  end
end
