require "rails_helper"

RSpec.describe "PATCH /me/level", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:user)  { create(:user) }

  def declare(level, as: user)
    patch "/me/level", params: { level: level }, headers: auth_headers_for(as), as: :json
  end

  it "seeds where the search for your level starts from the NTRP you name" do
    declare("4.0")

    expect(response).to have_http_status(:ok)
    expect(user.rating_for(sport).reload.mu).to eq Ntrp.starting_mu("4.0")
    expect(json["rating"]).to include("level" => "4.0", "ntrp" => "4.0")
  end

  # The self-assessment is a starting point, not a claim about how sure we are.
  it "leaves the system exactly as unsure as it was" do
    declare("5.0")

    expect(user.rating_for(sport).reload.rd).to eq 350.0
    expect(json["rating"]["provisional"]).to be true
    expect(json["rating"]["score"]).to be_nil
  end

  it "can be changed while nothing has been played" do
    declare("2.5")
    declare("3.5")

    expect(user.rating_for(sport).reload.mu).to eq Ntrp.starting_mu("3.5")
  end

  it "is refused once real results exist" do
    user.rating_for(sport).update!(matches_played: Rating::PROVISIONAL_AFTER, mu: 1655.0)

    declare("5.0")

    expect(response).to have_http_status(:unprocessable_content)
    expect(user.rating_for(sport).reload.mu).to eq 1655.0
  end

  it "rejects a level that is not on the NTRP scale" do
    declare("legend")
    expect(response).to have_http_status(:unprocessable_content)

    declare("beginner")
    expect(response).to have_http_status(:unprocessable_content)
  end

  describe "answering the onboarding questions" do
    def answer(**answers)
      patch "/me/level", params: { answers: answers }, headers: auth_headers_for(user), as: :json
    end

    it "maps the answers to an NTRP for those who do not know theirs" do
      answer(versus_club_player: "usually_win", tournaments: "regularly", serve: "reliable")

      expect(response).to have_http_status(:ok)
      expect(user.rating_for(sport).reload.mu).to eq Ntrp.starting_mu("5.0")
      expect(json["rating"]["level"]).to eq "5.0"
    end

    it "marks the player as onboarded so the wizard stops asking" do
      expect { answer(versus_club_player: "even", tournaments: "never", serve: "half") }
        .to change { user.reload.onboarded_at }.from(nil)
      expect(json["user"]["onboarded_at"]).to be_present
    end

    it "rejects an answer nobody offered" do
      answer(versus_club_player: "grand_slam", tournaments: "never", serve: "half")

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "skipping the questions" do
    it "stops asking without touching the rating" do
      post "/me/onboarding/skip", headers: auth_headers_for(user), as: :json

      expect(response).to have_http_status(:ok)
      expect(user.reload.onboarded_at).to be_present
      expect(user.rating_for(sport).mu).to eq 1500.0
      expect(user.rating_for(sport).self_declared_level).to be_nil
    end
  end

  it "turns away an anonymous caller" do
    patch "/me/level", params: { level: "4.0" }, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
