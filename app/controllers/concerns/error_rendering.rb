# Renders every error the same way:
#   { "error": { "code": "...", "message": "...", "details": {} } }
#
# Known failures map to an ApiError subclass; anything unexpected becomes a
# 500 `internal_error` in production and is re-raised in development and
# test, so bugs keep their stack traces there.
module ErrorRendering
  extend ActiveSupport::Concern

  included do
    # Handlers declared later win, so the catch-all goes first.
    rescue_from StandardError, with: :render_unexpected_error
    rescue_from ApiError, with: :render_api_error

    rescue_from ActiveRecord::RecordNotFound do |error|
      render_api_error ApiError::NotFound.new("#{error.model || "Record"} not found")
    end

    rescue_from ActiveRecord::RecordInvalid do |error|
      render_api_error ApiError::ValidationFailed.new(
        error.record.errors.full_messages.to_sentence,
        details: error.record.errors.to_hash
      )
    end

    rescue_from ActionController::ParameterMissing do |error|
      render_api_error ApiError::BadRequest.new(error.message)
    end
  end

  private
    def render_api_error(error)
      render json: error.to_h, status: error.status
    end

    def render_unexpected_error(error)
      raise error if Rails.env.local?

      Rails.error.report(error, handled: true)
      render_api_error ApiError.new
    end
end
