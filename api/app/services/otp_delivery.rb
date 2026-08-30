# Sends a one-time code over whichever channel the person chose.
#
# Kazakhstan does not run on SMS alone — WhatsApp and Telegram carry codes for
# most local services, and both are far cheaper per message than a text. The
# channel is part of the interface from the start so SMS never quietly becomes
# the only path.
#
# The adapter is chosen by configuration, so development and tests never need a
# provider account: in development the code is printed to the log, in tests it
# is captured. Wiring a real provider means adding one adapter class.
module OtpDelivery
  class UnsupportedChannel < StandardError; end
  class NoProviderConfigured < StandardError; end

  module_function

  def deliver(phone:, code:, channel:)
    adapter.deliver(phone: phone, code: code, channel: channel.to_s)
  end

  def adapter
    @adapter ||= configured_adapter || default_adapter
  end

  # `config.x.anything` answers with an empty OrderedOptions rather than nil, and
  # OrderedOptions answers every method with nil and every respond_to? with true
  # — so neither a plain `||` fallback nor a duck-type check catches an unset
  # value, and delivery became a silent no-op that still reported success.
  # Nothing but a real object counts.
  def configured_adapter
    candidate = Rails.application.config.x.otp_adapter
    return nil if candidate.blank? || candidate.is_a?(ActiveSupport::OrderedOptions)

    candidate
  end

  # Development and test print or capture the code. Production must not: an app
  # that cannot deliver a code cannot let anybody in, and it should say so
  # rather than answer "sent" to a message that went nowhere.
  def default_adapter
    raise NoProviderConfigured, "No OTP provider configured. Set config.x.otp_adapter." if Rails.env.production?

    Console
  end

  def adapter=(other)
    @adapter = other
  end

  # Development: the code goes to the log, where whoever is testing can read it.
  module Console
    module_function

    def deliver(phone:, code:, channel:)
      Rails.logger.info("[OTP] #{channel} -> #{phone}: #{code}")
      true
    end
  end

  # Tests: nothing leaves the process, and examples can read what was sent.
  class Capturing
    attr_reader :sent

    def initialize = @sent = []

    def deliver(phone:, code:, channel:)
      @sent << { phone: phone, code: code, channel: channel }
      true
    end

    def last_code_for(phone) = @sent.reverse.find { |m| m[:phone] == phone }&.fetch(:code)
  end
end
