# Signs in over the real endpoints so request specs exercise the same JWT path
# clients do, rather than stubbing warden: POST /auth/telegram, the bot's
# confirmation (TelegramLogin#confirm_with!, as the webhook would call it),
# then POST /auth/telegram/poll, which hands out the token.
module ApiHelpers
  def auth_headers_for(user)
    user.update!(telegram_id: next_telegram_id) if user.telegram_id.nil?
    token = SecureRandom.alphanumeric(32)
    secret = SecureRandom.alphanumeric(43)

    post "/auth/telegram", params: { token: token, secret: secret, accept_terms: true }, as: :json
    raise "sign-in start failed: #{response.status} #{response.body}" unless response.successful?

    TelegramLogin.find_by!(token: token).confirm_with!("id" => user.telegram_id, "username" => user.telegram_username)
    post "/auth/telegram/poll", params: { token: token, secret: secret }, as: :json
    raise "login failed: #{response.status} #{response.body}" unless response.successful?
    authorization = response.headers["Authorization"]

    # Devise needs session middleware in this API (see config/application.rb),
    # so a login also leaves a cookie. Integration tests keep the jar between
    # requests, which would let the first user logged in win over every later
    # Authorization header. Drop it and let the JWT be the only credential.
    reset!

    { "Authorization" => authorization }
  end

  def json
    JSON.parse(response.body)
  end

  # Guards the leaderboard and inbox against regressing into a query per row.
  def count_queries
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].to_s.match?(/SCHEMA|TRANSACTION/) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end
end
