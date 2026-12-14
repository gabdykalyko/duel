require "rails_helper"

RSpec.describe "Players (leaderboard)", type: :request do
  let(:sport)   { Sport.find_by!(slug: "tennis") }
  let(:viewer)  { create(:user, show_in_leaderboard: false) }
  let(:headers) { auth_headers_for(viewer) }

  describe "GET /players/:id" do
    it "names the courts the player is the regular of, and the same goes on their own profile" do
      arena = create(:court, name: "Almaty Arena")
      regular = create(:user)
      3.times do
        challenge = create(:challenge, challenger: regular, sport: sport, location: arena.label, status: :played)
        create(:match, :confirmed, sport: sport, challenge: challenge, player1: regular, player2: challenge.opponent)
      end

      get "/players/#{regular.id}", headers: headers, as: :json
      expect(json["player"]["regular_at"]).to eq [ { "court_id" => arena.id, "label" => arena.label, "matches" => 3 } ]

      get "/me", headers: auth_headers_for(regular), as: :json
      expect(json["user"]["regular_at"]).to eq [ { "court_id" => arena.id, "label" => arena.label, "matches" => 3 } ]
    end

    it "withholds the score of a player who has not played yet" do
      newcomer = create(:user)

      get "/players/#{newcomer.id}", headers: headers, as: :json

      expect(json["player"]).to include("score" => nil, "rank" => nil, "provisional" => true)
      expect(json["player"]["matches_to_calibrate"]).to eq Rating::PROVISIONAL_AFTER
    end

    it "publishes the score once the player is calibrated" do
      settled = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1642.0, matches_played: 6) }

      get "/players/#{settled.id}", headers: headers, as: :json

      expect(json["player"]).to include("score" => 3.97, "provisional" => false)
    end

    it "reaches a player the leaderboard page would never list" do
      create_list(:user, 3)
      deep = create(:user).tap { |u| u.rating_for(sport).update!(mu: 900.0) }

      get "/players/#{deep.id}", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(json["player"]["user"]["id"]).to eq deep.id
      expect(json["player"]["provisional"]).to be true
    end

    it "reports the player's standing" do
      create(:user).rating_for(sport).update!(mu: 1800.0, matches_played: 9)
      second = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1700.0, matches_played: 9) }

      get "/players/#{second.id}", headers: headers, as: :json

      expect(json["player"]["rank"]).to eq 2
    end

    # Opting out hides you from the list, not from a profile someone reaches
    # from a challenge or a chat they already share with you.
    it "still serves a player who opted out of the leaderboard, without a rank" do
      hidden = create(:user, show_in_leaderboard: false)

      get "/players/#{hidden.id}", headers: headers, as: :json

      expect(response).to have_http_status(:ok)
      expect(json["player"]["rank"]).to be_nil
    end

    it "carries what the player wrote about themselves" do
      player = create(:user, bio: "Играю по выходным, левша, подача так себе.")

      get "/players/#{player.id}", headers: headers, as: :json

      expect(json["player"]["user"]["bio"]).to eq "Играю по выходным, левша, подача так себе."
    end

    it "honours the privacy toggles" do
      shy = create(:user, first_name: "Айгуль", last_name: "Серикова", city: "Алматы",
                          show_full_name: false, show_city: false)

      get "/players/#{shy.id}", headers: headers, as: :json

      expect(json["player"]["user"]["full_name"]).to eq "Айгуль С."
      expect(json["player"]["user"]["city"]).to be_nil
    end

    it "acts as though a blocked player is not there" do
      other = create(:user)
      create(:block, blocker: other, blocked: viewer)

      get "/players/#{other.id}", headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "is closed to anonymous visitors" do
      get "/players/#{create(:user).id}", as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "404s on an unknown id" do
      get "/players/999999", headers: headers, as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /players/:id — the phone" do
    let(:sharer) { create(:user, show_phone_to_opponents: true, phone: "+77770001122") }

    def phone_in_profile
      get "/players/#{sharer.id}", headers: headers, as: :json
      json["player"]["user"]["phone"]
    end

    it "is absent for a stranger, key and all" do
      get "/players/#{sharer.id}", headers: headers, as: :json

      expect(json["player"]["user"].keys).not_to include("phone")
    end

    it "is absent while the challenge is only proposed" do
      create(:challenge, challenger: viewer, opponent: sharer, status: :pending)

      expect(phone_in_profile).to be_nil
    end

    it "arrives once the challenge is accepted" do
      create(:challenge, challenger: viewer, opponent: sharer, status: :accepted)

      expect(phone_in_profile).to eq "+77770001122"
    end

    it "arrives after a match the two of them played" do
      create(:match, :confirmed, player1: sharer, player2: viewer, sport: sport)

      expect(phone_in_profile).to eq "+77770001122"
    end

    it "stays absent for a player who left the toggle off" do
      sharer.update!(show_phone_to_opponents: false)
      create(:challenge, challenger: viewer, opponent: sharer, status: :accepted)

      expect(phone_in_profile).to be_nil
    end

    it "is not shared with an opponent either of them has blocked" do
      create(:challenge, challenger: viewer, opponent: sharer, status: :accepted)
      create(:block, blocker: sharer, blocked: viewer)

      # A block hides the profile outright, so the phone cannot arrive with it.
      get "/players/#{sharer.id}", headers: headers, as: :json
      expect(response).to have_http_status(:not_found)
    end

    it "never rides along in the leaderboard" do
      create(:challenge, challenger: viewer, opponent: sharer, status: :accepted)

      get "/players", headers: headers, as: :json

      expect(json["players"].flat_map { |p| p["user"].keys }).not_to include("phone")
    end
  end

  describe "GET /players" do
    # The list carries real names, cities and districts; in a single-city
    # community that is a safety question, not a marketing one.
    it "is closed to anonymous visitors" do
      create(:user)

      get "/players", as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "opens to a signed-in player" do
      viewer = create(:user)

      get "/players", headers: auth_headers_for(viewer), as: :json

      expect(response).to have_http_status(:ok)
    end

    describe "standing" do
      let(:ranked_user) { ->(mu) { create(:user).tap { |u| u.rating_for(sport).update!(mu: mu, matches_played: 9) } } }

      it "splits the ranked table from the players still calibrating, and counts the latter" do
        settled  = ranked_user.(1500.0)
        newcomer = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1600.0, matches_played: 2) }

        get "/players", params: { standing: "ranked" }, headers: headers, as: :json
        expect(json["players"].map { |p| p["user"]["id"] }).to eq [ settled.id ]
        expect(json["meta"]["calibrating"]).to eq 1

        get "/players", params: { standing: "calibrating" }, headers: headers, as: :json
        expect(json["players"].map { |p| p["user"]["id"] }).to eq [ newcomer.id ]
        expect(json["players"].first["rank"]).to be_nil
      end

      it "tells the viewer their place, the gap to the one above and who is right behind" do
        top    = ranked_user.(1700.0)
        me     = ranked_user.(1650.0)
        chaser = ranked_user.(1647.0)
        ranked_user.(1500.0)

        get "/players", params: { standing: "ranked", per_page: 1 }, headers: auth_headers_for(me), as: :json

        you = json["meta"]["you"]
        expect(you).to include("rank" => 2, "score" => me.rating_for(sport).public_score)
        expect(you["ahead"]).to include("rank" => 1, "gap" => Ntrp.scale_delta(50.0))
        expect(you["ahead"]["user"]["id"]).to eq top.id
        expect(you["behind"]).to include("rank" => 3, "gap" => 0.01)
        expect(you["behind"]["user"]["id"]).to eq chaser.id
        # The neighbours are shown like any other player: no phone.
        expect(you["behind"]["user"]).not_to have_key("phone")
      end

      it "agrees with the list on a tie" do
        first  = ranked_user.(1600.0)
        second = ranked_user.(1600.0)

        get "/players", params: { standing: "ranked" }, headers: auth_headers_for(second), as: :json

        listed = json["players"].find { |p| p["user"]["id"] == second.id }
        expect(json["meta"]["you"]["rank"]).to eq listed["rank"]
        expect(json["meta"]["you"]["ahead"]["user"]["id"]).to eq first.id
      end

      it "counts places under the filters the list is under" do
        ranked_user.(1800.0).update!(city: "Astana")
        me = ranked_user.(1600.0).tap { |u| u.update!(city: "Almaty") }

        get "/players", params: { city: "Almaty" }, headers: auth_headers_for(me), as: :json

        expect(json["meta"]["you"]).to include("rank" => 1, "ahead" => nil)
      end

      it "has no place for a viewer who is calibrating or opted out" do
        ranked_user.(1600.0)

        get "/players", headers: auth_headers_for(create(:user)), as: :json
        expect(json["meta"]["you"]).to be_nil

        hidden = ranked_user.(1700.0).tap { |u| u.update!(show_in_leaderboard: false) }
        get "/players", headers: auth_headers_for(hidden), as: :json
        expect(json["meta"]["you"]).to be_nil
      end

      it "leaves out a neighbour the viewer has blocked" do
        me = ranked_user.(1600.0)
        blocked = ranked_user.(1650.0)
        create(:block, blocker: me, blocked: blocked)

        get "/players", headers: auth_headers_for(me), as: :json

        expect(json["meta"]["you"]).to include("rank" => 1, "ahead" => nil)
      end
    end

    it "keeps calibrated players above everyone still finding their level" do
      settled = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1400.0, matches_played: 9) }
      newcomer = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1900.0, matches_played: 1) }

      get "/players", headers: headers, as: :json

      rows = json["players"]
      expect(rows.map { |p| p["user"]["id"] }).to eq [ settled.id, newcomer.id ]
      expect(rows.first).to include("rank" => 1, "score" => 3.16, "provisional" => false)
      # A high self-assessment must not buy a place above people who have played.
      expect(rows.last).to include("rank" => nil, "score" => nil, "provisional" => true)
      expect(rows.last["matches_to_calibrate"]).to eq 4
    end

    it "reports how sure it is about each player" do
      create(:user).rating_for(sport).update!(rd: 60.0, matches_played: 9)

      get "/players", headers: headers, as: :json

      expect(json["players"].first["confidence"]).to eq "high"
    end

    it "ranks by rating, highest first" do
      top    = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1800.0, matches_played: 9) }
      middle = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1600.0, matches_played: 9) }
      bottom = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1400.0, matches_played: 9) }

      get "/players", headers: headers, as: :json

      expect(json["players"].map { |p| p["user"]["id"] }).to eq [ top.id, middle.id, bottom.id ]
      expect(json["players"].map { |p| p["rank"] }).to eq [ 1, 2, 3 ]
    end

    it "leaves out players who opted out of the leaderboard" do
      shown  = create(:user)
      hidden = create(:user, show_in_leaderboard: false)

      get "/players", headers: headers, as: :json

      ids = json["players"].map { |p| p["user"]["id"] }
      expect(ids).to include(shown.id)
      expect(ids).not_to include(hidden.id)
    end

    it "hides blocked players from a signed-in viewer, in both directions" do
      i_blocked  = create(:user)
      blocked_me = create(:user)
      create(:block, blocker: viewer, blocked: i_blocked)
      create(:block, blocker: blocked_me, blocked: viewer)

      get "/players", headers: headers, as: :json

      ids = json["players"].map { |p| p["user"]["id"] }
      expect(ids).not_to include(i_blocked.id, blocked_me.id)
    end

    it "still shows those players to everyone else" do
      other = create(:user)
      create(:block, blocker: create(:user), blocked: other)

      get "/players", headers: headers, as: :json

      expect(json["players"].map { |p| p["user"]["id"] }).to include(other.id)
    end

    it "honours the privacy toggles on each row" do
      create(:user, first_name: "Айгуль", last_name: "Серикова", city: "Алматы", district: "Бостандык",
                    show_full_name: false, show_city: false, show_district: false)

      get "/players", headers: headers, as: :json

      row = json["players"].first["user"]
      expect(row["full_name"]).to eq "Айгуль С."
      expect(row["last_name"]).to be_nil
      expect(row["city"]).to be_nil
      expect(row["district"]).to be_nil
    end

    it "pages" do
      create_list(:user, 3)

      get "/players", params: { per_page: 2, page: 2 }, headers: headers

      expect(json["players"].size).to eq 1
      expect(json["meta"]).to include("page" => 2, "per_page" => 2, "total" => 3, "total_pages" => 2)
    end

    it "clamps a hostile per_page" do
      get "/players", params: { per_page: 10_000 }, headers: headers

      expect(json["meta"]["per_page"]).to eq PlayersController::MAX_PER_PAGE
    end

    # PublicUserSerializer asks each user whether a photo is attached.
    it "costs the same number of queries however many players are listed" do
      headers # sign in before measuring; the login itself costs queries
      create_list(:user, 3)
      small = count_queries { get "/players", headers: headers, as: :json }

      create_list(:user, 9)
      large = count_queries { get "/players", headers: headers, as: :json }

      expect(json["players"].size).to eq 12
      expect(large).to eq small
    end
  end

  describe "who is a game either could win" do
    def settle(user, mu)
      user.rating_for(sport).update!(mu: mu, rd: 60.0, matches_played: 10)
      user
    end

    before { settle(viewer, 1500.0) }

    it "marks an even opponent and not a much stronger one" do
      even   = settle(create(:user), 1540.0)
      strong = settle(create(:user), 1800.0)

      get "/players/#{even.id}", headers: headers, as: :json
      expect(json["player"]["even_match"]).to be true
      expect(json["player"]["win_chance"]).to be_between(35, 50)

      get "/players/#{strong.id}", headers: headers, as: :json
      expect(json["player"]["even_match"]).to be false
      expect(json["player"]["win_chance"]).to be < 35
    end

    it "gives no percentage while either score is hidden" do
      newcomer = create(:user)

      get "/players/#{newcomer.id}", headers: headers, as: :json

      expect(json["player"]["win_chance"]).to be_nil
      expect(json["player"]["reliability"]).to eq 0
    end

    it "marks rows in the list without a query per row" do
      settle(create(:user, show_in_leaderboard: true), 1520.0)
      get "/players", headers: headers, as: :json
      expect(json["players"].first).to include("even_match" => true, "reliability" => be > 90)

      3.times { |i| settle(create(:user), 1500.0 + i) }
      expect(count_queries { get "/players", headers: headers, as: :json })
        .to eq(count_queries { get "/players", headers: headers, as: :json })
    end
  end

  describe "filtering by NTRP" do
    it "keeps to players whose rating sits in that band, and says each one's NTRP" do
      three_five = create(:user).tap { |u| u.rating_for(sport).update!(mu: 1560.0, matches_played: 8) }
      create(:user).tap { |u| u.rating_for(sport).update!(mu: 1700.0, matches_played: 8) }

      get "/players", params: { level: "3.5" }, headers: headers
      ids = json["players"].map { |p| p["user"]["id"] }
      expect(ids).to eq [ three_five.id ]
      expect(json["players"].first["level"]).to eq "3.5"
    end
  end
end
