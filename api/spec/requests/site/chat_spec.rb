require "rails_helper"

# Chat on the site (ADR 0002, PR 5): the inbox, a conversation, writing, and
# writing, blocking and reporting from a player's card — Conversation.open_by
# and #post_by, User#block! and Report.file, as for the API. A message
# refreshes both players' pages over the socket; the poll stays.
RSpec.describe "The site's chat", type: :request do
  let(:me) { create(:user, first_name: "Олжас", city: "Алматы", onboarded_at: 1.day.ago) }
  let(:other) { create(:user, first_name: "Мадина", city: "Алматы", onboarded_at: 1.day.ago) }

  def player(name) = create(:user, first_name: name, city: "Алматы", onboarded_at: 1.day.ago)

  it "opens a conversation from a card, allows one message until answered, and the answer opens it" do
    sign_in_on_site(me)
    post "/players/#{other.id}/conversation", headers: SiteHelpers::TURBO
    convo = Conversation.last
    expect(response).to redirect_to("/chat/#{convo.id}")
    expect(Notification.where(user: other, kind: :conversation_requested)).to exist

    post "/chat/#{convo.id}/messages", params: { body: "Привет! Сыграем в субботу?" }, headers: SiteHelpers::TURBO
    expect(convo.messages.last.body).to eq("Привет! Сыграем в субботу?")
    open_page "/chat/#{convo.id}"
    expect(response.body).to include("Привет! Сыграем в субботу?", "Написать ещё раз можно будет, когда вам ответят",
                                     %(data-refresh-unless-live-value="true"), "turbo-cable-stream-source")
    expect(response.body).not_to include("Напишите сообщение…")

    post "/chat/#{convo.id}/messages", params: { body: "Ещё одно" }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Сейчас написать в этот чат нельзя")
    expect(convo.messages.count).to eq(1)

    sign_in_on_site(other)
    open_page "/chat"
    expect(response.body).to include("Олжас", "Привет! Сыграем в субботу?")
    open_page "/chat/#{convo.id}"
    expect(convo.messages.last.read_at).to be_present
    post "/chat/#{convo.id}/messages", params: { body: "Давай!" }, headers: SiteHelpers::TURBO
    expect(convo.reload).to be_status_accepted
  end

  it "refreshes both players' pages over the socket when a message arrives" do
    convo = Conversation.open_by(me, other)
    expect { convo.post_by(me, "Привет") }
      .to have_broadcasted_to(convo.to_gid_param)
      .and have_broadcasted_to("inbox:#{other.id}")
  end

  it "shows the inbox with unread counts, and another pair's conversation is not found" do
    convo = Conversation.open_by(other, me)
    convo.post_by(other, "Как насчёт завтра?")
    strangers = Conversation.open_by(player("А"), player("Б"))
    sign_in_on_site(me)

    open_page "/chat"
    expect(response.body).to include("Мадина", "Как насчёт завтра?", %(href="/chat/#{convo.id}"))
    expect(response.body).to match(/rounded-pill bg-hot[^>]*>1</)

    open_page "/chat/#{strangers.id}"
    expect(response).to have_http_status(:not_found)
  end

  it "blocks from the card, which closes the conversation, and refuses writing after" do
    convo = Conversation.open_by(other, me)
    convo.post_by(other, "Привет")
    sign_in_on_site(me)

    post "/players/#{other.id}/block", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/rating")
    expect(me.blocked?(other)).to be(true)
    expect(convo.can_send_message?(me)).to be(false)

    post "/chat/#{convo.id}/messages", params: { body: "Ответ" }, headers: SiteHelpers::TURBO
    expect(convo.messages.count).to eq(1)
    post "/players/#{other.id}/conversation", headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Написать этому игроку нельзя")
  end

  it "reports from the card, silently, once, and blocks too when asked" do
    admin = create(:user, admin: true)
    sign_in_on_site(me)
    open_page "/players/#{other.id}"
    expect(response.body).to include("Пожаловаться на игрока", "Не пришёл на игру")

    post "/players/#{other.id}/reports", params: { reason: "other", details: "", block: "0" }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to be_present
    post "/players/#{other.id}/reports", params: { reason: "no_show", details: "Не пришёл дважды", block: "0" }, headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/players/#{other.id}")
    expect(me.reports_made.last).to have_attributes(reported_id: other.id, reason: "no_show", details: "Не пришёл дважды")
    expect(Notification.where(user: admin, kind: :report_filed)).to exist
    expect(Notification.where(user: other)).not_to exist

    open_page "/players/#{other.id}"
    expect(response.body).to include("Вы уже пожаловались на этого игрока.")

    third = player("Спамер")
    post "/players/#{third.id}/reports", params: { reason: "spam", block: "1" }, headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/rating")
    expect(me.blocked?(third)).to be(true)
  end
end
