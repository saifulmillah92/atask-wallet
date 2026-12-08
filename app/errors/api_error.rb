# Base class for errors the API reports to clients on purpose.
#
# Each subclass fixes the HTTP status and a stable, machine-readable `code`
# that clients can branch on; `message` is for humans and may change.
class ApiError < StandardError
  class_attribute :status, instance_writer: false, default: :internal_server_error
  class_attribute :code, instance_writer: false, default: "internal_error"
  class_attribute :default_message, instance_writer: false, default: "Something went wrong"

  attr_reader :details

  def initialize(message = nil, details: {})
    super(message || default_message)
    @details = details
  end

  def to_h
    { error: { code: code, message: message, details: details } }
  end

  class BadRequest < ApiError
    self.status = :bad_request
    self.code = "bad_request"
    self.default_message = "The request is malformed"
  end

  class NotFound < ApiError
    self.status = :not_found
    self.code = "not_found"
    self.default_message = "Not found"
  end

  # Missing, expired or revoked token, or wrong email/password.
  class Unauthenticated < ApiError
    self.status = :unauthorized
    self.code = "unauthenticated"
    self.default_message = "You need to sign in"
  end

  class RateLimited < ApiError
    self.status = :too_many_requests
    self.code = "rate_limited"
    self.default_message = "Too many attempts, try again later"
  end

  # WalletPolicy refuses the movement.
  class Forbidden < ApiError
    self.status = :forbidden
    self.code = "forbidden"
    self.default_message = "You are not allowed to do that"
  end

  # The same Idempotency-Key was already used for a different movement.
  class IdempotencyConflict < ApiError
    self.status = :conflict
    self.code = "idempotency_conflict"
    self.default_message = "This idempotency key was already used with different parameters"
  end

  class InsufficientFunds < ApiError
    self.status = :unprocessable_content
    self.code = "insufficient_funds"
    self.default_message = "The source wallet balance is too low"
  end

  class ValidationFailed < ApiError
    self.status = :unprocessable_content
    self.code = "validation_failed"
    self.default_message = "Validation failed"
  end

  # The stock price API (LatestStockPrice) failed or timed out.
  class UpstreamError < ApiError
    self.status = :bad_gateway
    self.code = "upstream_error"
    self.default_message = "The stock price service is unavailable, try again later"
  end
end
