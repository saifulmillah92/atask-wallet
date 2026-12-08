# Base class for errors the API reports to clients on purpose.
#
# Each subclass fixes the HTTP status and a stable, machine-readable `code`
# that clients can branch on; `message` is for humans and may change.
# Later phases add their own (unauthenticated, forbidden, insufficient_funds,
# idempotency_conflict, ...) the same way.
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

  class ValidationFailed < ApiError
    self.status = :unprocessable_content
    self.code = "validation_failed"
    self.default_message = "Validation failed"
  end
end
