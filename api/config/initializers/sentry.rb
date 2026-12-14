# Error reports to sentry.io, silent until SENTRY_DSN is set (STANDARDS §5):
# no DSN, no client, no network calls — development, tests and a deploy that
# has not been given one behave exactly as before.
return if ENV["SENTRY_DSN"].blank?

Sentry.init do |config|
  config.dsn = ENV.fetch("SENTRY_DSN")
  config.environment = Rails.env

  # Which build an error came from, so "first seen in this release" points at
  # a deploy. The image bakes in SOURCE_COMMIT (Dockerfile); SENTRY_RELEASE
  # wins if set.
  release = ENV["SENTRY_RELEASE"].presence || ENV["SOURCE_COMMIT"].presence
  config.release = release if release
  config.breadcrumbs_logger = %i[active_support_logger]

  # Players' data stays in the country (STANDARDS §4): no IP, no cookies, no
  # request bodies, no user — a stack trace is enough to fix a bug.
  config.send_default_pii = false

  config.before_send = lambda do |event, _hint|
    SentryScrubber.call(event)
  end
end
