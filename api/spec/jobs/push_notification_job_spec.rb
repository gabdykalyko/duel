require "rails_helper"

# A notification on the bell is also pushed to the player's phones, with the
# kind and where to go, and nothing personal (STANDARDS §8).
RSpec.describe PushNotificationJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:challenger) { create(:user, first_name: "Айгерим", last_name: "Секретова") }

  it "is queued for a player with a phone, and not for one without" do
    expect { Notification.create!(user: user, kind: :challenge_received, data: {}) }.not_to have_enqueued_job(described_class)

    PushDevice.create!(user: user, token: "ExponentPushToken[x]", platform: "ios", last_seen_at: Time.current)
    expect { Notification.create!(user: user, kind: :challenge_received, data: {}) }.to have_enqueued_job(described_class)
  end

  it "says what happened and where to go, never who" do
    PushDevice.create!(user: user, token: "ExponentPushToken[x]", platform: "ios", locale: "ru", last_seen_at: Time.current)
    notification = Notification.create!(user: user, kind: :challenge_received,
                                        data: { "actor_full_name" => challenger.full_name, "challenge_id" => 5, "message" => "в 7 на Арене" })
    payloads = []
    allow(PushSender).to receive(:new).and_return(PushSender.new(http: ->(_u, _h, p) { payloads.concat(p); { "data" => [] } }))

    described_class.perform_now(notification.id)

    message = payloads.sole
    expect(message[:body]).to eq "Вас вызвали на игру."
    expect(message[:data]).to eq(kind: "challenge_received", id: notification.id, url: "/challenges")
    expect(message.to_json).not_to include("Айгерим", "Секретова", "Арене")
  end

  it "does nothing once the player has read it, or is gone" do
    PushDevice.create!(user: user, token: "ExponentPushToken[x]", platform: "ios", last_seen_at: Time.current)
    notification = Notification.create!(user: user, kind: :milestone, data: {}, read_at: Time.current)
    expect(PushSender).not_to receive(:new)

    described_class.perform_now(notification.id)
  end
end
