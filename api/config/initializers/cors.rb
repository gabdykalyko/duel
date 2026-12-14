# Allow web/mobile dev clients to call the API across origins.
# Tighten allowed origins for production via the DUEL_CORS_ORIGINS env var.
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins ENV["DUEL_CORS_ORIGINS"]&.split(",") || [
      "http://localhost:5180", "http://127.0.0.1:5180",     # web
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
