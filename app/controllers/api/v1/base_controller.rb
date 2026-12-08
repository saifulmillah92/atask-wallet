module Api
  module V1
    # Parent of every /api/v1 controller. Every endpoint needs a bearer token
    # (`Authorization: Bearer <token>`) unless it skips `authenticate!`.
    class BaseController < ApplicationController
      PER_PAGE = 20
      MAX_PER_PAGE = 100

      before_action :authenticate!

      private
        attr_reader :current_user, :current_session

        def authenticate!
          token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
          @current_session = Session.find_active(token)
          raise ApiError::Unauthenticated unless current_session

          @current_user = current_session.user
        end

        def wallet_service
          @wallet_service ||= WalletService.new(current_user)
        end

        def render_transaction(movement, status: :ok)
          render json: TransactionOutput.new(movement, entries: movement.ledger_entries.to_a), status: status
        end

        # ?page= starts at 1; ?per_page= defaults to 20 and is capped at 100.
        # Anything that isn't a whole number (including ?page[x]=1, which
        # arrives as a hash) falls back to the default.
        def page
          [ integer_param(:page) || 1, 1 ].max
        end

        def per_page
          (integer_param(:per_page) || PER_PAGE).clamp(1, MAX_PER_PAGE)
        end

        def integer_param(name)
          Integer(params[name].to_s, 10, exception: false)
        end

        # Every money-moving endpoint goes through MoneyMovement, keyed by the
        # client's Idempotency-Key header.
        def move!(type, **wallets)
          key = request.headers["Idempotency-Key"].presence
          raise ApiError::BadRequest, "The Idempotency-Key header is required" unless key

          MoneyMovement.call(type: type, amount: params.require(:amount), idempotency_key: key,
            actor: current_user, description: params[:description], **wallets)
        end
    end
  end
end
