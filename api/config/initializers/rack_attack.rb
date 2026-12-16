# Signing in through Telegram costs nothing to send, but every press makes a
# row and the waiting client polls every two seconds. These limits stop a
# single source hammering the app; TelegramLogin's single-use claim and
# ten-minute life are what actually keep a sign-in safe.
class Rack::Attack
  # Solid Cache in production (Rails.cache, config/cache.yml), so the count
  # survives a restart and would be shared by a second process; in-process
  # memory elsewhere (the test and development cache stores keep nothing).
  self.cache.store =
    if Rails.env.production?
      Rails.cache
    else
      ActiveSupport::Cache::MemoryStore.new
    end

  # Starting a sign-in: far more than a person presses, far fewer than a
  # script filling the table.
  throttle("auth/telegram by ip", limit: 20, period: 15.minutes) do |req|
    req.ip if req.post? && req.path == "/auth/telegram"
  end

  # Waiting for the bot: one poll every two seconds for up to ten minutes is
  # 300; a few people behind one carrier NAT need room above that.
  POLL_PATH = "/auth/telegram/poll".freeze
  throttle("auth/telegram/poll by ip", limit: 1000, period: 10.minutes) do |req|
    req.ip if req.post? && req.path == POLL_PATH
  end

  # A blunt ceiling on everything else, well above what a person can produce.
  # The poll has its own limit above, and Telegram's webhook comes from a few
  # addresses carrying everybody's presses.
  throttle("requests by ip", limit: 300, period: 5.minutes) do |req|
    req.ip unless req.path == POLL_PATH || req.path == "/telegram/webhook"
  end

  # Avo is behind HTTP basic auth only, open to the internet. Ten wrong
  # passwords from one address in ten minutes close /avo to that address for
  # an hour; right ones and the browser's first, credential-less request do
  # not count. (The blunt ceiling above alone allowed ~3,600 tries an hour.)
  AVO_PATH = %r{\A/avo(/|\z)}
  blocklist("avo: wrong passwords by ip") do |req|
    next false unless AVO_PATH.match?(req.path)

    Rack::Attack::Fail2Ban.filter("avo-basic-#{req.ip}", maxretry: 10, findtime: 10.minutes, bantime: 1.hour) do
      AdminCredentials.wrong?(req.env)
    end
  end

  self.throttled_responder = lambda do |request|
    retry_after = (request.env["rack.attack.match_data"] || {})[:period]
    [
      429,
      { "Content-Type" => "application/json", "Retry-After" => retry_after.to_s },
      [ { error: I18n.t("auth.too_many_requests", default: "Too many requests. Try again later.") }.to_json ]
    ]
  end
end
