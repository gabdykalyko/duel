# Lets the app's web build in development (Metro on another port) call the API.
# Production names its origins in CORS_ORIGINS (DUEL_CORS_ORIGINS before
# STANDARDS §3 named it; still read).
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins (ENV["CORS_ORIGINS"].presence || ENV["DUEL_CORS_ORIGINS"].presence)&.split(",") || [
      "http://localhost:8081", "http://127.0.0.1:8081",     # expo web dev
      "http://localhost:19006", "http://127.0.0.1:19006"   # expo legacy web
    ]

    # credentials: the web build in development (Metro on :8081) calls the API
    # on :3030 with its session cookie. Production is one origin and needs none.
    resource "*",
      headers: :any,
      credentials: true,
      expose: [ "Authorization" ],
      methods: [ :get, :post, :put, :patch, :delete, :options, :head ]
  end
end
