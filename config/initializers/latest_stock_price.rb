# The stock price client in lib/latest_stock_price, loaded by Bundler as a
# path gem (see the Gemfile). Set RAPIDAPI_KEY to your own RapidAPI key,
# subscribed to "Live Share Price for Stocks".
LatestStockPrice.configure do |config|
  config.api_key = ENV["RAPIDAPI_KEY"]
end
