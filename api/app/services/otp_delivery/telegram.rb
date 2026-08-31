module OtpDelivery
  # Delivers a one-time code through Telegram's Gateway API.
  #
  # We hand Telegram our own code instead of letting it generate one. The code
  # is already issued, hashed and attempt-limited by PhoneVerification, and
  # delegating generation would split those limits across two systems that
  # cannot see each other's counters.
  #
  # Two things to know before this becomes the only channel: it costs $0.01 per
  # delivered message, and it reaches only numbers that have a Telegram account.
  # Testing against your own number is free.
  class Telegram
    ENDPOINT = "https://gatewayapi.telegram.org/sendVerificationMessage".freeze
    CHANNELS = [ "telegram" ].freeze

    class DeliveryFailed < StandardError; end

    # `http` is the seam tests replace: a call taking (url, headers, body) and
    # answering a parsed Hash.
    def initialize(token:, ttl: PhoneVerification::EXPIRES_AFTER.to_i, http: nil)
      @token = token
      @ttl = ttl
      @http = http || method(:post_json)
    end

    def channels
      CHANNELS
    end

    def deliver(phone:, code:, channel:)
      raise UnsupportedChannel, "#{self.class} cannot send over #{channel}" unless CHANNELS.include?(channel.to_s)

      body = @http.call(
        ENDPOINT,
        { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json" },
        { phone_number: phone, code: code, ttl: @ttl }
      )

      # Anything raised here is retried by the job that called it.
      raise DeliveryFailed, failure_of(body) unless body.is_a?(Hash) && body["ok"]

      body.dig("result", "request_id")
    end

    private

    def failure_of(body)
      body.is_a?(Hash) ? body["error"].presence || "unknown error" : "unparseable response"
    end

    def post_json(url, headers, payload)
      uri = URI(url)
      request = Net::HTTP::Post.new(uri, headers)
      request.body = payload.to_json

      response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        http.request(request)
      end

      JSON.parse(response.body)
    rescue JSON::ParserError
      { "ok" => false, "error" => "unparseable response" }
    end
  end
end
