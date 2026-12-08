module Api
  module V1
    # POST /api/v1/wallets/:wallet_id/withdrawals — a Debit out of the wallet.
    class WithdrawalsController < BaseController
      def create
        wallet = Wallet.find(params[:wallet_id])
        movement = move!(:debit, source: wallet)
        render_transaction movement, status: :created
      end
    end
  end
end
