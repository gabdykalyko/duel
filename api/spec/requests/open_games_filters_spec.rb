require "rails_helper"

RSpec.describe "Who's free, filtered", type: :request do
  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:viewer) { create(:user) }
  let(:headers) { auth_headers_for(viewer) }
  # Two courts across Almaty, a few kilometres apart.
  let!(:arena) { create(:court, name: "Almaty Arena", latitude: 43.2389, longitude: 76.8897) }
  let!(:enbek) { create(:court, name: "Енбек", latitude: 43.2567, longitude: 76.9286) }

  def feed(**query)
    get "/open_games", params: { city: "Алматы", **query }, headers: headers
    json["open_games"]
  end

  def post_game(**attrs) = create(:open_game, user: create(:user), **attrs)

  it "keeps to a time window" do
    soon  = post_game(starts_at: 1.hour.from_now.change(sec: 0))
    later = post_game(starts_at: 5.days.from_now)

    expect(feed(when: "soon").map { |g| g["id"] }).to eq [ soon.id ]
    expect(feed(when: "week").map { |g| g["id"] }).to contain_exactly(soon.id, later.id)
  end

  it "keeps to the courts asked for, including a place typed by hand that names one" do
    at_arena = post_game(location: "Almaty Arena, корт 2")
    post_game(location: "Енбек")
    post_game(location: "Во дворе")

    expect(at_arena.court).to eq arena
    expect(feed(court_ids: arena.id.to_s).map { |g| g["id"] }).to eq [ at_arena.id ]
  end

  it "measures from where the viewer stands to each court, nearest first, unmeasured last" do
    far     = post_game(court: enbek, location: "", starts_at: 1.day.from_now)
    near    = post_game(court: arena, location: "", starts_at: 2.days.from_now)
    unknown = post_game(location: "Во дворе", starts_at: 1.hour.from_now)

    games = feed(near: "43.2380,76.8890")
    expect(games.map { |g| g["id"] }).to eq [ near.id, far.id, unknown.id ]
    expect(games.first["distance_km"]).to be < 0.5
    expect(games.second["distance_km"]).to be_between(3, 6)
    expect(games.last["distance_km"]).to be_nil

    expect(feed(near: "nonsense").first["distance_km"]).to be_nil
  end

  it "keeps to postings whose level range takes the viewer" do
    viewer.rating_for(sport).update!(mu: 1200.0, self_declared_level: "beginner")
    open_to_all = post_game
    strong_only = post_game(min_level: "advanced")

    ids = feed(level: "mine").map { |g| g["id"] }
    expect(ids).to include(open_to_all.id)
    expect(ids).not_to include(strong_only.id)
  end

  it "does not write where the viewer stands into the log" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    expect(filter.filter("near" => "43.24,76.89")["near"]).to eq "[FILTERED]"
  end
end
