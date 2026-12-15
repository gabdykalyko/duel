Rails.application.routes.draw do
  mount_avo
  # Keeps the Devise mapping (warden needs it to resolve the :user scope) while
  # generating none of its routes — there is no password to post anywhere.
  devise_for :users, skip: :all

  # The app's old web build (ADR 0001): every /app/... address is now a
  # permanent redirect to the same page of the site (AppRedirectsController).
  get "app(/*rest)", to: "app_redirects#show", format: false

  # The old web client's addresses (web/src/App.tsx until December 2026), to
  # the same screen on the site, the query kept; /about and /rules are on the
  # landing. Pages only: the same path through /api is never one of these.
  old_address = lambda do |to|
    redirect { |params, request| [ "#{to}#{"/#{params[:rest]}" if params[:rest]}", request.query_string.presence ].compact.join("?") }
  end
  constraints Constraints::PageRequest do
    get "leaderboard(/*rest)", to: old_address.("/rating"), format: false
    get "signup(/*rest)", to: old_address.("/login"), format: false
    get "welcome(/*rest)", to: old_address.("/onboarding"), format: false
    get "about", to: old_address.("/"), format: false
    get "rules", to: old_address.("/"), format: false
  end

  # The site after sign-in (ADR 0002; SiteController): pages on short paths
  # that the API often has too (/faq, /players/12), so a page is only what a
  # browser asks for (Constraints::SitePage); the clients' JSON calls, and
  # anything through /api, still reach the API below. The sign-in page is
  # also in Kazakh under /kk, like the public pages.
  scope "(:locale)", locale: /kk/ do
    constraints Constraints::PageRequest do
      get "login", to: "site/sessions#new", as: :site_login
    end
  end
  constraints Constraints::SitePage do
    delete "logout", to: "site/sessions#destroy", as: :site_logout
    get    "terms/accept", to: "site/terms#show", as: :site_terms
    patch  "terms/accept", to: "site/terms#update"
    get    "onboarding", to: "site/onboarding#show", as: :site_onboarding
    patch  "onboarding/profile", to: "site/onboarding#profile", as: :site_onboarding_profile
    post   "onboarding/level", to: "site/onboarding#level", as: :site_onboarding_level
    get    "onboarding/questions", to: "site/onboarding#questions", as: :site_onboarding_questions
    post   "onboarding/questions", to: "site/onboarding#assess"
    post   "onboarding/skip", to: "site/onboarding#skip", as: :site_onboarding_skip
    get    "onboarding/done", to: "site/onboarding#done", as: :site_onboarding_done
    get    "faq", to: "site/info#faq", as: :site_faq
    get    "whats-new", to: "site/info#whats_new", as: :site_whats_new
    get    "rating", to: "site/rating#index", as: :site_rating
    get    "rating/how", to: "site/rating#how", as: :site_rating_how
    get    "ladders", to: "site/ladders#index", as: :site_ladders
    post   "ladders/:id/rung", to: "site/ladders#join", as: :site_ladder_join
    patch  "ladders/:id/rung", to: "site/ladders#away", as: :site_ladder_away
    delete "ladders/:id/rung", to: "site/ladders#leave", as: :site_ladder_leave
    post   "ladders/:id/challenges", to: "site/ladders#challenge", as: :site_ladder_challenge
    get    "league", to: "site/league#index", as: :site_league
    post   "league/seasons/:id/entry", to: "site/league#join", as: :site_league_join
    delete "league/seasons/:id/entry", to: "site/league#leave", as: :site_league_leave
    post   "league/seasons/:id/recap/share", to: "site/league#share", as: :site_league_share
    get    "games", to: "site/games#index", as: :site_games
    get    "games/new", to: "site/games#new", as: :site_new_game
    post   "games", to: "site/games#create"
    post   "games/:id/responses", to: "site/games#respond", as: :site_game_respond
    patch  "games/:id/withdraw", to: "site/games#withdraw", as: :site_game_withdraw
    get    "players/:id", to: "site/players#show", as: :site_player, constraints: { id: /\d+/ }
    post   "players/:id/challenges", to: "site/players#challenge", as: :site_player_challenge
    post   "players/:id/conversation", to: "site/chats#open", as: :site_player_conversation
    post   "players/:id/block", to: "site/players#block", as: :site_player_block
    post   "players/:id/reports", to: "site/players#report", as: :site_player_reports
    # Chat: the app's paths (/chat, /chat/12); the API's are /conversations.
    get    "chat", to: "site/chats#index", as: :site_chats
    get    "chat/:id", to: "site/chats#show", as: :site_chat, constraints: { id: /\d+/ }
    post   "chat/:id/messages", to: "site/chats#message", as: :site_chat_messages
    # «Игры»: the viewer's challenges and their results, on the API's paths.
    get    "challenges", to: "site/challenges#index", as: :site_challenges
    get    "challenges/:id", to: "site/challenges#show", constraints: { id: /\d+/ }
    post   "challenges/:id/accept", to: "site/challenges#accept", as: :site_challenge_accept
    post   "challenges/:id/decline", to: "site/challenges#decline", as: :site_challenge_decline
    post   "challenges/:id/cancel", to: "site/challenges#cancel", as: :site_challenge_cancel
    patch  "challenges/:id/schedule", to: "site/challenges#schedule", as: :site_challenge_schedule
    post   "challenges/:id/attend", to: "site/challenges#attend", as: :site_challenge_attend
    post   "challenges/:id/no_show", to: "site/challenges#no_show", as: :site_challenge_no_show
    post   "challenges/:id/matches", to: "site/matches#create", as: :site_challenge_matches
    post   "matches/:id/confirm", to: "site/matches#confirm", as: :site_match_confirm
    post   "matches/:id/dispute", to: "site/matches#dispute", as: :site_match_dispute
    patch  "matches/:id/correct", to: "site/matches#correct", as: :site_match_correct
    post   "matches/:id/feedback", to: "site/matches#feedback", as: :site_match_feedback
    post   "matches/:id/share", to: "site/matches#share", as: :site_match_share
    # Weekend arenas: the list is on /league; the host's actions are the API's paths.
    get    "arenas", to: redirect("/league#arenas")
    get    "arenas/:id", to: "site/arenas#show", as: :site_arena, constraints: { id: /\d+/ }
    post   "arenas/:id/check_in", to: "site/arenas#check_in", as: :site_arena_check_in
    patch  "arenas/:id/pause", to: "site/arenas#pause", as: :site_arena_pause
    post   "arenas/:id/start", to: "site/arenas#start", as: :site_arena_start
    post   "arenas/:id/finish", to: "site/arenas#finish", as: :site_arena_finish
    post   "arenas/:id/games/:game_id/result", to: "site/arenas#result", as: :site_arena_result
    post   "arenas/:id/games/:game_id/cancel", to: "site/arenas#cancel_game", as: :site_arena_cancel_game
    patch  "arenas/:id/players/:user_id", to: "site/arenas#pause_player", as: :site_arena_player
    # The bell and the profile, on the app's paths.
    get    "notifications", to: "site/notifications#index", as: :site_notifications
    post   "notifications/read_all", to: "site/notifications#read_all", as: :site_notifications_read_all
    post   "notifications/:id/open", to: "site/notifications#open", as: :site_notification_open
    get    "me", to: "site/me#show", as: :site_me
    patch  "me", to: "site/me#update"
    delete "me", to: "site/me#destroy"
    post   "me/photo", to: "site/me#photo", as: :site_me_photo
    delete "me/photo", to: "site/me#remove_photo"
    post   "me/courts/:id", to: "site/me#follow", as: :site_me_court
    delete "me/courts/:id", to: "site/me#unfollow"
    delete "me/blocks/:user_id", to: "site/me#unblock", as: :site_me_block
    post   "me/recap/share", to: "site/me#share_recap", as: :site_me_recap_share
    post   "support/conversation", to: "site/me#support", as: :site_support
  end

  # Signing up and signing in are the same act: "Войти через Telegram", then
  # a confirmation in the bot (TelegramLoginsController).
  get    "auth/telegram",      to: "telegram_logins#show"
  post   "auth/telegram",      to: "telegram_logins#create"
  post   "auth/telegram/poll", to: "telegram_logins#poll"
  # The web build: the same poll, answered with the session cookie, not a JWT.
  post   "auth/telegram/session", to: "telegram_logins#session_poll"
  get    "auth/csrf",          to: "telegram_logins#csrf"
  delete "logout",             to: "telegram_logins#destroy"
  # The bot's updates, from Telegram (bin/rails telegram:set_webhook).
  post   "telegram/webhook",   to: "telegram_webhook#create"

  # Development without a bot: a page that stands in for it.
  if Rails.env.development?
    get  "dev/telegram/:token", to: "dev/telegram_logins#show"
    post "dev/telegram/:token", to: "dev/telegram_logins#update"
  end

  get "up" => "rails/health#show", as: :rails_health_check

  # Universal links (iOS) and app links (Android): AppLinksController.
  get ".well-known/apple-app-site-association", to: "app_links#apple", format: false
  get ".well-known/assetlinks.json", to: "app_links#android", format: false

  # The public pages (PagesController): the landing, a player's card by link
  # and the documents, Russian at the bare path and Kazakh under /kk. Ahead of
  # the API's own GET /i/:token, which answers JSON to the clients
  # (Constraints::PageRequest tells the two apart).
  scope "(:locale)", locale: /kk/ do
    constraints Constraints::PageRequest do
      root "pages#home", as: :home
      get "i/:token", to: "pages#invite", as: :public_invite
      get "terms", to: "pages#document", defaults: { id: "terms" }, as: :terms
      get "privacy", to: "pages#document", defaults: { id: "privacy" }, as: :privacy
    end
  end

  # DELETE /me is account deletion — see AccountDeletion.
  resource :me, only: [ :show, :update, :destroy ], controller: :me
  post   "me/photo", to: "me#upload_photo"
  delete "me/photo", to: "me#remove_photo"
  patch  "me/level", to: "me#set_level"
  post   "me/onboarding/skip", to: "me#skip_onboarding"
  patch  "me/terms", to: "me#accept_terms"
  get    "me/recap", to: "me#recap"
  post   "me/recap/share", to: "me#share_recap"

  resources :sports, only: [ :index ]
  # Terms of use and privacy policy, public.
  get "legal/:id", to: "legal#show", as: :legal, constraints: { id: /terms|privacy/ }
  resources :courts, only: [ :index ] do
    member do
      post   :follow
      delete :follow, action: :unfollow
    end
  end
  resources :cities, only: [ :index ]

  resources :challenges, only: [ :index, :show, :create ] do
    member do
      patch :accept
      patch :decline
      patch :cancel
      patch :attend
      patch :no_show
      patch :schedule
    end
    resources :matches, only: [ :create ]
  end

  # "Free then, there — who's in?" A response is a challenge to the author.
  resources :open_games, only: [ :index, :show, :create ] do
    member do
      post  :respond
      patch :withdraw
    end
  end

  # A flex league: what is on, signing up, the tables. Seasons are run from Avo.
  get    "league", to: "league#index"
  post   "league/seasons/:id/entry", to: "league#join", as: :league_join
  delete "league/seasons/:id/entry", to: "league#leave", as: :league_leave
  get    "league/seasons/:id/recap", to: "league#recap", as: :league_recap
  post   "league/seasons/:id/recap/share", to: "league#share_recap", as: :league_recap_share
  # Club ladders: the list, and a player's own place on one. Challenging goes
  # through POST /challenges with ladder_id.
  # Weekend arenas: players check in and pause; the host runs the rest.
  resources :arenas, only: [ :index, :show ] do
    member do
      post  :check_in
      patch :pause
      post  :start
      post  :finish
      post  "games/:game_id/result", action: :result, as: :game_result
      post  "games/:game_id/cancel", action: :cancel_game, as: :game_cancel
      patch "players/:user_id", action: :pause_player, as: :player
    end
  end
  get    "ladders", to: "ladders#index"
  post   "ladders/:id/rung", to: "ladders#join", as: :ladder_join
  patch  "ladders/:id/rung", to: "ladders#update", as: :ladder_rung
  delete "ladders/:id/rung", to: "ladders#leave", as: :ladder_leave

  resources :matches, only: [ :index, :show ] do
    member do
      patch :confirm
      patch :dispute
      patch :correct
      post  :share
      post  :feedback
    end
  end

  resources :players, only: [ :index, :show ]

  # Public, but only to someone who was handed the link.
  get "i/:token", to: "invites#show", as: :invite

  # A shared match: the page WhatsApp and Telegram unfurl, and its picture.
  get "s/:token", to: "share#show", as: :share, format: false
  get "s/:token/card.png", to: "share#image", as: :share_image, format: false
  # A shared year in numbers.
  get "s/y/:token", to: "year_share#show", as: :year_share, format: false
  get "s/y/:token/card.png", to: "year_share#image", as: :year_share_image, format: false

  resources :conversations, only: [ :index, :show ] do
    resources :messages, only: [ :index, :create ]
    member do
      post :read
    end
  end
  post "conversations/with/:user_id", to: "conversations#open"

  # "What's new", from config/changelog.yml.
  get "changelog", to: "changelog#index"
  # Questions and answers, from config/faq.yml.
  get "faq", to: "faq#index"

  # "Write to the developer" — see SupportController.
  get  "support", to: "support#show"
  post "support/conversation", to: "support#create"

  resources :blocks, only: [ :index, :create ]
  delete "blocks/:user_id", to: "blocks#destroy"

  # Blocking is silent by design; this is how the operator finds out.
  resources :reports, only: [ :index, :create ]

  # The app's phone, for push (PushDevicesController).
  post   "push_devices", to: "push_devices#create"
  delete "push_devices", to: "push_devices#destroy"

  resources :notifications, only: [ :index ] do
    member { post :read }
    collection { post :read_all }
  end
end
