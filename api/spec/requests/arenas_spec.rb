require "rails_helper"

RSpec.describe "Arenas", type: :request do
  let(:host)  { create(:user) }
  let(:arena) { create(:arena, host: host, courts_count: 1, name: "Арена субботы") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  def as(user) = auth_headers_for(user)

  it "lets players check in and see where they are sent, and the host run the rest" do
    post "/arenas/#{arena.id}/check_in", headers: as(alice), as: :json
    expect(json["arena"]["me"]).to include("state" => "waiting", "points" => 0)
    post "/arenas/#{arena.id}/check_in", headers: as(bob), as: :json

    post "/arenas/#{arena.id}/start", headers: as(alice), as: :json
    expect(response).to have_http_status(:forbidden)

    post "/arenas/#{arena.id}/start", headers: as(host), as: :json
    expect(json["arena"]).to include("status" => "running", "is_host" => true)
    game = json["arena"]["courts"].first["game"]
    expect(game).to be_present

    get "/arenas/#{arena.id}", headers: as(alice), as: :json
    expect(json["arena"]["me"]).to include("state" => "playing", "court" => 1)
    expect(json["arena"]["me"]["opponent"]["id"]).to eq bob.id
    expect(json["arena"]["me"]["opponent"]).not_to have_key("phone")

    post "/arenas/#{arena.id}/games/#{game['id']}/result", params: { sets: [ [ 6, 4 ] ] }, headers: as(bob), as: :json
    expect(response).to have_http_status(:forbidden)

    post "/arenas/#{arena.id}/games/#{game['id']}/result", params: { sets: [ [ 3, 3 ] ] }, headers: as(host), as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]).to start_with "Счёт — например 6:4"

    post "/arenas/#{arena.id}/games/#{game['id']}/result", params: { sets: [ [ 6, 4 ] ] }, headers: as(host), as: :json
    standings = json["arena"]["standings"]
    expect(standings.first).to include("place" => 1, "points" => Arena::WIN)
    expect(json["arena"]["recent"].first["sets"]).to eq [ [ 6, 4 ] ]
    # the two of them are on again: nobody else is waiting
    expect(json["arena"]["courts"].first["game"]).to be_present
  end

  it "takes a break and comes back" do
    post "/arenas/#{arena.id}/check_in", headers: as(alice), as: :json
    patch "/arenas/#{arena.id}/pause", params: { paused: true }, headers: as(alice), as: :json
    expect(json["arena"]["me"]["state"]).to eq "paused"

    patch "/arenas/#{arena.id}/pause", params: { paused: false }, headers: as(alice), as: :json
    expect(json["arena"]["me"]["state"]).to eq "waiting"
  end

  it "refuses a check-in once it is over, in words" do
    arena.update!(status: :finished, finished_at: Time.current)
    post "/arenas/#{arena.id}/check_in", headers: as(alice), as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]).to eq "Арена закрыта для отметки"
  end

  it "lists what is on without a query per arena" do
    create(:arena)
    get "/arenas", headers: as(alice)
    few = count_queries { get "/arenas", headers: as(alice) }

    3.times { create(:arena).players.create!(user: create(:user)) }
    many = count_queries { get "/arenas", headers: as(alice) }

    expect(many).to eq few
    expect(json["arenas"].size).to eq 4
  end

  it "answers a malformed score with words, not a crash" do
    [ alice, bob ].each { |u| arena.check_in!(u) }
    arena.start!
    game = arena.games.status_playing.first

    [ { "x" => 1 }, "6-4", [ { "a" => 6 } ] ].each do |bad|
      post "/arenas/#{arena.id}/games/#{game.id}/result", params: { sets: bad }, headers: as(host), as: :json
      expect(response).to have_http_status(:unprocessable_content), bad.inspect
    end
  end

  it "shows a court with a blocked player as taken, without names, except to the host" do
    [ alice, bob ].each { |u| arena.check_in!(u) }
    arena.start!
    viewer = create(:user)
    Block.create!(blocker: viewer, blocked: alice)

    get "/arenas/#{arena.id}", headers: as(viewer), as: :json
    expect(json["arena"]["courts"].first).to include("taken" => true, "game" => nil)

    get "/arenas/#{arena.id}", headers: as(host), as: :json
    expect(json["arena"]["courts"].first["game"]).to be_present
  end

  it "refuses the host's own check-in in words" do
    post "/arenas/#{arena.id}/check_in", headers: as(host), as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["error"]).to include "Ведущий не играет"
  end
end
