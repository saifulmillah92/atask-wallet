module LatestStockPrice
  # Every failure the client raises is a LatestStockPrice::Error, so callers
  # can rescue that one class, or a subclass for a specific case.
  class Error < StandardError; end

  # The key is missing, wrong, or not subscribed to the API (HTTP 401/403).
  class AuthError < Error; end

  # The plan's request quota is used up (HTTP 429).
  class RateLimitError < Error; end

  # The API has no prices for that stock.
  class NotFoundError < Error; end

  # The API didn't answer within the configured timeouts.
  class TimeoutError < Error; end
end
