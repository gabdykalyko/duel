require "rails_helper"

RSpec.describe "My courts", type: :request do
  include ActiveJob::TestHelper

  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:court)  { create(:court, name: "Almaty Arena") }
  let(:me)     { create(:user) }
  let(:author) { create(:user) }

  def follow(user = me) = post("/courts/#{court.id}/follow", headers: auth_headers_for(user), as: :json)
  def nearby(user = me) = user.notifications.kind_open_game_nearby

  def post_game(by: author, **attrs)
    perform_enqueued_jobs { create(:open_game, user: by, court: court, location: "", **attrs) }
  end

  it "follows and unfollows a court, and the list says which" do
    follow
    expect(json).to include("followed" => true)

    get "/courts", headers: auth_headers_for(me), as: :json
    expect(json["courts"].find { |c| c["id"] == court.id }).to include("followed" => true)
    get "/courts", as: :json
    expect(json["courts"].first).not_to have_key("followed")

    delete "/courts/#{court.id}/follow", headers: auth_headers_for(me), as: :json
    expect(me.court_follows).to be_empty
  end

  it "tells followers about a new posting at the court" do
    follow
    game = post_game

    note = nearby.last
    expect(note.data).to include("open_game_id" => game.id, "court_label" => court.label, "actor_full_name" => author.full_name)
    get "/notifications", headers: auth_headers_for(me), as: :json
    expect(json["notifications"].first["href"]).to eq "/games"
  end

  it "does not tell the author, anyone blocked either way, anyone gone, or anyone the level range leaves out" do
    blocked, gone, strong = create_list(:user, 3)
    [ me, author, blocked, gone, strong ].each { |u| CourtFollow.create!(user: u, court: court) }
    Block.create!(blocker: author, blocked: blocked)
    gone.update!(suspended_at: Time.current)
    strong.rating_for(sport).update!(mu: 2300.0, matches_played: 10)

    post_game(max_level: "3.5")

    expect(Notification.kind_open_game_nearby.pluck(:user_id)).to eq [ me.id ]
  end

  it "does not tell someone who said they would not play the author again" do
    follow
    match = create(:match, :confirmed, sport: sport, player1: me, player2: author)
    MatchFeedback.create!(match: match, user: me, again: false)

    post_game
    expect(nearby).to be_empty
  end

  it "says it at most three times a day" do
    follow
    4.times { |i| post_game(by: create(:user), starts_at: (i + 1).days.from_now.change(min: 0)) }
    expect(nearby.count).to eq CourtFollowersJob::DAILY_LIMIT
  end

  it "keeps it to ten courts" do
    10.times { CourtFollow.create!(user: me, court: create(:court)) }
    follow
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["errors"].join).not_to include "translation missing"
  end
end
