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

    # Session middleware re-enabled for Devise compatibility.
    # JWT clients ignore the session cookie; only kept so Devise's
    # controllers don't blow up on session writes.
    config.middleware.use ActionDispatch::Cookies
    config.middleware.use ActionDispatch::Session::CookieStore, key: "_duel_session"
    config.middleware.use ActionDispatch::Flash
    # Avo's edit and delete forms are POSTs carrying `_method`; without this an
    # operator could open a record but never save or delete it ("No route
    # matches [POST]"). JSON clients send real PATCH and DELETE and are not
    # affected.
    config.middleware.use Rack::MethodOverride

    # The Docker image puts the built web client in public/ and serves it from
    # this process (lib/middleware/web_client.rb). Ahead of the static server,
    # so index.html is answered with no-cache rather than a year-long cache.
    if Rails.root.join("public/index.html").exist?
      config.middleware.insert_before 0, WebClient, root: Rails.root.join("public")
    end
  end
end
