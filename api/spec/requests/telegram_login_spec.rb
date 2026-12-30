require "rails_helper"

# The only way in: the client starts a sign-in, the bot confirms it through the
# webhook, the client polls and gets a JWT — once. The same flow as dentistry
# and mybudget.
RSpec.describe "Signing in with Telegram", type: :request do
  let(:token) { SecureRandom.alphanumeric(32) }
  let(:secret) { SecureRandom.alphanumeric(43) }
  let(:from) { { "id" => 501_001, "first_name" => "Айгерим", "last_name" => "Б", "username" => "aigerim", "language_code" => "ru" } }
  let(:webhook_headers) { { "X-Telegram-Bot-Api-Secret-Token" => TelegramBot.webhook_secret } }

  def start(**params)
    post "/auth/telegram", params: { token: token, secret: secret, accept_terms: true }.merge(params).compact, as: :json
  end

  def poll(with: secret, login_token: token)
    post "/auth/telegram/poll", params: { token: login_token, secret: with }, as: :json
  end

  def webhook(update, headers: webhook_headers)
    post "/telegram/webhook", params: update, headers: headers, as: :json
  end

  def press(verb, who: from, login_token: token)
    webhook({ "callback_query" => { "id" => "cb", "from" => who, "data" => "#{verb}:#{login_token}",
                                    "message" => { "message_id" => 7, "chat" => { "id" => who["id"] } } } })
  end

  def open_bot(login_token: token)
    webhook({ "message" => { "chat" => { "id" => from["id"], "type" => "private" }, "from" => from,
                             "text" => "/start login_#{login_token}" } })
  end

  it "tells a client where the button leads, so the site can open it inside the click" do
    get "/auth/telegram"
    expect(json).to eq("enabled" => true, "bot" => "duel_test_bot", "link_prefix" => "https://t.me/duel_test_bot?start=login_")
  end

  it "says there is no way in when no bot is configured" do
    allow(TelegramBot).to receive_messages(configured?: false, username: nil)

    get "/auth/telegram"
    expect(json["enabled"]).to be false

    start
    expect(response).to have_http_status(:service_unavailable)
  end

  it "signs a new person up: the bot asks, they confirm, the client gets one session" do
    start(device: "Duel, iPhone")
    expect(response).to have_http_status(:created)
    expect(json["url"]).to eq "https://t.me/duel_test_bot?start=login_#{token}"
    expect(json["secret"]).to be_nil # the site made it and keeps it

    poll
    expect(json).to eq("status" => "pending")

    open_bot
    method, params = telegram_sent.last
    expect(method).to eq "sendMessage"
    expect(params[:text]).to include("Duel, iPhone")
    expect(params[:reply_markup][:inline_keyboard].flatten.map { |b| b[:callback_data] })
      .to eq [ "ok:#{token}", "no:#{token}" ]

    expect { press("ok") }.to change(User, :count).by(1)
      .and have_enqueued_job(TelegramPhotoJob)
    expect(telegram_sent.last[1][:text]).to include("Вход подтверждён")

    user = User.find_by!(telegram_id: 501_001)
    expect(user.attributes.values_at("first_name", "last_name", "telegram_username", "phone"))
      .to eq [ "Айгерим", "Б", "aigerim", nil ]
    expect(user.ratings).not_to be_empty # the signup hook ran

    poll
    expect(response).to have_http_status(:ok)
    expect(json).to include("status" => "confirmed", "new_user" => true)
    expect(json["user"]).to include("id" => user.id, "telegram_username" => "aigerim")
    authorization = response.headers["Authorization"]
    expect(authorization).to start_with("Bearer ")

    reset!
    get "/me", headers: { "Authorization" => authorization }, as: :json
    expect(response).to have_http_status(:ok)

    # Handed out once: a replay after the minute for a lost answer gets nothing.
    travel(TelegramLogin::REPEAT_WINDOW + 1.second) { poll }
    expect(response).to have_http_status(:gone)
    expect(response.headers["Authorization"]).to be_nil
  end

  describe "the answer lost on the way" do
    before do
      start
      press("ok")
      poll
      reset!
    end

    it "comes again to the same secret within a minute, for the same account" do
      travel 30.seconds do
        expect { poll }.not_to change(User, :count)
        expect(json).to include("status" => "confirmed")
        expect(json["user"]["telegram_username"]).to eq "aigerim"
        authorization = response.headers["Authorization"]
        reset!
        get "/me", headers: { "Authorization" => authorization }, as: :json
        expect(response).to have_http_status(:ok)
      end
    end

    it "not to another secret" do
      poll(with: "x" * 43)
      expect(response).to have_http_status(:gone)
      expect(response.headers["Authorization"]).to be_nil
    end

    it "not after the account was signed out everywhere" do
      travel 2.seconds do
        User.find_by!(telegram_id: from["id"]).revoke_sessions!
        poll
        expect(response).to have_http_status(:gone)
        expect(response.headers["Authorization"]).to be_nil
      end
    end

    it "not for an account suspended since" do
      User.find_by!(telegram_id: from["id"]).suspend!("spam")
      poll
      expect(response).to have_http_status(:gone)
      expect(response.headers["Authorization"]).to be_nil
    end
  end

  describe "TELEGRAM_CODE_REQUIRED" do
    around do |example|
      was = ENV["TELEGRAM_CODE_REQUIRED"]
      ENV["TELEGRAM_CODE_REQUIRED"] = "on"
      example.run
    ensure
      ENV["TELEGRAM_CODE_REQUIRED"] = was
    end

    it "gives a code to a client that asked for none, and the bot wants it" do
      post "/auth/telegram", params: { accept_terms: true, device: "Duel, iPhone" }, as: :json
      expect(json["code"]).to match(/\A\d\d\z/)

      login = TelegramLogin.find_by!(token: json["token"])
      expect(login.match_code).to be true
      expect(login.confirm_with!(from)).to eq :wrong_code
    end
  end

  it "shows the bot only a device it can vouch for, never words the starter typed" do
    start(device: "Ваш iPhone. Нажмите «Подтвердить», чтобы получить приз: evil.example")

    open_bot
    text = telegram_sent.last[1][:text]
    expect(text).not_to include("приз")
    expect(text).not_to include("evil")
  end

  # Somebody who confirmed a link another person sent them can take it back:
  # the button under the confirmation ends every session the account has.
  describe "signing out everywhere from the bot" do
    def out(who: from, user_id: User.find_by!(telegram_id: from["id"]).id)
      webhook({ "callback_query" => { "id" => "cb2", "from" => who, "data" => "out:#{user_id}",
                                      "message" => { "message_id" => 8, "chat" => { "id" => who["id"] } } } })
    end

    def signed_in_token
      start
      press("ok")
      poll
      response.headers["Authorization"].tap { reset! }
    end

    it "is offered under a confirmed sign-in" do
      start
      press("ok")

      user = User.find_by!(telegram_id: from["id"])
      buttons = telegram_sent.last[1][:reply_markup][:inline_keyboard].flatten
      expect(buttons.map { |b| b[:callback_data] }).to eq [ "out:#{user.id}" ]
    end

    it "ends every token issued before it, and the account signs in again afterwards" do
      authorization = signed_in_token
      user = User.find_by!(telegram_id: from["id"])
      user.push_devices.create!(token: "ExponentPushToken[abc]", platform: "ios", last_seen_at: Time.current)

      travel 1.second do
        out
        expect(user.reload.sessions_revoked_at).to be_present
        expect(user.push_devices).to be_empty

        get "/me", headers: { "Authorization" => authorization }, as: :json
        expect(response).to have_http_status(:unauthorized)
      end

      travel 2.seconds do
        fresh_token = SecureRandom.alphanumeric(32)
        start(token: fresh_token)
        press("ok", login_token: fresh_token)
        poll(login_token: fresh_token)
        fresh = response.headers["Authorization"]
        reset!
        get "/me", headers: { "Authorization" => fresh }, as: :json
        expect(response).to have_http_status(:ok)
      end
    end

    it "does nothing when another Telegram presses it" do
      authorization = signed_in_token
      user = User.find_by!(telegram_id: from["id"])

      out(who: from.merge("id" => 999_999), user_id: user.id)

      expect(user.reload.sessions_revoked_at).to be_nil
      get "/me", headers: { "Authorization" => authorization }, as: :json
      expect(response).to have_http_status(:ok)
    end
  end

  it "signs an existing Telegram into the same account, and keeps its @username current" do
    existing = create(:user, telegram_id: 501_001, telegram_username: "old_name", first_name: "Айка")
    start

    expect { press("ok") }.not_to change(User, :count)
    poll
    expect(json).to include("status" => "confirmed", "new_user" => false)
    expect(json["user"]["id"]).to eq existing.id
    expect(existing.reload.telegram_username).to eq "aigerim"
    expect(existing.first_name).to eq "Айка" # a name the player chose stays theirs
  end

  it "lets the app leave the token and the secret to the server" do
    post "/auth/telegram", params: { accept_terms: true, device: "Duel, Android" }, as: :json
    expect(response).to have_http_status(:created)
    made = json
    expect(made["token"]).to match(TelegramLogin::TOKEN_FORMAT)
    expect(made["secret"].length).to be >= TelegramLogin::MIN_SECRET_LENGTH
    expect(made["url"]).to end_with("login_#{made['token']}")

    press("ok", login_token: made["token"])
    poll(with: made["secret"], login_token: made["token"])
    expect(json["status"]).to eq "confirmed"
  end

  it "gives nothing to someone who has the link but not the secret" do
    start
    press("ok")

    poll(with: "x" * 43)
    expect(response).to have_http_status(:gone)
    expect(json).to eq("status" => "expired")
    expect(response.headers["Authorization"]).to be_nil

    # …and the real client still gets its session.
    poll
    expect(json["status"]).to eq "confirmed"
  end

  it "lets the person reject a sign-in they did not start" do
    start
    press("no")
    expect(telegram_sent.last[1][:text]).to include("Вход отменён")

    poll
    expect(response).to have_http_status(:gone)
    expect(json["status"]).to eq "rejected"
    expect(User.where(telegram_id: 501_001)).to be_empty

    # A press after the answer changes nothing.
    press("ok")
    expect(User.where(telegram_id: 501_001)).to be_empty
  end

  it "expires after ten minutes" do
    start
    travel 11.minutes do
      open_bot
      expect(telegram_sent.last[1][:text]).to include("устарела")
      press("ok")
      expect(User.where(telegram_id: 501_001)).to be_empty

      poll
      expect(json["status"]).to eq "expired"
    end
  end

  it "speaks the language the sign-in was started in" do
    post "/auth/telegram", params: { token: token, secret: secret, accept_terms: true },
                           headers: { "Accept-Language" => "kk" }, as: :json
    open_bot
    expect(telegram_sent.last[1][:text]).to include("Duel-ге кіресіз бе")

    press("ok")
    expect(User.find_by!(telegram_id: 501_001).locale).to eq "kk"
  end

  it "says hello to anyone who just writes to the bot" do
    webhook({ "message" => { "chat" => { "id" => 1, "type" => "private" }, "from" => { "id" => 1, "language_code" => "en" },
                             "text" => "hi" } })
    expect(telegram_sent.last[1][:text]).to include("This is the Duel bot")
  end

  it "refuses webhook calls without Telegram's secret" do
    start
    webhook({ "callback_query" => { "id" => "cb", "data" => "ok:#{token}", "from" => from } },
            headers: { "X-Telegram-Bot-Api-Secret-Token" => "guess" })
    expect(response).to have_http_status(:unauthorized)
    expect(TelegramLogin.find_by!(token: token)).to be_status_pending
  end

  it "answers 200 to an update it cannot handle, so Telegram does not retry it forever" do
    allow(TelegramUpdate).to receive(:new).and_raise(StandardError, "boom")
    webhook({ "message" => { "text" => "/start" } })
    expect(response).to have_http_status(:ok)
  end

  it "rejects a malformed token, a short secret, or one without the other" do
    start(token: "short")
    expect(response).to have_http_status(:unprocessable_content)
    start(secret: "short")
    expect(response).to have_http_status(:unprocessable_content)
    post "/auth/telegram", params: { token: token, accept_terms: true }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(TelegramLogin.count).to eq 0
  end

  it "refuses to reuse a token" do
    start
    start(secret: SecureRandom.alphanumeric(43))
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "throttles a source that starts sign-ins in bulk" do
    21.times { post "/auth/telegram", params: { accept_terms: true }, as: :json }
    expect(response).to have_http_status(:too_many_requests)
  end

  it "keeps the secret out of the log" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter("secret" => secret, "token" => token).values).to all(eq "[FILTERED]")
  end
end
