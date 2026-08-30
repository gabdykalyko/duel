# Every one-time code costs money to deliver, so the endpoint that sends them
# must not be an open tap. PhoneVerification enforces its own per-number ceiling
# in the database — that one is authoritative and survives a cold cache — and
# these limits sit in front of it to stop a single source hammering the app at
# all, including guessing codes and walking the API.
class Rack::Attack
  # Redis in production so the count is shared across processes; in-process
  # memory elsewhere, where there is only one.
  self.cache.store =
    if ENV["REDIS_URL"].present?
      ActiveSupport::Cache::RedisCacheStore.new(url: ENV["REDIS_URL"])
    else
      ActiveSupport::Cache::MemoryStore.new
    end

  # Sending codes: tight, because each one is a paid message.
  throttle("otp/request by ip", limit: 10, period: 1.hour) do |req|
    req.ip if req.post? && req.path == "/otp/request"
  end

  throttle("otp/request by phone", limit: 5, period: 1.hour) do |req|
    PhoneNumber.normalize(req.params["phone"]) if req.post? && req.path == "/otp/request"
  end

  # Guessing codes. PhoneVerification also stops after five tries against one
  # code; this stops someone cycling through fresh ones.
  throttle("otp/verify by ip", limit: 20, period: 15.minutes) do |req|
    req.ip if req.post? && req.path == "/otp/verify"
  end

  # A blunt ceiling on everything else, well above what a person can produce.
  throttle("requests by ip", limit: 300, period: 5.minutes, &:ip)

  self.throttled_responder = lambda do |request|
    retry_after = (request.env["rack.attack.match_data"] || {})[:period]
    [
      429,
      { "Content-Type" => "application/json", "Retry-After" => retry_after.to_s },
      [ { error: I18n.t("auth.too_many_requests", default: "Too many requests. Try again later.") }.to_json ]
    ]
  end
end
