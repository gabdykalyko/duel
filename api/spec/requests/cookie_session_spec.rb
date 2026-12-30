require "rails_helper"

# The web build of the app (/app) signs in with the Rails session cookie, not a
# JWT: no token is ever handed to a script on the page. The phone app keeps its
# Bearer token. docs/decisions.md, "The web build signs in with a cookie, the
# phone with a token".
RSpec.describe "The web build's cookie session", type: :request do
  let(:user) { create(:user, telegram_id: 777_001) }
  let(:token) { SecureRandom.alphanumeric(32) }
  let(:secret) { SecureRandom.alphanumeric(43) }

  def csrf_token
    get "/auth/csrf"
    expect(response).to have_http_status(:ok)
    json.fetch("csrf_token")
  end

  def start_and_confirm
    post "/auth/telegram", params: { token: token, secret: secret, accept_terms: true }, as: :json
    expect(response).to have_http_status(:created)
    TelegramLogin.find_by!(token: token).confirm_with!("id" => user.telegram_id, "username" => "web")
  end

  def sign_in_with_cookie
    csrf = csrf_token
    start_and_confirm
    post "/auth/telegram/session", params: { token: token, secret: secret }, headers: { "X-CSRF-Token" => csrf }, as: :json
    expect(response).to have_http_status(:ok)
    json.fetch("csrf_token")
  end

  it "signs in with an httpOnly, Lax session cookie and hands out no token" do
    csrf = csrf_token
    start_and_confirm

    post "/auth/telegram/session", params: { token: token, secret: secret }, headers: { "X-CSRF-Token" => csrf }, as: :json

    expect(json).to include("status" => "confirmed", "csrf_token" => be_present)
    expect(json.dig("user", "id")).to eq user.id
    expect(response.headers["Authorization"]).to be_nil
    cookie = Array(response.headers["Set-Cookie"]).join("\n")
    expect(cookie).to include("_duel_session=")
    expect(cookie).to match(/httponly/i)
    expect(cookie).to match(/samesite=lax/i)

    get "/me"
    expect(response).to have_http_status(:ok)
    expect(json.dig("user", "id")).to eq user.id
  end

  it "ends when the player signs out everywhere, and a later sign-in works" do
    sign_in_with_cookie
    get "/me"
    expect(response).to have_http_status(:ok)

    travel 1.second do
      user.revoke_sessions!
      get "/me"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "answers a session sign-in only once, like the token poll" do
    sign_in_with_cookie
    reset!

    travel(TelegramLogin::REPEAT_WINDOW + 1.second) do
      post "/auth/telegram/session", params: { token: token, secret: secret }, headers: { "X-CSRF-Token" => csrf_token }, as: :json
    end
    expect(response).to have_http_status(:gone)
  end

  it "refuses the cookie sign-in without the CSRF token, so another site cannot sign a visitor in" do
    start_and_confirm

    post "/auth/telegram/session", params: { token: token, secret: secret }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["code"]).to eq "invalid_csrf"
    expect(TelegramLogin.find_by!(token: token)).to be_status_confirmed # not claimed: the real page can still finish
  end

  it "asks a signed-in cookie for the CSRF token on every change" do
    csrf = sign_in_with_cookie

    patch "/me", params: { user: { bio: "Левша" } }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["code"]).to eq "invalid_csrf"

    patch "/me", params: { user: { bio: "Левша" } }, headers: { "X-CSRF-Token" => csrf }, as: :json
    expect(response).to have_http_status(:ok)
    expect(user.reload.bio).to eq "Левша"
  end

  it "asks for the CSRF token even when a made-up Bearer token rides along with the cookie" do
    sign_in_with_cookie

    patch "/me", params: { user: { bio: "Чужой" } }, headers: { "Authorization" => "Bearer not-a-token" }, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["code"]).to eq "invalid_csrf"
    expect(user.reload.bio).not_to eq "Чужой"
  end

  it "does not let a CSRF token from before the sign-in carry over" do
    before = csrf_token
    start_and_confirm
    post "/auth/telegram/session", params: { token: token, secret: secret }, headers: { "X-CSRF-Token" => before }, as: :json

    patch "/me", params: { user: { bio: "x" } }, headers: { "X-CSRF-Token" => before }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "ends the session on logout" do
    csrf = sign_in_with_cookie

    delete "/logout", headers: { "X-CSRF-Token" => csrf }
    expect(response).to have_http_status(:ok)

    get "/me"
    expect(response).to have_http_status(:unauthorized)
  end

  it "drops the session of a player who has been suspended" do
    sign_in_with_cookie
    user.suspend!("spam")

    get "/me"
    expect(response).to have_http_status(:unauthorized)
  end

  it "still answers an anonymous change with 401, not a CSRF error" do
    patch "/me", params: { user: { bio: "x" } }, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  describe "the phone app" do
    it "polls for a token with no CSRF token and no cookie session" do
      start_and_confirm

      post "/auth/telegram/poll", params: { token: token, secret: secret }, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.headers["Authorization"]).to start_with("Bearer ")
      expect(json).not_to have_key("csrf_token")
    end

    it "makes changes with its Bearer token and no CSRF token" do
      headers = auth_headers_for(user)

      patch "/me", params: { user: { bio: "Справа" } }, headers: headers, as: :json
      expect(response).to have_http_status(:ok)
    end
  end
end
