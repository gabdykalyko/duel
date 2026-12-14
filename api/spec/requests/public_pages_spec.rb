require "rails_helper"

# The public pages Rails renders: the landing, a player's card by link, the
# documents. Russian at the bare path, Kazakh under /kk; an action opens the
# app under /app. docs/decisions.md, "Public pages are Rails, the product is
# the app".
RSpec.describe "Public pages", type: :request do
  def page(path, headers: {})
    get path, headers: { "Accept" => "text/html" }.merge(headers)
  end

  describe "the landing" do
    it "is Russian at / and points at the app" do
      page "/"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq "text/html"
      expect(response.body).to include('<html lang="ru">', "Найдите соперника по силам", 'href="/app"')
      expect(response.body).to include('hreflang="kk" href="http://www.example.com/kk"')
    end

    it "is Kazakh under /kk, and its links stay Kazakh" do
      page "/kk"

      expect(response.body).to include('<html lang="kk">', "Күшіңізге сай қарсылас табыңыз", 'href="/kk/terms"')
      expect(response.body).to include('href="/app?lng=kk"') # the app starts in Kazakh too
    end

    it "stays out of search unless the owner opens it up" do
      page "/"
      expect(response.headers["X-Robots-Tag"]).to eq "noindex, nofollow"
      expect(response.body).to include('name="robots" content="noindex, nofollow"')

      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("SEO_INDEXING").and_return("on")
      page "/"
      expect(response.headers["X-Robots-Tag"]).to be_nil
      expect(response.body).not_to include('name="robots"')
    end

    it "answers a messenger's preview, which asks for anything" do
      get "/", headers: { "Accept" => "*/*" }

      expect(response.body).to include('property="og:title"', 'property="og:image"')
    end
  end

  describe "a player's card, /i/:token" do
    let(:sport) { Sport.find_by(slug: "tennis") || create(:sport, slug: "tennis") }
    let(:player) do
      create(:user, first_name: "Алия", last_name: "Серикова", phone: "+77015550011", city: "Almaty",
                    show_full_name: false)
    end

    it "shows what the leaderboard would, and a button that opens the app on them" do
      player.ratings.find_by(sport: sport)&.update!(matches_played: 7, mu: 1700)
      page "/i/#{player.invite_token}"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Алия С.", "Матчей: 7", %(href="/app/players/#{player.id}"))
      expect(response.body).not_to include("Серикова", "+77015550011")
    end

    it "is never indexed, whatever the switch says" do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("SEO_INDEXING").and_return("on")
      page "/i/#{player.invite_token}"

      expect(response.headers["X-Robots-Tag"]).to eq "noindex, nofollow"
    end

    it "is Kazakh under /kk" do
      page "/kk/i/#{player.invite_token}"

      expect(response.body).to include('<html lang="kk">', "Ойынға шақыру")
    end

    it "says the link is dead for a gone player, without saying who it was" do
      token = player.invite_token
      player.suspend!("spam")
      page "/i/#{token}"

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("Ссылка больше не действует")
      expect(response.body).not_to include("Алия")
    end

    it "still answers the clients' JSON on the same path" do
      get "/i/#{player.invite_token}", as: :json

      expect(response.media_type).to eq "application/json"
      expect(JSON.parse(response.body).dig("player", "user", "full_name")).to eq "Алия С."
    end

    it "never answers a call that came through /api with the page" do
      get "/i/#{player.invite_token}", headers: { "Accept" => "text/html" }, env: { WebClient::API_ENV_KEY => true }

      expect(response.media_type).to eq "application/json"
    end
  end

  describe "the documents" do
    it "serves the terms and the privacy policy in both languages" do
      page "/terms"
      expect(response.body).to include(Legal.document("terms", :ru)[:title])

      page "/kk/privacy"
      expect(response.body).to include(Legal.document("privacy", :kk)[:title], '<html lang="kk">')
    end
  end
end
