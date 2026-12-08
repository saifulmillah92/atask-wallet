module LatestStockPrice
  # Talks to the API. It has no endpoint that returns every stock, so:
  #
  #   price(symbol)      one IntradayLivePrice call; the latest minute's price
  #   prices(symbols)    one call per symbol
  #   price_all(symbols) every stock the caller holds; the API can't list
  #                      all stocks (FindStocks needs a 3+ letter search)
  #
  # Symbols are plain exchange codes ("TCS"). The API wants Yahoo Finance
  # tickers, so the exchange suffix is added here ("TCS.NS" on NSE).
  class Client
    SUFFIXES = { "NSE" => ".NS", "BSE" => ".BO" }.freeze

    def initialize(configuration)
      @configuration = configuration
    end

    def price(symbol)
      data = get("/IntradayLivePrice", exchange: configuration.exchange, stock_code: ticker(symbol))
      latest = data.last or raise NotFoundError, "No prices for #{symbol}"

      Quote.new(symbol: symbol, price: BigDecimal(latest.fetch("price").to_s), as_of: Time.parse(latest.fetch("datetime")))
    end

    def prices(symbols)
      symbols.map { |symbol| price(symbol) }
    end

    def price_all(symbols)
      prices(symbols)
    end

    private
      attr_reader :configuration

      def ticker(symbol)
        "#{symbol}#{SUFFIXES.fetch(configuration.exchange)}"
      end

      # Returns the response's `data`. The API answers HTTP 200 even for
      # failures and says so in `status`: WARN when it has no records,
      # ERROR for a bad request or a used-up daily quota.
      def get(path, params)
        raise AuthError, "api_key is not set" if configuration.api_key.to_s.empty?

        body = parse(request(path, params))
        case body["status"]
        when "SUCCESS" then body["data"] || []
        when "WARN" then raise NotFoundError, body["message"]
        when "ERROR" then raise error_for(body["message"])
        else raise Error, body["message"] || "Unexpected response"
        end
      end

      def error_for(message)
        error = message.to_s.start_with?("Max limit reached") ? RateLimitError : Error
        error.new(message)
      end

      def request(path, params)
        uri = URI::HTTPS.build(host: configuration.host, path: path, query: URI.encode_www_form(params))
        request = Net::HTTP::Get.new(uri)
        request["x-rapidapi-key"] = configuration.api_key
        request["x-rapidapi-host"] = configuration.host

        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true,
          open_timeout: configuration.open_timeout, read_timeout: configuration.read_timeout) do |http|
          http.request(request)
        end
        check_status(response)
        response.body
      rescue Net::OpenTimeout, Net::ReadTimeout => error
        raise TimeoutError, "#{configuration.host} did not answer in time (#{error.class})"
      end

      def check_status(response)
        case response.code.to_i
        when 200..299 then nil
        when 401, 403 then raise AuthError, message(response)
        when 429 then raise RateLimitError, message(response)
        else raise Error, "HTTP #{response.code}: #{message(response)}"
        end
      end

      def message(response)
        JSON.parse(response.body)["message"]
      rescue JSON::ParserError, TypeError
        response.body.to_s
      end

      def parse(body)
        JSON.parse(body)
      rescue JSON::ParserError
        raise Error, "The API returned invalid JSON"
      end
  end
end
