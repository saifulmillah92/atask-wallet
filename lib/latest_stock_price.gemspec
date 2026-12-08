require_relative "latest_stock_price/version"

Gem::Specification.new do |spec|
  spec.name = "latest_stock_price"
  spec.version = LatestStockPrice::VERSION
  spec.summary = "Client for the Live Share Price for Stocks API on RapidAPI"
  spec.authors = [ "Atask" ]
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"
  spec.files = Dir["latest_stock_price.rb", "latest_stock_price/**/*.rb"]
  spec.require_paths = [ "." ]
end
