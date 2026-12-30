require "rails_helper"

# Number matching at sign-in: the screen that starts it shows two digits and
# the bot asks for them (TelegramLogin#code). Only for a client that says it
# can show them; the phone app's sign-in is unchanged.
RSpec.describe "Sign-in code", type: :request do
  let(:person) { { "id" => 800_001, "first_name" => "Дана" } }
  let(:sent) { [] }

  before do
    allow(TelegramBot).to receive_messages(username: "duel_bot", call: nil)
    allow(TelegramBot).to receive(:send_message) { |**args| sent << args }
  end

  def start(**extra)
    post "/auth/telegram", params: { accept_terms: true, **extra }, as: :json
    json
  end

  def login_of(started) = TelegramLogin.find_by!(token: started["token"])

  def press(data, from: person)
    TelegramUpdate.new("callback_query" => { "id" => "1", "data" => data, "from" => from,
                                             "message" => { "message_id" => 1, "chat" => { "id" => from["id"] } } }).call
  end

  def poll(started)
    post "/auth/telegram/poll", params: started.slice("token", "secret"), as: :json
  end

  def another_code(login) = ((10..99).map(&:to_s) - [ login.code ]).first

  it "gives the code to the screen and offers it in the bot among two others" do
    started = start(match_code: true)
    expect(started["code"]).to match(/\A[1-9]\d\z/)

    TelegramUpdate.new("message" => { "chat" => { "id" => 1, "type" => "private" }, "from" => person,
                                      "text" => "/start login_#{started['token']}" }).call

    codes, last = sent.last[:reply_markup][:inline_keyboard]
    expect(codes.map { |b| b[:text] }.uniq.size).to eq(3)
    expect(codes.map { |b| b[:text] }).to include(started["code"])
    expect(last.map { |b| b[:callback_data] }).to eq([ "no:#{started['token']}" ])
    expect(sent.last[:text]).to include("Нажмите код")

    press("ok:#{started['token']}:#{started['code']}")
    poll(started)
    expect(json["status"]).to eq("confirmed")
    expect(response.headers["Authorization"]).to start_with("Bearer ")
  end

  it "cancels the sign-in on a wrong code, and the right one no longer helps" do
    started = start(match_code: true)
    press("ok:#{started['token']}:#{another_code(login_of(started))}")
    press("ok:#{started['token']}:#{started['code']}")

    poll(started)
    expect(response).to have_http_status(:gone)
    expect(json["status"]).to eq("rejected")
    expect(User.find_by(telegram_id: person["id"])).to be_nil
  end

  it "refuses another sign-in's code" do
    mine = start(match_code: true)
    theirs = start(match_code: true)
    theirs = start(match_code: true) while theirs["code"] == mine["code"]

    press("ok:#{mine['token']}:#{theirs['code']}")

    expect(login_of(mine)).to be_status_rejected
    expect(login_of(theirs)).to be_status_pending
  end

  it "refuses a button without a code" do
    started = start(match_code: true)
    press("ok:#{started['token']}")

    expect(login_of(started)).to be_status_rejected
  end

  it "refuses the right code after ten minutes" do
    started = start(match_code: true)
    travel TelegramLogin::TTL + 1.second

    press("ok:#{started['token']}:#{started['code']}")

    expect(login_of(started)).to be_status_pending
    poll(started)
    expect(json["status"]).to eq("expired")
    expect(User.find_by(telegram_id: person["id"])).to be_nil
  end

  it "does not hand out a confirmed sign-in nobody collected in time" do
    started = start(match_code: true)
    press("ok:#{started['token']}:#{started['code']}")
    travel TelegramLogin::TTL + 1.second

    poll(started)

    expect(response).to have_http_status(:gone)
    expect(response.headers["Authorization"]).to be_blank
  end

  it "signs in once: the code pressed again and a second poll get nothing" do
    started = start(match_code: true)
    press("ok:#{started['token']}:#{started['code']}")
    poll(started)
    expect(response).to have_http_status(:ok)

    press("ok:#{started['token']}:#{started['code']}")
    expect(login_of(started)).to be_status_used
    travel(TelegramLogin::REPEAT_WINDOW + 1.second) { poll(started) }
    expect(response).to have_http_status(:gone)
    expect(response.headers["Authorization"]).to be_blank
  end

  it "leaves the installed app's sign-in as it was: no code, one button, and the bot says so" do
    started = start(device: "Duel, iPhone")
    expect(started.keys).not_to include("code")

    TelegramUpdate.new("message" => { "chat" => { "id" => 1, "type" => "private" }, "from" => person,
                                      "text" => "/start login_#{started['token']}" }).call
    expect(sent.last[:reply_markup][:inline_keyboard].flatten.map { |b| b[:callback_data] })
      .to eq([ "ok:#{started['token']}", "no:#{started['token']}" ])
    expect(sent.last[:text]).to include("вход без кода")

    press("ok:#{started['token']}")
    poll(started)
    expect(json["status"]).to eq("confirmed")
  end

  def press_start(started)
    TelegramUpdate.new("message" => { "chat" => { "id" => 1, "type" => "private" }, "from" => person,
                                      "text" => "/start login_#{started['token']}" }).call
  end

  it "offers the same three codes in the same order every time the bot is asked" do
    started = start(match_code: true)

    4.times { press_start(started) }

    offered = sent.map { |m| m[:reply_markup][:inline_keyboard].first.map { |b| b[:text] } }
    expect(offered.uniq).to eq([ offered.first ])
    expect(offered.first).to include(started["code"])
    expect(offered.first.uniq.size).to eq(3)
  end

  describe "the same press delivered twice" do
    let(:edits) { [] }

    before { allow(TelegramBot).to receive(:call) { |method, params| edits << params if method == "editMessageText" } }

    it "leaves «Вход подтверждён» and its sign-out button, before and after the poll" do
      started = start(match_code: true)
      data = "ok:#{started['token']}:#{started['code']}"
      press(data)
      press(data)
      poll(started)
      press(data)

      expect(edits.size).to eq(3)
      expect(edits.uniq.size).to eq(1)
      expect(edits.first[:text]).to include("Вход подтверждён")
      expect(edits.first[:reply_markup][:inline_keyboard].flatten.first[:callback_data]).to start_with("out:")
    end

    it "says the same for a refusal and for a wrong code" do
      refused = start(match_code: true)
      2.times { press("no:#{refused['token']}") }
      missed = start(match_code: true)
      2.times { press("ok:#{missed['token']}:#{another_code(login_of(missed))}") }

      expect(edits.map { |e| e[:text] }.each_slice(2).map(&:uniq).map(&:size)).to eq([ 1, 1 ])
    end

    it "does not tell another Telegram that it signed in" do
      started = start(match_code: true)
      data = "ok:#{started['token']}:#{started['code']}"
      press(data)
      press(data, from: { "id" => 800_002, "first_name" => "Чужой" })

      expect(edits.last[:text]).to include("устарела")
      expect(edits.last).not_to have_key(:reply_markup)
    end

    it "is quiet when Telegram says the message already reads that way" do
      allow(TelegramBot).to receive(:call) do |method, _|
        raise TelegramBot::Failed, "editMessageText: Bad Request: message is not modified" if method == "editMessageText"
      end
      started = start(match_code: true)

      expect { press("ok:#{started['token']}:#{started['code']}") }.not_to raise_error
    end
  end

  it "writes neither the token nor a code to the log" do
    allow(TelegramBot).to receive_messages(configured?: true)
    io = StringIO.new
    was = ActionController::Base.logger
    ActionController::Base.logger = ActiveSupport::Logger.new(io)
    started = start(match_code: true)
    token, code = started.values_at("token", "code")
    headers = { "X-Telegram-Bot-Api-Secret-Token" => TelegramBot.webhook_secret }
    chat = { "id" => 1, "type" => "private" }

    post "/telegram/webhook", params: { message: { chat: chat, from: person, text: "/start login_#{token}" } },
                              headers: headers, as: :json
    keyboard = sent.last[:reply_markup]
    post "/telegram/webhook", params: { callback_query: { id: "1", from: person, data: "ok:#{token}:#{code}",
                                                          message: { message_id: 1, chat: chat, reply_markup: keyboard } } },
                              headers: headers, as: :json
    poll(started)
    ActionController::Base.logger = was

    expect(io.string).to include("TelegramWebhookController#create", "[FILTERED]")
    expect(io.string).not_to include(token)
    expect(io.string).not_to include(started["secret"])
    expect(io.string).not_to match(/"code"=>"#{code}"|ok:|no:/)
  ensure
    ActionController::Base.logger = was if was
  end

  it "shows the code first and opens Telegram only by the link under it" do
    get "/login", headers: SiteHelpers::HTML

    page = Nokogiri::HTML5(response.body)
    waiting = page.at_css('[data-telegram-login-target="waiting"]')
    targets = waiting.css("[data-telegram-login-target]").map { |n| n["data-telegram-login-target"] }
    expect(targets).to eq(%w[codeBox code open])
    expect(waiting.at_css('a[data-telegram-login-target="open"]')["target"]).to eq("_blank")
    script = Rails.root.join("app/javascript/controllers/telegram_login_controller.js").read
    expect(script).not_to include("window.open")
  end
end
