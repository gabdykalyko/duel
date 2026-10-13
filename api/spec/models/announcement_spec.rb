require "rails_helper"

RSpec.describe Announcement do
  include ActiveJob::TestHelper

  let!(:almaty) { create(:user, city: "Алматы", locale: "kk", onboarded_at: Time.current) }
  let!(:astana) { create(:user, city: "Астана", locale: "ru", onboarded_at: Time.current) }

  it "reaches every player in their language, once" do
    news = create(:announcement, body_kk: "Алматыда күзгі маусымға жазылу ашылды", link: "/league")

    perform_enqueued_jobs { news.send! }

    expect(almaty.notifications.last.data).to include("text" => "Алматыда күзгі маусымға жазылу ашылды", "link" => "/league")
    expect(astana.notifications.last.data["text"]).to eq news.body_ru
    expect(news.reload.recipients_count).to eq 2
    expect { news.send! }.to raise_error(Announcement::AlreadySent)
  end

  it "can be kept to one city" do
    perform_enqueued_jobs { create(:announcement, city: "Астана").send! }

    expect(astana.notifications.kind_announcement.count).to eq 1
    expect(almaty.notifications.kind_announcement.count).to eq 0
  end

  it "skips suspended players and those who never finished signing up" do
    almaty.suspend!("spam")
    create(:user, onboarded_at: nil)

    perform_enqueued_jobs { create(:announcement).send! }

    expect(Notification.kind_announcement.pluck(:user_id)).to eq [ astana.id ]
  end

  it "refuses a second piece of news inside a week" do
    create(:announcement).send!

    expect { create(:announcement).send! }.to raise_error(Announcement::TooSoon)
    travel 8.days
    expect { create(:announcement).send! }.not_to raise_error
  end

  it "links only inside the app" do
    expect(build(:announcement, link: "https://evil.example")).not_to be_valid
    expect(build(:announcement, link: "/league")).to be_valid
  end

  it "opens the link from the notification" do
    perform_enqueued_jobs { create(:announcement, link: "/games").send! }

    expect(NotificationSerializer.new(astana.notifications.last).serializable_hash["href"]).to eq "/games"
  end
end
