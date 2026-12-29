require "rails_helper"

RSpec.describe "Challenges", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user) }
  let(:bob)   { create(:user) }

  def propose(as: alice, **attrs)
    post "/challenges",
         params: { challenge: { opponent_id: bob.id, sport_id: sport.id, scheduled_for: 3.days.from_now.iso8601 }.merge(attrs) },
         headers: auth_headers_for(as), as: :json
  end

  describe "proposing a game" do
    it "carries the time and the court" do
      when_we_play = 3.days.from_now.change(usec: 0)

      propose(scheduled_for: when_we_play.iso8601, location: "Almaty Arena, корт 3")

      expect(response).to have_http_status(:created)
      expect(Time.zone.parse(json["challenge"]["scheduled_for"])).to eq when_we_play
      expect(json["challenge"]["location"]).to eq "Almaty Arena, корт 3"
    end

    it "refuses a challenge without a time, in words, while the court stays optional" do
      expect { propose(scheduled_for: nil) }.not_to change(Challenge, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).to include("укажите день и час")

      propose(location: nil)
      expect(response).to have_http_status(:created)
    end

    # Sent before a time was required: still open, answerable and schedulable.
    it "still works with a challenge that has no time" do
      old = create(:challenge, challenger: alice, opponent: bob, sport: sport)

      get "/challenges/#{old.id}", headers: auth_headers_for(bob)
      expect(json["challenge"]["scheduled_for"]).to be_nil

      patch "/challenges/#{old.id}/accept", headers: auth_headers_for(bob), as: :json
      expect(response).to have_http_status(:ok)

      patch "/challenges/#{old.id}/schedule", params: { challenge: { scheduled_for: 2.days.from_now.iso8601 } },
                                              headers: auth_headers_for(alice), as: :json
      expect(response).to have_http_status(:ok)
    end

    it "refuses a time that has already passed" do
      propose(scheduled_for: 1.hour.ago.iso8601)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).not_to include("Translation missing")
    end

    it "tells the opponent how long they have to answer" do
      when_we_play = 2.days.from_now.change(usec: 0)

      propose(scheduled_for: when_we_play.iso8601)

      expect(Time.zone.parse(json["challenge"]["expires_at"])).to eq when_we_play
    end

    it "schedules the challenge to expire on its own" do
      expect { propose }.to have_enqueued_job(ChallengeExpiryJob)
    end

    it "stops naming an expiry once the challenge is answered" do
      propose
      challenge = Challenge.last

      patch "/challenges/#{challenge.id}/accept", headers: auth_headers_for(bob), as: :json

      expect(json["challenge"]["expires_at"]).to be_nil
    end

    it "refuses a blocked opponent" do
      create(:block, blocker: bob, blocked: alice)

      propose

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "an expired challenge" do
    it "can no longer be accepted" do
      propose
      challenge = Challenge.last
      ChallengeExpiryJob.perform_now(challenge.id)

      patch "/challenges/#{challenge.id}/accept", headers: auth_headers_for(bob), as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(challenge.reload).to be_status_expired
    end
  end
end
