require "rails_helper"

# A result shared to WhatsApp or Telegram: a link both unfurl into a picture.
RSpec.describe "Sharing a match", type: :request do
  let(:sport) { Sport.find_by!(slug: "tennis") }
  let(:alice) { create(:user, first_name: "Алия", last_name: "Серикова", phone: "+77011112233") }
  let(:bob)   { create(:user, first_name: "Бауыржан", last_name: "Ахметов") }
  let(:challenge) { create(:challenge, challenger: alice, opponent: bob, sport: sport, status: :played, location: "Gorky Park") }
  let(:game) do
    [ alice, bob ].each { |u| u.rating_for(sport).update!(matches_played: 10, rd: 80) }
    create(:match, :confirmed, challenge: challenge, sport: sport, player1: alice, player2: bob,
                               winner: alice, reporter: alice, score_data: { "sets" => [ [ 6, 3 ], [ 6, 4 ] ] })
      .tap { |m| RatingRecalculator.call(m) }.reload
  end

  def share(as:, m: game)
    post "/matches/#{m.id}/share", headers: auth_headers_for(as), as: :json
  end

  describe "making the link" do
    it "gives a player a link and a message ready to send, the same one each time" do
      share(as: alice)
      expect(response).to have_http_status(:ok)
      first = json["share"]
      expect(first["url"]).to match(%r{/s/[A-Za-z0-9]{24}\z})
      expect(first["message"]).to eq "Сыграли матч в Duel: Алия Серикова — Бауыржан Ахметов, 6:3, 6:4"

      share(as: alice)
      expect(json["share"]["url"]).to eq first["url"]

      share(as: bob)
      expect(json["share"]["url"]).not_to eq first["url"]
    end

    it "is refused for a result not yet confirmed, and to anyone not in the match" do
      reported = create(:match, sport: sport, player1: alice, player2: bob)
      share(as: alice, m: reported)
      expect(response).to have_http_status(:unprocessable_content)

      share(as: create(:user))
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the page and the picture" do
    let(:url) { share(as: alice) && URI(json["share"]["url"]).path }

    it "carries what WhatsApp and Telegram read, and nothing private" do
      get url

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq "text/html"
      expect(response.body).to include('property="og:image"', "#{url}/card.png", "Алия Серикова — Бауыржан Ахметов, 6:3, 6:4")
      expect(response.body).to include("/i/#{alice.invite_token}")
      expect(response.body).not_to include(alice.phone)
    end

    it "serves a 1200×630 PNG" do
      get "#{url}/card.png"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq "image/png"
      png = response.body.b
      expect(png[0, 8]).to eq "\x89PNG\r\n\x1A\n".b
      expect(png[16, 8].unpack("NN")).to eq [ 1200, 630 ]
    end

    it "goes away when the match is voided or the sharer is suspended, and for a made-up token" do
      path = url
      game.update!(status: :voided)
      get path
      expect(response).to have_http_status(:not_found)

      game.update!(status: :confirmed)
      alice.suspend!("test")
      get path
      expect(response).to have_http_status(:not_found)

      get "/s/#{'x' * 24}"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the card" do
    it "shows the sharer's own rating change and not the opponent's" do
      svg = MatchCard.new(MatchShare.create!(match: game, user: bob)).svg

      bob_after = format("%.2f", Ntrp.scale(game.rating_changes["player2"]["mu_after"]))
      alice_after = format("%.2f", Ntrp.scale(game.rating_changes["player1"]["mu_after"]))
      expect(svg).to include("Бауыржан Ахметов: рейтинг #{bob_after} (−")
      expect(svg).not_to include("рейтинг #{alice_after}")
    end

    it "names a player who hides their surname the way the app does" do
      alice.update!(show_full_name: false)
      svg = MatchCard.new(MatchShare.create!(match: game, user: bob)).svg

      expect(svg).to include("Алия С.")
      expect(svg).not_to include("Серикова")
    end

    it "is in the sharer's language" do
      bob.update!(locale: "kk")
      svg = MatchCard.new(MatchShare.create!(match: game, user: bob)).svg

      expect(svg).to include("ЖЕҢІС", "Қарсылас")
    end

    it "escapes what players typed" do
      alice.update!(first_name: "<script>")
      svg = MatchCard.new(MatchShare.create!(match: game, user: bob)).svg

      expect(svg).not_to include("<script>")
      expect(svg).to include("&lt;script&gt;")
    end
  end
end
