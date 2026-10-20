require "rails_helper"

RSpec.describe "Open games", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:author) { create(:user) }
  let(:bob)    { create(:user) }
  let(:carol)  { create(:user) }

  def post_game(as: author, **attrs)
    post "/open_games",
         params: { open_game: { sport_id: sport.id, starts_at: 2.days.from_now.change(usec: 0).iso8601,
                                city: "Алматы", location: "Almaty Arena" }.merge(attrs) },
         headers: auth_headers_for(as), as: :json
  end

  def respond_to_game(game, as:, message: nil)
    post "/open_games/#{game.id}/respond", params: { open_game: { message: message } },
         headers: auth_headers_for(as), as: :json
  end

  describe "posting" do
    it "carries the time, the place and the note" do
      post_game(note: "Корт 8000 ₸/час, делим пополам")

      expect(response).to have_http_status(:created)
      game = json["open_game"]
      expect(game["location"]).to eq "Almaty Arena"
      expect(game["note"]).to eq "Корт 8000 ₸/час, делим пополам"
      expect(game["state"]).to eq "open"
      expect(game["is_mine"]).to be true
    end

    it "explains a refusal in words" do
      post_game(starts_at: 1.hour.ago.iso8601)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).not_to include("Translation missing")
    end

    it "requires an account" do
      post "/open_games", params: { open_game: { sport_id: sport.id } }, as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "the feed" do
    it "lists other players' open postings, soonest first, with the author's level" do
      later  = create(:open_game, user: bob, starts_at: 3.days.from_now)
      sooner = create(:open_game, user: carol, starts_at: 1.day.from_now)
      create(:open_game, user: author)

      get "/open_games", headers: auth_headers_for(author)

      expect(json["open_games"].map { |g| g["id"] }).to eq [ sooner.id, later.id ]
      expect(json["open_games"].first["author_rating"]).to include("provisional" => true)
      expect(json["open_games"].first["author"]).not_to have_key("phone")
    end

    it "drops postings that are past, filled or withdrawn" do
      past = create(:open_game, user: bob)
      past.update_columns(starts_at: 1.minute.ago)
      create(:open_game, user: bob, status: :filled)
      create(:open_game, user: bob, status: :withdrawn)

      get "/open_games", headers: auth_headers_for(author)

      expect(json["open_games"]).to be_empty
    end

    it "hides players blocked in either direction" do
      create(:open_game, user: bob)
      create(:block, blocker: bob, blocked: author)

      get "/open_games", headers: auth_headers_for(author)

      expect(json["open_games"]).to be_empty
    end

    it "filters by city" do
      create(:open_game, user: bob, city: "Алматы")
      create(:open_game, user: carol, city: "Астана")

      get "/open_games", params: { city: "Астана" }, headers: auth_headers_for(author)

      expect(json["open_games"].map { |g| g["city"] }).to eq [ "Астана" ]
    end

    it "shows your own postings under mine=1, filled ones included" do
      create(:open_game, user: author, status: :filled)
      create(:open_game, user: bob)

      get "/open_games", params: { mine: 1 }, headers: auth_headers_for(author)

      expect(json["open_games"].map { |g| g["state"] }).to eq [ "filled" ]
    end

    it "does not grow a query per posting" do
      create(:open_game, user: bob)
      headers = auth_headers_for(author)
      get "/open_games", headers: headers
      few = count_queries { get "/open_games", headers: headers }

      [ carol, create(:user), create(:user) ].each { |u| create(:open_game, user: u) }
      many = count_queries { get "/open_games", headers: headers }

      expect(many).to eq few
    end
  end

  describe "responding" do
    let!(:game) { create(:open_game, user: author) }

    it "sends the author a challenge for that time and place" do
      expect { respond_to_game(game, as: bob, message: "Я в деле") }
        .to have_enqueued_job(ChallengeExpiryJob)

      expect(response).to have_http_status(:created)
      challenge = Challenge.last
      expect(challenge).to have_attributes(challenger_id: bob.id, opponent_id: author.id,
                                           open_game_id: game.id, location: game.location,
                                           message: "Я в деле")
      expect(challenge.scheduled_for).to eq game.starts_at
      expect(author.notifications.last).to be_kind_open_game_responded
    end

    it "shows the responder that they responded" do
      respond_to_game(game, as: bob)
      get "/open_games/#{game.id}", headers: auth_headers_for(bob)

      expect(json["open_game"]["my_response"]).to include("status" => "pending")
      expect(json["open_game"]["pending_responses"]).to eq 1
    end

    it "refuses a second live response from the same player" do
      respond_to_game(game, as: bob)
      respond_to_game(game, as: bob)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to be_present
    end

    it "refuses the author's own posting" do
      respond_to_game(game, as: author)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses a posting whose time has passed" do
      game.update_columns(starts_at: 1.minute.ago)
      respond_to_game(game, as: bob)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "treats a blocked author's posting as not there" do
      create(:block, blocker: author, blocked: bob)
      respond_to_game(game, as: bob)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "accepting a response" do
    let!(:game) { create(:open_game, user: author) }

    before do
      respond_to_game(game, as: bob)
      respond_to_game(game, as: carol)
    end

    let(:bobs)   { Challenge.find_by!(challenger: bob) }
    let(:carols) { Challenge.find_by!(challenger: carol) }

    it "fills the posting and tells the others it is gone" do
      patch "/challenges/#{bobs.id}/accept", headers: auth_headers_for(author), as: :json

      expect(response).to have_http_status(:ok)
      expect(game.reload).to be_status_filled
      expect(carols.reload).to be_status_declined
      expect(carol.notifications.last).to be_kind_open_game_closed
    end

    it "does not let a second response be accepted after the first" do
      headers = auth_headers_for(author)
      patch "/challenges/#{bobs.id}/accept", headers: headers, as: :json
      carols.update_columns(status: Challenge.statuses[:pending])

      patch "/challenges/#{carols.id}/accept", headers: headers, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(carols.reload).to be_status_pending
    end

    it "puts the posting back up when the accepted responder cancels" do
      patch "/challenges/#{bobs.id}/accept", headers: auth_headers_for(author), as: :json
      patch "/challenges/#{bobs.id}/cancel", headers: auth_headers_for(bob), as: :json

      expect(game.reload).to be_status_open
      get "/open_games", headers: auth_headers_for(carol)
      expect(json["open_games"].map { |g| g["id"] }).to eq [ game.id ]
    end

    it "tells whoever lost the slot that it is free again, once, and lets them answer anew" do
      patch "/challenges/#{bobs.id}/accept", headers: auth_headers_for(author), as: :json
      patch "/challenges/#{bobs.id}/cancel", headers: auth_headers_for(bob), as: :json

      expect(carol.notifications.last).to be_kind_open_game_reopened
      expect(NotificationSerializer.new(carol.notifications.last).serializable_hash["href"]).to eq "/games"

      respond_to_game(game, as: carol)
      expect(response).to have_http_status(:created)

      # Taken and freed again: the bench was told already and has answered.
      patch "/challenges/#{Challenge.where(challenger: carol).last.id}/accept", headers: auth_headers_for(author), as: :json
      patch "/challenges/#{Challenge.where(challenger: carol).last.id}/cancel", headers: auth_headers_for(carol), as: :json
      expect(carol.notifications.where(kind: :open_game_reopened).count).to eq 1
    end

    it "does not call back somebody the author turned down" do
      patch "/challenges/#{carols.id}/decline", headers: auth_headers_for(author), as: :json
      patch "/challenges/#{bobs.id}/accept", headers: auth_headers_for(author), as: :json
      patch "/challenges/#{bobs.id}/cancel", headers: auth_headers_for(bob), as: :json

      expect(carol.notifications.kind_open_game_reopened).to be_empty
    end
  end

  describe "withdrawing" do
    let!(:game) { create(:open_game, user: author) }

    it "takes the posting down and declines whoever responded" do
      respond_to_game(game, as: bob)

      patch "/open_games/#{game.id}/withdraw", headers: auth_headers_for(author), as: :json

      expect(json["open_game"]["state"]).to eq "withdrawn"
      expect(Challenge.find_by!(challenger: bob)).to be_status_declined
      expect(bob.notifications.last).to be_kind_open_game_closed
    end

    it "is the author's alone" do
      patch "/open_games/#{game.id}/withdraw", headers: auth_headers_for(bob), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(game.reload).to be_status_open
    end
  end

  describe "a level range" do
    def feed_for(user)
      get "/open_games", headers: auth_headers_for(user), as: :json
      json["open_games"]
    end

    it "is kept on the posting and says whether the reader is in it" do
      post_game(min_level: "3.0", max_level: "4.0")
      expect(response).to have_http_status(:created)
      expect(json["open_game"]).to include("min_level" => "3.0", "max_level" => "4.0")

      bob.rating_for(sport).update!(mu: 1500.0, matches_played: 10)    # NTRP 3.5
      carol.rating_for(sport).update!(mu: 1300.0, matches_played: 10)  # NTRP 2.5

      expect(feed_for(bob).first["fits_my_level"]).to be true
      expect(feed_for(carol).first["fits_my_level"]).to be false
    end

    it "fits everybody when left open" do
      post_game
      carol.rating_for(sport).update!(mu: 1300.0, matches_played: 10)

      expect(feed_for(carol).first["fits_my_level"]).to be true
    end

    it "refuses a range upside down, and a level that does not exist, in words" do
      post_game(min_level: "4.0", max_level: "2.5")
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"].join).to include("нижней границы")

      post_game(min_level: "legend")
      expect(response).to have_http_status(:unprocessable_content)

      post_game(min_level: "advanced")
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "does not stop somebody outside it from answering" do
      post_game(min_level: "5.0")
      game = OpenGame.last
      carol.rating_for(sport).update!(mu: 1300.0)

      respond_to_game(game, as: carol)

      expect(response).to have_http_status(:created)
    end
  end
end
