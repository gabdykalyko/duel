require "rails_helper"

RSpec.describe "PATCH /me/level", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:user)  { create(:user) }

  def declare(level, as: user)
    patch "/me/level", params: { level: level }, headers: auth_headers_for(as), as: :json
  end

  it "seeds where the search for your level starts" do
    declare("advanced")

    expect(response).to have_http_status(:ok)
    expect(user.rating_for(sport).reload.mu).to eq Rating::STARTING_MU.fetch("advanced")
  end

  # The self-assessment is a starting point, not a claim about how sure we are.
  it "leaves the system exactly as unsure as it was" do
    declare("pro")

    expect(user.rating_for(sport).reload.rd).to eq 350.0
    expect(json["rating"]["provisional"]).to be true
    expect(json["rating"]["score"]).to be_nil
  end

  it "can be changed while nothing has been played" do
    declare("beginner")
    declare("intermediate")

    expect(user.rating_for(sport).reload.mu).to eq Rating::STARTING_MU.fetch("intermediate")
  end

  it "is refused once real results exist" do
    user.rating_for(sport).update!(matches_played: Rating::PROVISIONAL_AFTER, mu: 1655.0)

    declare("pro")

    expect(response).to have_http_status(:unprocessable_content)
    expect(user.rating_for(sport).reload.mu).to eq 1655.0
  end

  it "rejects a level nobody offered" do
    declare("legend")

    expect(response).to have_http_status(:unprocessable_content)
  end

  it "turns away an anonymous caller" do
    patch "/me/level", params: { level: "pro" }, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
