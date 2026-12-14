require "rails_helper"

RSpec.describe PushSender do
  let(:user) { create(:user) }
  let(:sent) { [] }

  def sender(tickets: nil)
    http = lambda do |url, _headers, payload|
      sent << [ url, payload ]
      { "data" => tickets || payload.map { { "status" => "ok" } } }
    end
    described_class.new(http: http, access_token: nil)
  end

  it "sends one message per phone, in that phone's language" do
    PushDevice.create!(user: user, token: "ExponentPushToken[ru]", platform: "ios", locale: "ru", last_seen_at: Time.current)
    PushDevice.create!(user: user, token: "ExponentPushToken[kk]", platform: "android", locale: "kk", last_seen_at: Time.current)

    sender.deliver([ user ]) { described_class::Message.new(title: "Duel", body: I18n.t("push.generic"), data: {}) }

    bodies = sent.first.last.to_h { |m| [ m[:to], m[:body] ] }
    expect(bodies).to eq("ExponentPushToken[ru]" => I18n.t("push.generic", locale: :ru),
                         "ExponentPushToken[kk]" => I18n.t("push.generic", locale: :kk))
  end

  it "forgets a phone Expo says is gone" do
    PushDevice.create!(user: user, token: "ExponentPushToken[gone]", platform: "ios", last_seen_at: Time.current)
    gone = [ { "status" => "error", "details" => { "error" => "DeviceNotRegistered" } } ]

    sender(tickets: gone).deliver([ user ]) { described_class::Message.new(title: "", body: "", data: {}) }

    expect(PushDevice.count).to eq 0
  end
end
