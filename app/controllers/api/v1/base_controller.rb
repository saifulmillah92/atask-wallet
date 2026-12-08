module Api
  module V1
    # Parent of every /api/v1 controller. Authentication is added here in
    # Phase 4, so all versioned endpoints share it.
    class BaseController < ApplicationController
    end
  end
end
