module Api
  module V1
    # POST /api/v1/transfers — move money from one wallet to another.
    class TransfersController < BaseController
      def create
        source_wallet = Wallet.find(params.require(:source_wallet_id))
        target_wallet = Wallet.find(params.require(:target_wallet_id))
        movement = move!(:transfer, source: source_wallet, target: target_wallet)
        render_transaction movement, status: :created
      end
    end
  end
end
