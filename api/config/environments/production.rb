require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Where uploaded photos live (config/storage.yml), named the same way in
  # every project (STANDARDS §4): ACTIVE_STORAGE_SERVICE=local on the
  # duel-storage volume, or s3 with the S3_* variables (PS Cloud's object
  # storage). No silent fallback: a host that rebuilds its filesystem threw
  # away every photo at the next release once, and nothing said so. The old
  # ALLOW_LOCAL_STORAGE=1 still means local, so a deploy that set it keeps
  # working.
  storage = ENV["ACTIVE_STORAGE_SERVICE"].presence || ("local" if ENV["ALLOW_LOCAL_STORAGE"].present?)
  unless %w[local s3].include?(storage)
    raise "No file storage configured. Set ACTIVE_STORAGE_SERVICE=local (a disk that persists) " \
          "or ACTIVE_STORAGE_SERVICE=s3 with S3_ENDPOINT, S3_BUCKET, S3_REGION, S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY."
  end
  config.active_storage.service = storage.to_sym

  # Where a WebSocket may be opened from. Unset, Action Cable allows only the
  # app's own host, which is right for the web build (same origin); the phone
  # is not that, so they come from CORS_ORIGINS (DUEL_CORS_ORIGINS before
  # STANDARDS §3 named it; still read). A native client sends no Origin at
  # all — see the note in development.rb.
  cors_origins = ENV["CORS_ORIGINS"].presence || ENV["DUEL_CORS_ORIGINS"].presence
  if cors_origins
    config.action_cable.allowed_request_origins =
      [ ->(origin) { origin.blank? } ] + cors_origins.split(",").map(&:strip)
  end

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint: the
  # container's health check calls it over plain http on localhost.
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Photo URLs are built outside a request (serializers, APP_HOST), where Rails
  # would otherwise default to http:// and an https page would load them as
  # mixed content.
  Rails.application.routes.default_url_options[:protocol] = "https"

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Solid Cache in the main database (config/cache.yml): Rack::Attack's
  # counters and the per-player limits.
  config.cache_store = :solid_cache_store

  # Solid Queue in the main database, not :async: the 48h MatchAutoConfirmJob
  # has to outlive a deploy or a crash, and :async keeps its queue in this
  # process's memory. The jobs run inside Puma (config/puma.rb), and the
  # hourly OverdueSweepJob (config/recurring.yml) is the floor under them.
  config.active_job.queue_adapter = :solid_queue

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  config.action_mailer.default_url_options = { host: "example.com" }

  # Specify outgoing SMTP server. Remember to add smtp/* credentials via bin/rails credentials:edit.
  # config.action_mailer.smtp_settings = {
  #   user_name: Rails.application.credentials.dig(:smtp, :user_name),
  #   password: Rails.application.credentials.dig(:smtp, :password),
  #   address: "smtp.example.com",
  #   port: 587,
  #   authentication: :plain
  # }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # DNS rebinding and Host-header protection: only the site's own host
  # (APP_HOST, which docker-compose.yaml always sets) and any in ALLOWED_HOSTS
  # (comma-separated). Without APP_HOST — a bare `docker run`, as CI's boot
  # check — nothing is enforced. /up stays open to the container's own
  # healthcheck on localhost.
  if (app_host = ENV["APP_HOST"].presence)
    config.hosts = [ app_host, *ENV["ALLOWED_HOSTS"].to_s.split(",").map(&:strip).reject(&:empty?) ]
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
  end
end
