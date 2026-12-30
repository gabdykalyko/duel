require "rails_helper"

# Limits on one person, not one source: what stops a single account messaging
# or challenging the whole city. Far above what arranging games produces.
RSpec.describe "Per-player limits", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:spammer) { create(:user) }
  let(:headers) { auth_headers_for(spammer) }

  before { Rack::Attack.reset! }

  it "stops the 21st challenge in an hour, in words, and leaves everyone else alone" do
    opponents = create_list(:user, 21)
    opponents.first(20).each do |o|
      post "/challenges", params: { challenge: { opponent_id: o.id, sport_id: sport.id, scheduled_for: 1.day.from_now.iso8601 } }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
    end

    post "/challenges", params: { challenge: { opponent_id: opponents.last.id, sport_id: sport.id, scheduled_for: 1.day.from_now.iso8601 } }, headers: headers, as: :json
    expect(response).to have_http_status(:too_many_requests)
    expect(json["error"]).to eq "Слишком часто. Подождите немного и попробуйте снова."

    someone_else = create(:user)
    post "/challenges", params: { challenge: { opponent_id: opponents.last.id, sport_id: sport.id, scheduled_for: 1.day.from_now.iso8601 } },
                        headers: auth_headers_for(someone_else), as: :json
    expect(response).to have_http_status(:created)
  end

  it "stops a flood of messages within a minute and lets them through again after it" do
    friend = create(:user)
    convo = Conversation.between(spammer, friend).tap { |c| c.update!(requester_id: friend.id, status: :accepted) }
    send_one = -> { post "/conversations/#{convo.id}/messages", params: { message: { body: "привет" } }, headers: headers, as: :json }

    30.times do
      send_one.call
      expect(response).to have_http_status(:created)
    end
    send_one.call
    expect(response).to have_http_status(:too_many_requests)

    travel 61.seconds
    send_one.call
    expect(response).to have_http_status(:created)
  end
end
