require "rails_helper"

# The two ways a player leaves: deleting their own account, and being
# suspended by the operator. Both have to end every session, take the player
# out of every list, and leave nobody waiting on a game they will not play.
RSpec.describe "Leaving", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:leaver) { create(:user, first_name: "Ерлан", last_name: "Касымов", bio: "Играю по утрам") }
  let(:bob)    { create(:user) }
  let(:carol)  { create(:user) }

  describe "DELETE /me" do
    it "ends every token the account holds" do
      headers = auth_headers_for(leaver)
      other_device = auth_headers_for(leaver)

      delete "/me", headers: headers, as: :json
      expect(response).to have_http_status(:ok)

      get "/me", headers: other_device, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it "takes away who they were and keeps the row" do
      delete "/me", headers: auth_headers_for(leaver), as: :json
      leaver.reload

      expect(leaver).to be_deleted
      expect(leaver.attributes.values_at("telegram_id", "phone", "first_name", "last_name", "bio", "city"))
        .to all(be_nil)
      expect(leaver.show_in_leaderboard).to be false
    end

    it "lets the same Telegram start a fresh account" do
      headers = auth_headers_for(leaver)
      telegram_id = leaver.reload.telegram_id
      delete "/me", headers: headers, as: :json

      telegram_sign_in({ "id" => telegram_id, "first_name" => "Ерлан" })

      expect(response).to have_http_status(:ok)
      expect(json["new_user"]).to be true
      expect(json["user"]["id"]).not_to eq leaver.id
    end

    it "leaves opponents' matches and ratings as they were, under a name that says what happened" do
      match = create(:match, :confirmed, sport: sport, player1: leaver, player2: bob, winner: bob, reporter: bob)
      RatingRecalculator.call(match)
      bob_mu = bob.rating_for(sport).reload.mu

      delete "/me", headers: auth_headers_for(leaver), as: :json

      expect(bob.rating_for(sport).reload.mu).to eq bob_mu
      get "/matches/#{match.id}", headers: auth_headers_for(bob), as: :json
      expect(json["match"]["player1"]["full_name"]).to eq "Удалённый игрок"
      expect(json["match"]["player1"]["deleted"]).to be true
    end

    it "kills the card link" do
      token = leaver.invite_token
      delete "/me", headers: auth_headers_for(leaver), as: :json

      get "/i/#{token}", as: :json
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "what a leaving player was in the middle of" do
    def leave!
      delete "/me", headers: auth_headers_for(leaver), as: :json
    end

    it "takes their postings down and tells whoever had answered" do
      game = create(:open_game, user: leaver, sport: sport)
      response_from_bob = create(:challenge, challenger: bob, opponent: leaver, sport: sport, open_game: game)

      leave!

      expect(game.reload).to be_status_withdrawn
      expect(response_from_bob.reload).to be_status_declined
      expect(bob.notifications.last.kind).to eq "open_game_closed"
    end

    it "calls off challenges still in play and tells the other side" do
      sent     = create(:challenge, challenger: leaver, opponent: bob, sport: sport)
      accepted = create(:challenge, challenger: carol, opponent: leaver, sport: sport, status: :accepted)

      leave!

      expect(sent.reload).to be_status_cancelled
      expect(accepted.reload).to be_status_cancelled
      expect(bob.notifications.last.kind).to eq "challenge_cancelled"
      expect(carol.notifications.last.data["actor_full_name"]).to eq "Ерлан Касымов"
    end

    it "puts a posting they had taken back on the feed" do
      game = create(:open_game, user: bob, sport: sport, status: :filled)
      create(:challenge, challenger: leaver, opponent: bob, sport: sport, open_game: game, status: :accepted)

      leave!

      expect(game.reload).to be_status_open
    end

    it "does not touch a challenge that already ended in a match" do
      played = create(:challenge, challenger: leaver, opponent: bob, sport: sport, status: :played)

      leave!

      expect(played.reload).to be_status_played
    end
  end

  describe "suspension" do
    it "ends the session and answers a new sign-in with the reason, not a token" do
      headers = auth_headers_for(leaver)
      leaver.suspend!("spam")

      get "/me", headers: headers, as: :json
      expect(response).to have_http_status(:unauthorized)

      telegram_sign_in({ "id" => leaver.telegram_id })
      expect(response).to have_http_status(:forbidden)
      expect(response.headers["Authorization"]).to be_nil
      expect(json["error"]).to include("заблокирован")
    end

    it "tells the bot, which only the holder of that Telegram can read" do
      leaver.update!(telegram_id: next_telegram_id)
      leaver.suspend!("spam")
      token = SecureRandom.alphanumeric(32)
      post "/auth/telegram", params: { token: token, secret: "s" * 43, accept_terms: true }, as: :json

      outcome = TelegramLogin.find_by!(token: token).confirm_with!("id" => leaver.telegram_id)
      expect(outcome).to eq :suspended

      # Somebody holding the link but not the secret learns nothing.
      post "/auth/telegram/poll", params: { token: token, secret: "x" * 43 }, as: :json
      expect(response).to have_http_status(:gone)
      expect(json).to eq("status" => "expired")
    end

    it "takes the player out of the list and out of reach" do
      leaver.rating_for(sport)
      headers = auth_headers_for(bob)
      get "/players", headers: headers, as: :json
      expect(json["players"].map { |p| p["user"]["id"] }).to include(leaver.id)

      leaver.suspend!("spam")

      get "/players", headers: headers, as: :json
      expect(json["players"].map { |p| p["user"]["id"] }).not_to include(leaver.id)

      get "/players/#{leaver.id}", headers: headers, as: :json
      expect(response).to have_http_status(:not_found)

      post "/challenges", params: { challenge: { opponent_id: leaver.id, sport_id: sport.id } },
                          headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)

      post "/conversations/with/#{leaver.id}", headers: headers, as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "closes a conversation that was already open" do
      convo = Conversation.between(bob, leaver)
      convo.update!(requester_id: bob.id, status: :accepted)
      headers = auth_headers_for(bob)
      send_hello = -> {
        post "/conversations/#{convo.id}/messages", params: { message: { body: "привет" } },
                                                    headers: headers, as: :json
      }

      send_hello.call
      expect(response).to have_http_status(:created)

      leaver.suspend!("spam")
      send_hello.call
      expect(response).to have_http_status(:forbidden)
    end

    it "calls off what they were in the middle of" do
      sent = create(:challenge, challenger: leaver, opponent: bob, sport: sport)
      leaver.suspend!("spam")

      expect(sent.reload).to be_status_cancelled
    end

    it "lets them back in when lifted" do
      leaver.suspend!("spam")
      leaver.unsuspend!

      leaver.update!(telegram_id: next_telegram_id)
      telegram_sign_in({ "id" => leaver.telegram_id })
      expect(response).to have_http_status(:ok)
      expect(json["user"]["id"]).to eq leaver.id
    end
  end
end
