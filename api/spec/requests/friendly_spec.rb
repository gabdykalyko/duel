require "rails_helper"

RSpec.describe "Friendly games", type: :request do
  include ActiveJob::TestHelper

  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  def challenge(rated:)
    post "/challenges", params: { challenge: { opponent_id: bob.id, sport_id: sport.id, rated: rated, scheduled_for: 1.day.from_now.iso8601 } },
                        headers: auth_headers_for(alice), as: :json
    json["challenge"]
  end

  it "records and confirms a friendly like any game, and moves no rating" do
    c = challenge(rated: false)
    expect(c["rated"]).to be false
    patch "/challenges/#{c['id']}/accept", headers: auth_headers_for(bob), as: :json

    post "/challenges/#{c["id"]}/matches", params: { match: { winner_id: alice.id, score_data: { sets: [ [ 6, 2 ] ] } } },
                     headers: auth_headers_for(alice), as: :json
    expect(json["match"]["rating_outcome"]).to eq "friendly"
    before = alice.rating_for(sport).reload.mu

    perform_enqueued_jobs { patch "/matches/#{json['match']['id']}/confirm", headers: auth_headers_for(bob), as: :json }

    match = Match.last
    expect(match).to be_status_confirmed
    expect(match.rating_outcome).to eq "friendly"
    expect(alice.rating_for(sport).reload.mu).to eq before
    expect(alice.rating_for(sport).matches_played).to eq 0
    expect(alice.turnout[:attended]).to eq 1
  end

  it "is rated unless said otherwise" do
    expect(challenge(rated: nil)["rated"]).to be true
  end

  it "cannot be turned friendly after it is sent" do
    c = Challenge.find(challenge(rated: true)["id"])
    expect(c.update(rated: false)).to be false
  end

  it "keeps a league or ladder game rated" do
    ladder = create(:ladder)
    [ bob, alice ].each { |u| ladder.join!(u) }
    bad = build(:challenge, challenger: alice, opponent: bob, ladder: ladder, rated: false)
    expect(bad).to be_invalid
  end

  it "carries a friendly posting into the challenge that answers it" do
    game = create(:open_game, user: bob, rated: false)
    post "/open_games/#{game.id}/respond", headers: auth_headers_for(alice), as: :json

    expect(json["challenge"]["rated"]).to be false
  end
end
