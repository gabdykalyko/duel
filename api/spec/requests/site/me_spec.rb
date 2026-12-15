require "rails_helper"

# The bell and the profile on the site (ADR 0002, PR 6): the same rules as
# the API's — Notification#href and #read!, User's validations, the photo
# check, User#follow_court, #unblock!, RecapShare.year_card_for,
# Conversation.open_support_for, AccountDeletion.
RSpec.describe "The site's notifications and profile", type: :request do
  let(:me) { create(:user, first_name: "Олжас", last_name: "Бекенов", city: "Алматы", onboarded_at: 1.day.ago) }
  let(:other) { create(:user, first_name: "Мадина", city: "Алматы", onboarded_at: 1.day.ago) }

  before { sign_in_on_site(me) }

  it "lists notifications in the app's words, opens one where it leads and marks it read" do
    convo = Conversation.open_by(other, me)
    asked = Notification.find_by!(user: me, kind: :conversation_requested)
    create(:notification, user: me, kind: :game_reminder,
                          data: { "actor_full_name" => "Мадина", "reminder" => "day", "location" => "ЦСКА",
                                  "scheduled_for" => Time.zone.parse("2026-12-19 14:00 UTC").iso8601 })
    create(:notification, user: me, kind: :announcement, data: { "text" => "Арена в субботу", "link" => "https://example.com/arena" })
    create(:notification, user: other, kind: :match_voided)

    open_page "/notifications"
    expect(response.body).to include("хочет пообщаться", "Игра Суббота, 19 декабря, 19:00, ЦСКА, соперник — Мадина",
                                     "Арена в субботу", "Прочитать все")
    expect(response.body).not_to include("Оспоренный матч аннулирован")

    post "/notifications/#{asked.id}/open", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/chat/#{convo.id}")
    expect(asked.reload.read_at).to be_present

    link = Notification.find_by!(user: me, kind: :announcement)
    post "/notifications/#{link.id}/open", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("https://example.com/arena")

    post "/notifications/read_all", headers: SiteHelpers::TURBO
    expect(me.notifications.unread).to be_empty

    other_notice = other.notifications.last
    post "/notifications/#{other_notice.id}/open", headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:not_found)
    expect(other_notice.reload.read_at).to be_nil
  end

  it "saves the profile, refuses a phone that is not a Kazakh mobile, and switches privacy and language" do
    open_page "/me"
    expect(response.body).to include("Олжас Бекенов", "Приватность", "Мои корты", "/i/#{me.invite_token}")

    patch "/me", params: { user: { first_name: "Олжас", district: "Медеуский", bio: "По выходным" } }, headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/me")
    expect(me.reload.district).to eq("Медеуский")

    patch "/me", params: { user: { first_name: "Олжас", phone: "12345" } }, headers: SiteHelpers::TURBO
    expect(response).to have_http_status(:unprocessable_entity)
    expect(me.reload.phone).to be_nil

    patch "/me", params: { user: { show_in_leaderboard: "0" }, section: "privacy" }, headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/me#privacy")
    expect(me.reload.show_in_leaderboard).to be(false)

    patch "/me", params: { user: { locale: "kk" } }, headers: SiteHelpers::TURBO
    open_page "/me"
    expect(response.body).to include('<html lang="kk">')
  end

  it "takes a real photo and refuses a file that only claims to be one" do
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")
    upload = lambda do |bytes, name, type|
      file = Tempfile.new([ "upload", File.extname(name) ], binmode: true)
      file.write(bytes)
      file.rewind
      Rack::Test::UploadedFile.new(file.path, type, original_filename: name)
    end

    post "/me/photo", params: { photo: upload.("#!/bin/sh\necho hi", "me.png", "image/png") }, headers: SiteHelpers::TURBO
    expect(flash[:alert]).to be_present
    expect(me.reload.photo).not_to be_attached

    post "/me/photo", params: { photo: upload.(png, "me.png", "image/png") }, headers: SiteHelpers::TURBO
    expect(me.reload.photo).to be_attached
    delete "/me/photo", headers: SiteHelpers::TURBO
    expect(me.reload.photo).not_to be_attached
  end

  it "follows and unfollows a court, and unblocks a player" do
    court = create(:court, name: "Корты ЦСКА")
    me.block!(other)
    open_page "/me"
    expect(response.body).to include("Корты ЦСКА", "Заблокированные", "Мадина")

    post "/me/courts/#{court.id}", headers: SiteHelpers::TURBO
    expect(me.court_follows.pluck(:court_id)).to eq([ court.id ])
    delete "/me/courts/#{court.id}", headers: SiteHelpers::TURBO
    expect(me.court_follows).to be_empty

    delete "/me/blocks/#{other.id}", headers: SiteHelpers::TURBO
    expect(me.blocked?(other)).to be(false)
  end

  it "opens the conversation with the developer, greeted, and the API's answer is the same" do
    developer = create(:user, first_name: "Разработчик", admin: true)
    open_page "/me"
    expect(response.body).to include("Написать разработчику")

    post "/support/conversation", headers: SiteHelpers::TURBO
    convo = Conversation.between(me, developer)
    expect(response).to redirect_to("/chat/#{convo.id}")
    expect(convo).to be_status_accepted
    expect(convo.messages.sole.sender).to eq(developer)

    developer.block!(me)
    post "/support/conversation", headers: SiteHelpers::TURBO
    expect(flash[:alert]).to eq("Написать этому игроку нельзя")
  end

  it "shares the year in numbers once there is a match" do
    sport = Sport.find_by!(slug: "tennis")
    create(:match, :confirmed, sport: sport, player1: me, player2: other, winner: me, reporter: me,
                               played_at: Time.current.beginning_of_year + 1.day, score_data: { "sets" => [ [ 6, 3 ], [ 6, 4 ] ] })
    open_page "/me"
    expect(response.body).to include("Ваш #{Time.zone.today.year} в Duel")

    post "/me/recap/share", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/me#recap")
    follow_redirect!(headers: SiteHelpers::HTML.dup)
    expect(response.body).to include(RecapShare.find_by!(user: me).url)
  end

  it "deletes the account at once and ends the session" do
    delete "/me", headers: SiteHelpers::TURBO
    expect(response).to redirect_to("/login")
    expect(me.reload).to be_deleted
    open_page "/me"
    expect(response).to redirect_to("/login?next=%2Fme")
  end
end
