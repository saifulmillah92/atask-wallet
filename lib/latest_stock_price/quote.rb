module LatestStockPrice
  # The latest price of one stock, and the minute it was traded at.
  Quote = Data.define(:symbol, :price, :as_of)
end
