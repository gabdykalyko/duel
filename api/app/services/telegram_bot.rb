require "net/http"

# The Bot API, as much of it as Duel uses: the bot that signs people in
# (TelegramUpdate) and gives a new account its Telegram photo (TelegramPhotoJob).
# The same shape as dentistry's Auth::Services::TelegramBot.
#
# TELEGRAM_BOT_TOKEN turns it on. Without it nothing is sent; development then
# signs in through a stand-in for the bot (Dev::TelegramLoginsController), and
# production has no way in, which the sign-in screen says.
module TelegramBot
  API = "https://api.telegram.org".freeze

  class Failed < StandardError; end

  module_function

  def configured?
    token.present?
  end

  def token
    ENV["TELEGRAM_BOT_TOKEN"].presence
  end

  # Development without a bot token: the "bot" is a page on the API itself
  # (Dev::TelegramLoginsController), so signing in needs no Telegram at all.
  # Never in production, and never in tests, which talk to the real flow.
  def stand_in?
    !configured? && Rails.env.development?
  end

  # The bot's @username for t.me links, asked once per process.
  def username
    return nil unless configured?

    @username ||= call("getMe").dig("result", "username")
  rescue Failed
    nil
  end

  def reset_username!
    @username = nil
  end

  # Telegram echoes this in a header on every webhook call, so only Telegram
  # can post updates. Derived from secret_key_base: nothing extra to manage.
  def webhook_secret
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "telegram-webhook")
  end

  def send_message(chat_id:, text:, **params)
    call("sendMessage", chat_id: chat_id, text: text, link_preview_options: { is_disabled: true }, **params)
  end

  # Raises Failed when Telegram says no. Never puts the token (it is in the
  # URL) into a log or an error.
  def call(method, params = {})
    raise Failed, "TELEGRAM_BOT_TOKEN is not set" unless configured?

    uri = URI("#{API}/bot#{token}/#{method}")
    request = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
    request.body = params.to_json
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end
    body = JSON.parse(response.body)
    raise Failed, "#{method}: #{body['description']}" unless body["ok"]

    body
  rescue JSON::ParserError, SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Failed, "#{method}: #{e.class}"
  end

  # A file the bot can see (a profile photo), as bytes. Nil when it is not
  # there or too big to be a photo.
  def download(file_id, max_bytes:)
    path = call("getFile", file_id: file_id).dig("result", "file_path")
    return nil if path.blank?

    uri = URI("#{API}/file/bot#{token}/#{path}")
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 15) do |http|
      http.request(Net::HTTP::Get.new(uri))
    end
    return nil unless response.is_a?(Net::HTTPSuccess) && response.body.bytesize <= max_bytes

    response.body
  rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError => e
    raise Failed, "download: #{e.class}"
  end
end
