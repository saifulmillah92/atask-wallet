module Api
  module V1
    class WalletsController < BaseController
      def show
        wallet = wallet_service.find(params[:id])
        render json: WalletOutput.new(wallet, balance: wallet.balance)
      end

      # The wallet's ledger entries, newest first, each with the balance right after it.
      def transactions
        entries, total = wallet_service.history(params[:id], page: page, per_page: per_page)
        render json: HistoryOutput.new(entries.to_a, page: page, per_page: per_page, total: total)
      end
    end
  end
end
