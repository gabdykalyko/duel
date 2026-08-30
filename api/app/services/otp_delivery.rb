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

  module_function

  def deliver(phone:, code:, channel:)
    adapter.deliver(phone: phone, code: code, channel: channel.to_s)
  end

  def adapter
    @adapter ||= Rails.application.config.x.otp_adapter || Console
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
