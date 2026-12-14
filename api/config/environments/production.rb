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

  # Store uploaded files on Cloudinary in production (see config/storage.yml).
  #
  # It used to fall back to :local so a deploy worked before the Cloudinary
  # keys were added. On Render — or any host that rebuilds the filesystem — the
  # disk goes away with the container, so that fallback quietly threw away
  # every profile photo at the next release and nothing said so. Fail closed,
  # the way Avo does: set ALLOW_LOCAL_STORAGE=1 only where the disk survives.
  config.active_storage.service =
    if ENV["CLOUDINARY_CLOUD_NAME"].present?
      :cloudinary
    elsif ENV["ALLOW_LOCAL_STORAGE"].present?
      :local
    else
      raise "No file storage configured. Set CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY and " \
            "CLOUDINARY_API_SECRET, or ALLOW_LOCAL_STORAGE=1 if this host keeps its disk."
    end

  # Where a WebSocket may be opened from. Unset, Action Cable allows only the
  # app's own host, which is right for a same-origin deploy; the web client and
  # the phone are not that, so they come from DUEL_CORS_ORIGINS. A native
  # client sends no Origin at all — see the note in development.rb.
  if ENV["DUEL_CORS_ORIGINS"].present?
    config.action_cable.allowed_request_origins =
      [ ->(origin) { origin.blank? } ] + ENV["DUEL_CORS_ORIGINS"].split(",").map(&:strip)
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

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
