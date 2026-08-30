require "rails_helper"

RSpec.describe "Matches", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }
  let(:challenge) { create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :accepted) }

  def report(as:, score_data: { sets: [ [ 6, 4 ], [ 6, 3 ] ] }, winner: alice)
    post "/challenges/#{challenge.id}/matches",
         params: { match: { winner_id: winner.id, score_data: score_data } },
         headers: auth_headers_for(as), as: :json
  end

  describe "POST /challenges/:id/matches" do
    it "records the match and marks the challenge played" do
      report(as: alice)

      expect(response).to have_http_status(:created)
      expect(json["match"]["score_data"]).to eq({ "sets" => [ [ 6, 4 ], [ 6, 3 ] ] })
      expect(challenge.reload).to be_status_played
    end

    it "schedules the 48h auto-confirm" do
      expect { report(as: alice) }.to have_enqueued_job(MatchAutoConfirmJob)
    end

    it "notifies the other player" do
      expect { report(as: alice) }.to change { bob.notifications.count }.by(1)
      expect(bob.notifications.last.kind).to eq "match_reported"
    end

    it "rejects a report with no score rather than saving a blank one" do
      expect { report(as: alice, score_data: { sets: [] }) }.not_to change(Match, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "rejects a report whose set is missing a game count" do
      report(as: alice, score_data: { sets: [ [ nil, nil ] ] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).not_to include("Translation missing")
    end

    it "refuses a second report on the same challenge" do
      report(as: alice)

      expect { report(as: bob) }.not_to change(Match, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses a challenge that was never accepted" do
      challenge.update!(status: :pending)

      report(as: alice)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "turns away a stranger" do
      post "/challenges/#{challenge.id}/matches",
           params: { match: { winner_id: alice.id, score_data: { sets: [ [ 6, 0 ] ] } } },
           headers: auth_headers_for(create(:user)), as: :json

      expect(response).to have_http_status(:not_found)
    end

    it "turns away an anonymous caller" do
      post "/challenges/#{challenge.id}/matches", params: {}, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "PATCH /matches/:id/confirm" do
    before { report(as: alice) }

    let(:match) { Match.last }

    it "lets the opponent confirm and moves the ratings" do
      perform_enqueued_jobs(only: RatingRecalculationJob) do
        patch "/matches/#{match.id}/confirm", headers: auth_headers_for(bob), as: :json
      end

      expect(response).to have_http_status(:ok)
      expect(match.reload).to be_status_confirmed
      expect(alice.rating_for(sport).reload.mu).to be > 1500.0
    end

    it "stops the reporter confirming their own result" do
      patch "/matches/#{match.id}/confirm", headers: auth_headers_for(alice), as: :json

      expect(response).to have_http_status(:forbidden)
      expect(match.reload).to be_status_reported
    end
  end

  describe "the +400 rating gap cap over the wire" do
    before { bob.rating_for(sport).update!(mu: 2100.0) }

    it "tells the client the rating was left alone and why" do
      report(as: alice)
      match = Match.last

      perform_enqueued_jobs(only: RatingRecalculationJob) do
        patch "/matches/#{match.id}/confirm", headers: auth_headers_for(bob), as: :json
      end

      get "/matches/#{match.id}", headers: auth_headers_for(alice), as: :json

      expect(json["match"]["status"]).to eq "confirmed"
      expect(json["match"]["rating_outcome"]).to eq "skipped_gap"
      expect(json["match"]["rating_gap_cap"]).to eq RatingRecalculator::RATING_GAP_CAP
    end

    it "reports an ordinary match as applied" do
      bob.rating_for(sport).update!(mu: 1550.0)
      report(as: alice)
      match = Match.last

      perform_enqueued_jobs(only: RatingRecalculationJob) do
        patch "/matches/#{match.id}/confirm", headers: auth_headers_for(bob), as: :json
      end

      get "/matches/#{match.id}", headers: auth_headers_for(alice), as: :json

      expect(json["match"]["rating_outcome"]).to eq "applied"
    end
  end

  describe "PATCH /matches/:id/dispute" do
    before { report(as: alice) }

    it "lets the opponent dispute and leaves the ratings untouched" do
      patch "/matches/#{Match.last.id}/dispute", headers: auth_headers_for(bob), as: :json

      expect(Match.last.reload).to be_status_disputed
      expect(alice.rating_for(sport).reload.mu).to eq 1500.0
    end
  end
end
