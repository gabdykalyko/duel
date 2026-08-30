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

  resource :me, only: [ :show, :update ], controller: :me
  post   "me/photo", to: "me#upload_photo"
  delete "me/photo", to: "me#remove_photo"
  patch  "me/level", to: "me#set_level"
  post   "me/onboarding/skip", to: "me#skip_onboarding"

  resources :sports, only: [ :index ]

  resources :challenges, only: [ :index, :show, :create ] do
    member do
      patch :accept
      patch :decline
      patch :cancel
    end
    resources :matches, only: [ :create ]
  end

  resources :matches, only: [ :index, :show ] do
    member do
      patch :confirm
      patch :dispute
      patch :correct
    end
  end

  resources :players, only: [ :index, :show ]

  # Public, but only to someone who was handed the link.
  get "i/:token", to: "invites#show", as: :invite

  resources :conversations, only: [ :index, :show ] do
    resources :messages, only: [ :index, :create ]
    member do
      post  :read
      patch :accept
      patch :decline
    end
  end
  post "conversations/with/:user_id", to: "conversations#open"

  resources :blocks, only: [ :index, :create ]
  delete "blocks/:user_id", to: "blocks#destroy"

  resources :notifications, only: [ :index ] do
    member { post :read }
    collection { post :read_all }
  end
end
