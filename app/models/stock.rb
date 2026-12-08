# A listed stock with its own wallet. Live prices come from the
# LatestStockPrice library (see StockPriceService).
class Stock < ApplicationRecord
  include HasWallet

  normalizes :symbol, with: ->(symbol) { symbol.strip.upcase }
  normalizes :name, with: ->(name) { name.squish }

  validates :symbol, presence: true, uniqueness: true, length: { maximum: 20 }
  validates :name, presence: true
end
