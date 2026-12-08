module Api
  module V1
    # Parent of every /api/v1 controller. Every endpoint needs a bearer token
    # (`Authorization: Bearer <token>`) unless it skips `authenticate!`.
    class BaseController < ApplicationController
      before_action :authenticate!

      private
        attr_reader :current_user, :current_session

        def authenticate!
          token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
          @current_session = Session.find_active(token)
          raise ApiError::Unauthenticated unless current_session

          @current_user = current_session.user
        end
    end
  end
end
