# The Telegram bot, for specs: "configured" as @duel_test_bot, and every call
# it would make to Telegram written down in `telegram_sent` instead.
module TelegramHelpers
  def stub_telegram_bot
    sent = (@telegram_sent = [])
    allow(TelegramBot).to receive_messages(configured?: true, username: "duel_test_bot")
    allow(TelegramBot).to receive(:call) do |method, params = {}|
      sent << [ method, params ]
      { "ok" => true, "result" => {} }
    end
  end

  def telegram_sent = @telegram_sent

  # The whole sign-in as a client and the bot see it: start, "✅ Подтвердить"
  # pressed by the Telegram user `from`, one poll. Leaves the poll's response.
  def telegram_sign_in(from, accept_terms: true)
    token = SecureRandom.alphanumeric(32)
    secret = SecureRandom.alphanumeric(43)
    post "/auth/telegram", params: { token: token, secret: secret, accept_terms: accept_terms }, as: :json
    return response unless response.successful?

    TelegramLogin.find_by!(token: token).confirm_with!(from)
    post "/auth/telegram/poll", params: { token: token, secret: secret }, as: :json
    response
  end

  def next_telegram_id
    @next_telegram_id = (@next_telegram_id || 700_000_000) + 1
  end
end

RSpec.configure do |config|
  config.include TelegramHelpers
end
