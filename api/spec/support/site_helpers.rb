# Signs in to the site the way a browser does (ADR 0002): the sign-in page's
# script starts a Telegram login, the bot confirms it, and the cookie poll
# (POST /auth/telegram/session, with the session's CSRF token) sets the
# session cookie. The integration session keeps it for the requests after.
module SiteHelpers
  HTML = { "Accept" => "text/html,application/xhtml+xml" }.freeze
  TURBO = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }.freeze

  def sign_in_on_site(user)
    user.update!(telegram_id: next_telegram_id) if user.telegram_id.nil?
    token = SecureRandom.alphanumeric(32)
    secret = SecureRandom.alphanumeric(43)

    get "/api/auth/csrf"
    csrf = JSON.parse(response.body).fetch("csrf_token")
    post "/api/auth/telegram", params: { token: token, secret: secret, accept_terms: true }, as: :json
    TelegramLogin.find_by!(token: token).confirm_with!("id" => user.telegram_id, "username" => user.telegram_username)
    post "/api/auth/telegram/session", params: { token: token, secret: secret }, headers: { "X-CSRF-Token" => csrf }, as: :json
    raise "site sign-in failed: #{response.status} #{response.body}" unless response.successful?

    user.reload
  end

  def open_page(path, **opts)
    get path, headers: HTML, **opts
  end
end

RSpec.configure do |config|
  config.include SiteHelpers, type: :request
end
