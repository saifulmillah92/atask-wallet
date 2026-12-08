module Api
  module V1
    # Live stock prices: GET /stocks/:symbol/price, and GET /stocks/prices
    # with ?symbols=TCS,INFY for those stocks or without it for every stock.
    class StocksController < BaseController
      def price
        render json: QuoteOutput.new(stock_price_service.price(params[:symbol]))
      end

      def prices
        symbols = params[:symbols].to_s.split(",").map(&:strip).compact_blank
        quotes = symbols.any? ? stock_price_service.prices(symbols) : stock_price_service.price_all
        render json: { prices: quotes.map { |quote| QuoteOutput.new(quote) } }
      end

      private
        def stock_price_service
          @stock_price_service ||= StockPriceService.new
        end
    end
  end
end
