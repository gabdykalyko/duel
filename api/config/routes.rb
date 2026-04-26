Rails.application.routes.draw do
  mount_avo
  devise_for :users,
             path: "",
             path_names: {
               sign_in: "login",
               sign_out: "logout",
               registration: "signup"
             },
             controllers: {
               sessions: "users/sessions",
               registrations: "users/registrations"
             }

  get "up" => "rails/health#show", as: :rails_health_check

  resource :me, only: [:show, :update], controller: :me
  post   "me/photo", to: "me#upload_photo"
  delete "me/photo", to: "me#remove_photo"

  resources :sports, only: [:index]
end
