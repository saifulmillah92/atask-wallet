module Api
  module V1
    # GET /api/v1/transactions/:id — one movement with its two ledger entries.
    class TransactionsController < BaseController
      def show
        render_transaction wallet_service.find_transaction(params[:id])
      end
    end
  end
end
