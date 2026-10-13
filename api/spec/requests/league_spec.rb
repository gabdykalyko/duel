require "rails_helper"

RSpec.describe "League", type: :request do
  include ActiveJob::TestHelper

  let(:sport)  { Sport.find_by!(slug: "tennis") }
  let(:season) { create(:league_season) }

  def player(mu)
    create(:user).tap { |u| u.rating_for(sport).update!(mu: mu) }
  end

  def sign_up(user, s = season)
    post "/league/seasons/#{s.id}/entry", headers: auth_headers_for(user), as: :json
  end

  def confirmed(challenge, winner:, sets:)
    a, b = challenge.challenger, challenge.opponent
    create(:match, :confirmed, challenge: challenge, sport: sport, player1: a, player2: b,
                               winner: winner, reporter: a, score_data: { "sets" => sets })
    challenge.update!(status: :played)
  end

  describe "signing up" do
    it "is open until the season starts, and can be undone until then" do
      alice = player(1500)

      sign_up(alice)
      expect(response).to have_http_status(:created)
      expect(json["season"]["entries_count"]).to eq 1
      expect(json["season"]["my_entry"]).to eq("division_id" => nil, "final_place" => nil)

      delete "/league/seasons/#{season.id}/entry", headers: auth_headers_for(alice), as: :json
      expect(json["season"]["entries_count"]).to eq 0
    end

    it "is refused once the season is on, in words" do
      season.update!(status: :active)

      sign_up(player(1500))

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).to eq "Сезон закрыт для записи"
    end
  end

  describe "a season from split to finish" do
    let!(:players) { [ 1900, 1800, 1700, 1600, 1500, 1400, 1300 ].map { |mu| player(mu) } }

    before { players.each { |p| season.entries.create!(user: p) } }

    it "splits by rating into groups as even as the numbers allow" do
      season.split!

      sizes = season.divisions.map { |d| d.entries.count }
      expect(sizes).to eq [ 4, 3 ]
      expect(season.divisions.first.entries.map(&:user)).to match_array(players.first(4))
    end

    it "starts with one agreed game per pair, tells everyone, and schedules its own close" do
      season.split!

      expect { season.start! }.to have_enqueued_job(LeagueSeasonCloseJob).with(season.id)

      expect(season.reload).to be_status_active
      pairings = Challenge.where(league_division_id: season.divisions.select(:id))
      expect(pairings.count).to eq 6 + 3 # 4 choose 2, 3 choose 2
      expect(pairings).to all(be_status_accepted)
      expect(players.first.notifications.last.kind).to eq "league_started"
      expect(players.first.notifications.last.data["opponents"]).to eq 3
    end

    it "refuses to start before the split" do
      expect { season.start! }.to raise_error(League::Season::NotReady)
    end

    it "keeps a table: 3 for a win, 1 for a loss, then sets and games" do
      season.split!
      season.start!
      top = season.divisions.first
      a, b, c, _d = top.entries.map(&:user).sort_by(&:id)
      pair = ->(x, y) { Challenge.find_by(league_division: top, challenger_id: [ x.id, y.id ], opponent_id: [ x.id, y.id ]) }

      confirmed(pair.(a, b), winner: a, sets: [ [ 6, 2 ], [ 6, 3 ] ].then { |s| pair.(a, b).challenger == a ? s : s.map(&:reverse) })
      confirmed(pair.(a, c), winner: c, sets: [ [ 4, 6 ], [ 6, 4 ], [ 3, 6 ] ].then { |s| pair.(a, c).challenger == a ? s : s.map(&:reverse) })

      get "/league", headers: auth_headers_for(a), as: :json
      table = json["seasons"].first["divisions"].first["standings"]
      row = ->(u) { table.find { |r| r["user"]["id"] == u.id } }

      expect(row.(a)).to include("played" => 2, "wins" => 1, "losses" => 1, "points" => 4,
                                 "sets_won" => 3, "sets_lost" => 2, "games_won" => 25, "games_lost" => 21)
      expect(row.(c)["points"]).to eq 3
      expect(row.(b)["points"]).to eq 1
      expect(table.first["user"]["id"]).to eq a.id
    end

    it "closes after the grace period: unplayed pairings lapse, places are fixed, everyone hears" do
      season.split!
      season.start!
      top = season.divisions.first
      a, b = top.entries.map(&:user)
      game = Challenge.find_by(league_division: top, challenger_id: [ a.id, b.id ], opponent_id: [ a.id, b.id ])
      confirmed(game, winner: a, sets: [ [ 6, 0 ], [ 6, 0 ] ].then { |s| game.challenger == a ? s : s.map(&:reverse) })

      expect(season.finish!).to be false # not yet: the grace period is ahead

      travel_to(season.closes_at + 1.minute) do
        expect(OverdueSweepJob.perform_now[:seasons_to_close]).to eq 1
        perform_enqueued_jobs
      end

      expect(season.reload).to be_status_finished
      expect(Challenge.where(league_division: top, status: :accepted)).to be_empty
      expect(top.entries.find_by(user: a).final_place).to eq 1
      expect(a.notifications.last.kind).to eq "league_finished"
      expect(a.notifications.last.data["place"]).to eq 1
    end
  end

  describe "setting the time of an agreed game" do
    let(:alice) { player(1500) }
    let(:bob)   { player(1500) }
    let(:game)  { create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted, accepted_at: 1.day.ago) }

    it "sets time and court, starts the reminders over and tells the other player" do
      at = 3.days.from_now.change(usec: 0)

      expect {
        patch "/challenges/#{game.id}/schedule", params: { challenge: { scheduled_for: at.iso8601, location: "Gorky Park" } },
                                                 headers: auth_headers_for(bob), as: :json
      }.to have_enqueued_job(GameReminderJob).twice

      expect(response).to have_http_status(:ok)
      expect(Time.zone.parse(json["challenge"]["scheduled_for"])).to eq at
      expect(json["challenge"]["location"]).to eq "Gorky Park"
      expect(alice.notifications.last.kind).to eq "game_scheduled"
    end

    it "asks both to confirm again when the time moves" do
      game.update!(scheduled_for: 2.days.from_now, challenger_confirmed_at: Time.current)

      patch "/challenges/#{game.id}/schedule", params: { challenge: { scheduled_for: 4.days.from_now.iso8601 } },
                                               headers: auth_headers_for(bob), as: :json

      expect(json["challenge"]["confirmed"]).to eq("challenger" => false, "opponent" => false)
    end

    it "refuses a time in the past, in words, and a stranger" do
      patch "/challenges/#{game.id}/schedule", params: { challenge: { scheduled_for: 1.hour.ago.iso8601 } },
                                               headers: auth_headers_for(alice), as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).not_to include("Translation missing")

      patch "/challenges/#{game.id}/schedule", params: { challenge: { scheduled_for: 2.days.from_now.iso8601 } },
                                               headers: auth_headers_for(player(1500)), as: :json
      expect(response).to have_http_status(:not_found)
    end
  end
end
