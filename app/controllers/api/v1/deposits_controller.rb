module Api
  module V1
    # POST /api/v1/wallets/:wallet_id/deposits — a Credit into the wallet.
    class DepositsController < BaseController
      def create
        wallet = Wallet.find(params[:wallet_id])
        movement = move!(:credit, target: wallet)
        render_transaction movement, status: :created
      end
    end
  end
end
