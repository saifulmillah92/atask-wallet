# Live stock prices from the LatestStockPrice library, cached for 60 seconds
# so repeated requests don't use up the API's free quota.
#
#   service = StockPriceService.new
#   service.price("TCS")             # one Quote
#   service.prices(%w[TCS INFY])     # those Quotes
#   service.price_all                # every stock in the stocks table
#
# Raises ApiError::NotFound when the API has no prices for a symbol, and
# ApiError::UpstreamError when the API fails or times out.
class StockPriceService
  CACHE_FOR = 60.seconds

  def initialize(client = LatestStockPrice.client)
    @client = client
  end

  def price(symbol)
    symbol = normalize(symbol)
    cached("price/#{symbol}") { client.price(symbol) }
  end

  def prices(symbols)
    symbols = symbols.map { |symbol| normalize(symbol) }
    cached("prices/#{symbols.join(",")}") { client.prices(symbols) }
  end

  def price_all
    symbols = Stock.order(:symbol).pluck(:symbol)
    cached("price_all/#{symbols.join(",")}") { client.price_all(symbols) }
  end

  private
    attr_reader :client

    # Same rule as Stock#symbol.
    def normalize(symbol)
      symbol.to_s.strip.upcase
    end

    def cached(key, &)
      Rails.cache.fetch("stock_prices/#{key}", expires_in: CACHE_FOR, &)
    rescue LatestStockPrice::NotFoundError => error
      raise ApiError::NotFound, error.message
    rescue LatestStockPrice::Error => error
      Rails.logger.warn("LatestStockPrice failed: #{error.class}: #{error.message}")
      raise ApiError::UpstreamError
    end
end
