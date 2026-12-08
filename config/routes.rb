Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      resource :auth, only: %i[create show destroy], controller: "auth"
    end
  end

  # Must stay last: any path not matched above gets a JSON 404.
  match "*path", to: "route_not_found#show", via: :all
end
