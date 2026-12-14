# Telegram posts the bot's updates here (TelegramUpdate). The address is
# public, so the secret header — which Telegram echoes on every call since
# `bin/rails telegram:set_webhook` gave it — proves the sender is Telegram.
class TelegramWebhookController < ActionController::API
  # Not ApplicationController: no locale, no session and no CSRF token —
  # Telegram's servers are not a browser, and the secret header is the proof.
  def create
    given = request.headers["X-Telegram-Bot-Api-Secret-Token"].to_s
    unless TelegramBot.configured? && ActiveSupport::SecurityUtils.secure_compare(given, TelegramBot.webhook_secret)
      return head :unauthorized
    end

    TelegramUpdate.new(request.request_parameters.deep_stringify_keys).call
    head :ok
  rescue StandardError => e
    # Answered with 200 anyway: Telegram retries a failed update for a long
    # time, and one bad update must not hold up every one after it.
    Rails.error.report(e, handled: true)
    Rails.logger.error("[telegram] update failed: #{e.class}: #{e.message}")
    head :ok
  end
end
