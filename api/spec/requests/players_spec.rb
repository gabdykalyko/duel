require "rails_helper"

RSpec.describe "Players (leaderboard)", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }

  describe "GET /players" do
    it "is open to anonymous visitors" do
      create(:user)

      get "/players", as: :json

      expect(response).to have_http_status(:ok)
      expect(json["players"].size).to eq 1
    end

    it "ranks by rating, highest first" do
      top    = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1800.0) }
      middle = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1600.0) }
      bottom = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1400.0) }

      get "/players", as: :json

      expect(json["players"].map { |p| p["user"]["id"] }).to eq [ top.id, middle.id, bottom.id ]
      expect(json["players"].map { |p| p["rank"] }).to eq [ 1, 2, 3 ]
    end

    it "leaves out players who opted out of the leaderboard" do
      shown  = create(:user)
      hidden = create(:user, show_in_leaderboard: false)

      get "/players", as: :json

      ids = json["players"].map { |p| p["user"]["id"] }
      expect(ids).to include(shown.id)
      expect(ids).not_to include(hidden.id)
    end

    it "hides blocked players from a signed-in viewer, in both directions" do
      viewer     = create(:user)
      i_blocked  = create(:user)
      blocked_me = create(:user)
      create(:block, blocker: viewer, blocked: i_blocked)
      create(:block, blocker: blocked_me, blocked: viewer)

      get "/players", headers: auth_headers_for(viewer), as: :json

      ids = json["players"].map { |p| p["user"]["id"] }
      expect(ids).not_to include(i_blocked.id, blocked_me.id)
    end

    it "still shows those players to everyone else" do
      viewer = create(:user)
      other  = create(:user)
      create(:block, blocker: viewer, blocked: other)

      get "/players", as: :json

      expect(json["players"].map { |p| p["user"]["id"] }).to include(other.id)
    end

    it "honours the privacy toggles on each row" do
      create(:user, first_name: "Айгуль", last_name: "Серикова", city: "Алматы", district: "Бостандык",
                    show_full_name: false, show_city: false, show_district: false)

      get "/players", as: :json

      row = json["players"].first["user"]
      expect(row["full_name"]).to eq "Айгуль"
      expect(row["last_name"]).to be_nil
      expect(row["city"]).to be_nil
      expect(row["district"]).to be_nil
    end

    it "pages" do
      create_list(:user, 3)

      get "/players", params: { per_page: 2, page: 2 }

      expect(json["players"].size).to eq 1
      expect(json["meta"]).to include("page" => 2, "per_page" => 2, "total" => 3, "total_pages" => 2)
    end

    it "clamps a hostile per_page" do
      get "/players", params: { per_page: 10_000 }

      expect(json["meta"]["per_page"]).to eq PlayersController::MAX_PER_PAGE
    end

    # PublicUserSerializer asks each user whether a photo is attached.
    it "costs the same number of queries however many players are listed" do
      create_list(:user, 3)
      small = count_queries { get "/players", as: :json }

      create_list(:user, 9)
      large = count_queries { get "/players", as: :json }

      expect(json["players"].size).to eq 12
      expect(large).to eq small
    end
  end
end
