# One stock's latest price (a LatestStockPrice::Quote). Prices are in INR,
# the currency of the NSE.
class QuoteOutput < ApplicationOutput
  def format
    { symbol: object.symbol, price: money(object.price), as_of: object.as_of.in_time_zone }
  end
end
