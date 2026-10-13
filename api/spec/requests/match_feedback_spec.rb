require "rails_helper"

RSpec.describe "Would you play them again?", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let!(:match) do
    create(:match, :confirmed, sport: sport, player1: alice, player2: bob, winner: alice, reporter: alice)
  end

  def answer(again, as: alice, m: match)
    post "/matches/#{m.id}/feedback", params: { again: again }, headers: auth_headers_for(as), as: :json
  end

  it "keeps the answer, shows it only to the one who gave it, and lets it change" do
    answer(false)
    expect(response).to have_http_status(:ok)
    expect(json["match"]["my_feedback"]).to be false

    get "/matches/#{match.id}", headers: auth_headers_for(bob), as: :json
    expect(json["match"]["my_feedback"]).to be_nil

    answer(true)
    expect(json["match"]["my_feedback"]).to be true
    expect(MatchFeedback.count).to eq 1
  end

  it "keeps a player you would not play again out of your feed, and only yours" do
    create(:open_game, user: bob, sport: sport)
    carol = create(:user)

    answer(false)

    get "/open_games", headers: auth_headers_for(alice), as: :json
    expect(json["open_games"]).to be_empty
    get "/open_games", headers: auth_headers_for(carol), as: :json
    expect(json["open_games"].size).to eq 1

    answer(true)
    get "/open_games", headers: auth_headers_for(alice), as: :json
    expect(json["open_games"].size).to eq 1
  end

  it "is asked only about a confirmed match, and only of its players" do
    reported = create(:match, sport: sport, player1: alice, player2: bob)
    answer(true, m: reported)
    expect(response).to have_http_status(:unprocessable_content)

    answer(true, as: create(:user))
    expect(response).to have_http_status(:not_found)
  end
end
