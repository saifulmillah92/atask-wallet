# The stock price client in lib/latest_stock_price (a gem-style library, so
# it's required here instead of autoloaded). Set RAPIDAPI_KEY to your own
# RapidAPI key, subscribed to "Live Share Price for Stocks".
require Rails.root.join("lib/latest_stock_price")

LatestStockPrice.configure do |config|
  config.api_key = ENV["RAPIDAPI_KEY"]
end
