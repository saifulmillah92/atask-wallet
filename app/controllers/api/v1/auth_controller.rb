module Api
  module V1
    # Sign in (POST), check the token on page load (GET), sign out (DELETE).
    # There is no sign-up: users come from the seeds.
    class AuthController < BaseController
      skip_before_action :authenticate!, only: :create
      rate_limit to: 10, within: 3.minutes, only: :create, with: -> { raise ApiError::RateLimited }

      def create
        session, token = SignIn.call(email: params.require(:email), password: params.require(:password),
          ip_address: request.remote_ip, user_agent: request.user_agent)
        render_session session, token: token, status: :created
      end

      def show
        render_session current_session
      end

      def destroy
        current_session.revoke!
        head :no_content
      end

      private
        def render_session(session, token: nil, status: :ok)
          user = session.user
          wallet = user.wallet
          memberships = user.team_memberships.includes(:team).strict_loading.to_a
          render json: SessionOutput.new(session, wallet: wallet, balance: wallet.balance, memberships: memberships,
            token: token), status: status
        end
    end
  end
end
