require "rails_helper"

RSpec.describe "GET /i/:token", type: :request do
  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:player) { create(:user, first_name: "Айгуль", last_name: "Серикова") }

  it "opens without an account, since the point is to invite one" do
    get "/i/#{player.invite_token}", as: :json

    expect(response).to have_http_status(:ok)
    expect(json["player"]["user"]["id"]).to eq player.id
  end

  it "shows the score once the player is calibrated" do
    player.rating_for(sport).update!(mu: 1642.0, matches_played: 6)

    get "/i/#{player.invite_token}", as: :json

    expect(json["player"]).to include("score" => 1642, "provisional" => false)
  end

  it "honours the same privacy toggles the leaderboard does" do
    player.update!(show_full_name: false, show_city: false)

    get "/i/#{player.invite_token}", as: :json

    expect(json["player"]["user"]["full_name"]).to eq "Айгуль С."
    expect(json["player"]["user"]["city"]).to be_nil
  end

  it "gives out no contact details" do
    player.update!(phone: "+7 777 000 0000", show_phone_to_opponents: true)

    get "/i/#{player.invite_token}", as: :json

    expect(json["player"]["user"].keys).not_to include("phone", "email")
  end

  it "404s on a token nobody was given" do
    get "/i/not-a-real-token", as: :json

    expect(response).to have_http_status(:not_found)
  end

  # The token is the whole defence: a card you were handed, not a list you walk.
  it "cannot be reached by guessing an id" do
    get "/i/#{player.id}", as: :json

    expect(response).to have_http_status(:not_found)
  end
end
