# Target of the catch-all route, so unknown paths get the JSON error
# envelope instead of Rails' default HTML 404 page.
class RouteNotFoundController < ApplicationController
  def show
    raise ApiError::NotFound, "No route matches #{request.method} #{request.path}"
  end
end
