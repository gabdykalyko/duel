require "rails_helper"

RSpec.describe "Ladders", type: :request do
  let(:ladder) { create(:ladder, reach: 2, name: "TC Almaty") }
  let(:me) { create(:user) }
  let(:headers) { auth_headers_for(me) }

  def stand(*users) = users.each { |u| ladder.join!(u) }

  describe "GET /ladders" do
    it "lists the places, says whom I can challenge, and where I stand" do
      top, mid, low = create_list(:user, 3)
      stand(top, mid, low, me)

      get "/ladders", headers: headers, as: :json

      lad = json["ladders"].first
      expect(lad).to include("name" => "TC Almaty", "reach" => 2, "players_count" => 4)
      expect(lad["me"]).to include("position" => 4, "away_until" => nil, "open_challenge_id" => nil)
      expect(lad["rungs"].map { |r| [ r["position"], r["can_challenge"] ] }).to eq [ [ 1, false ], [ 2, true ], [ 3, true ], [ 4, false ] ]
      expect(lad["rungs"].first["user"]).not_to have_key("phone")
    end

    it "leaves out a player either of us blocked, keeping the real place numbers" do
      blocked, other = create_list(:user, 2)
      stand(blocked, other, me)
      Block.create!(blocker: me, blocked: blocked)

      get "/ladders", headers: headers, as: :json

      expect(json["ladders"].first["rungs"].map { |r| r["position"] }).to eq [ 2, 3 ]
    end

    it "does not grow a query per player" do
      stand(*create_list(:user, 2), me)
      get "/ladders", headers: headers
      few = count_queries { get "/ladders", headers: headers }

      stand(*create_list(:user, 6))
      many = count_queries { get "/ladders", headers: headers }

      expect(many).to eq few
    end
  end

  it "joins at the bottom and leaves" do
    stand(create(:user))

    post "/ladders/#{ladder.id}/rung", headers: headers, as: :json
    expect(response).to have_http_status(:created)
    expect(json["ladder"]["me"]["position"]).to eq 2

    delete "/ladders/#{ladder.id}/rung", headers: headers, as: :json
    expect(json["ladder"]["me"]).to be_nil
  end

  describe "going away" do
    before { stand(me) }

    it "keeps the place and nobody can challenge, then comes back" do
      climber = create(:user).tap { |u| ladder.join!(u) }

      patch "/ladders/#{ladder.id}/rung", params: { rung: { away_days: 14 } }, headers: headers, as: :json
      expect(json["ladder"]["me"]["away_until"]).to be_present

      post "/challenges", params: { challenge: { opponent_id: me.id, ladder_id: ladder.id } },
                          headers: auth_headers_for(climber), as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["errors"].join).to include "в отпуске"

      patch "/ladders/#{ladder.id}/rung", params: { rung: { away_days: 0 } }, headers: headers, as: :json
      expect(json["ladder"]["me"]["away_until"]).to be_nil
    end

    it "is refused while a ladder challenge is open, or for too long" do
      climber = create(:user).tap { |u| ladder.join!(u) }
      create(:challenge, challenger: climber, opponent: me, ladder: ladder)

      patch "/ladders/#{ladder.id}/rung", params: { rung: { away_days: 7 } }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["error"]).not_to include "translation missing"

      patch "/ladders/#{ladder.id}/rung", params: { rung: { away_days: 90 } }, headers: headers, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe "challenging on a ladder" do
    it "is an ordinary challenge with the ladder on it, and declining it gives the place up" do
      top = create(:user)
      stand(top, me)

      post "/challenges", params: { challenge: { opponent_id: top.id, ladder_id: ladder.id } }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      expect(json["challenge"]["ladder"]).to eq("id" => ladder.id, "name" => "TC Almaty")
      expect(json["challenge"]["sport"]["slug"]).to eq "tennis"

      patch "/challenges/#{json['challenge']['id']}/decline", headers: auth_headers_for(top), as: :json
      expect(response).to have_http_status(:ok), response.body
      expect(ladder.rungs.reload.map(&:user)).to eq [ me, top ]

      note = top.notifications.kind_ladder_moved.last
      get "/notifications", headers: auth_headers_for(top), as: :json
      row = json["notifications"].find { |n| n["id"] == note.id }
      expect(row).to include("href" => "/league")
      expect(row["data"]).to include("result" => "walkover_lost", "position" => 2, "ladder_name" => "TC Almaty")
    end

    it "refuses somebody out of reach, in words" do
      far = create(:user)
      stand(far, *create_list(:user, 2), me)

      me.update!(locale: "kk")
      post "/challenges", params: { challenge: { opponent_id: far.id, ladder_id: ladder.id } }, headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(json["errors"].join).to include "ең көбі 2 орын"
    end
  end
end
