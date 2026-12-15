require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

require_relative "../lib/middleware/api_prefix"
require_relative "../lib/middleware/web_client"

module Api
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets middleware tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    config.middleware.use Rack::Attack

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # i18n: Russian default; Kazakh and English supported. Fall back to English if a key is missing.
    config.i18n.available_locales = [ :ru, :kk, :en ]
    config.i18n.default_locale = :ru
    config.i18n.fallbacks = [ :en ]

    # The web build of the app (/app) signs in with this cookie session
    # (docs/decisions.md, "The web build signs in with a cookie, the phone
    # with a token"): httpOnly, so no script on the page can read it, Lax, so
    # a cross-site POST does not carry it, and Secure where the site is https.
    # The phone app sends a Bearer JWT and never gets a session. Avo uses the
    # same cookie for its own CSRF token.
    config.middleware.use ActionDispatch::Cookies
    config.middleware.use ActionDispatch::Session::CookieStore,
      key: "_duel_session", httponly: true, same_site: :lax,
      secure: Rails.env.production?, expire_after: 30.days
    config.middleware.use ActionDispatch::Flash
    # Avo's edit and delete forms are POSTs carrying `_method`; without this an
    # operator could open a record but never save or delete it ("No route
    # matches [POST]"). JSON clients send real PATCH and DELETE and are not
    # affected.
    config.middleware.use Rack::MethodOverride

    # /api/... is the API in every environment (lib/middleware/api_prefix.rb),
    # ahead of everything, so the rest of the stack sees the API's own path.
    config.middleware.insert_before 0, ApiPrefix

    # The Docker image puts the built clients in public/ (the app's web build
    # in public/app) and serves them from this process
    # (lib/middleware/web_client.rb). Ahead of the static server, so an
    # index.html is answered with no-cache rather than a year-long cache.
    # Never in tests: a web build left in public/app on a developer's machine
    # would redirect the old web-client paths the request specs call.
    if !Rails.env.test? && WebClient.installable?(Rails.root.join("public"))
      config.middleware.insert_after ApiPrefix, WebClient, root: Rails.root.join("public")
    end
  end
end
