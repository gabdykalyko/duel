require "rails_helper"

# The site after sign-in (ADR 0002): signing in with the cookie, the gates
# (terms, onboarding), the layout, and the paths it shares with the API.
RSpec.describe "The site's shell", type: :request do
  let(:player) { create(:user, onboarded_at: 1.day.ago) }

  describe "signing in" do
    it "shows the sign-in page in Russian and in Kazakh, closed to search" do
      open_page "/login"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('<html lang="ru">', "Войти через Telegram", 'data-controller="telegram-login"')
      expect(response.body).to include('data-telegram-login-api-value="/api"')
      expect(response.headers["X-Robots-Tag"]).to eq("noindex, nofollow")

      open_page "/kk/login"
      expect(response.body).to include('<html lang="kk">', "Telegram арқылы кіру")
    end

    it "sends a signed-out visitor to sign in, remembering where they were going" do
      open_page "/faq"
      expect(response).to redirect_to("/login?next=%2Ffaq")
    end

    it "keeps a Kazakh visitor in Kazakh on the way to sign in (a public page's link, an old /app address)" do
      open_page "/players/12", params: { locale: "kk" }
      expect(response).to redirect_to("/kk/login?next=%2Fplayers%2F12%3Flocale%3Dkk")
      open_page "/players/12", params: { lng: "kk" }
      expect(response).to redirect_to("/kk/login?next=%2Fplayers%2F12%3Flng%3Dkk")
    end

    it "keeps only a path on this site as where to go next" do
      sign_in_on_site(player)
      open_page "/login", params: { next: "//evil.example/x" }
      expect(response).to redirect_to(SiteNav.home)
      open_page "/login", params: { next: "/whats-new" }
      expect(response).to redirect_to("/whats-new")
    end

    it "signs in with the session cookie and shows the menu" do
      sign_in_on_site(player)
      open_page "/faq"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Вопросы и ответы", "Рейтинг", "Кто свободен", "Игры", "Чаты", 'id="play-sheet" popover')
      expect(response.body).to include(Faq.for(:ru).first[:question])
    end

    it "signs out and lands on the landing" do
      sign_in_on_site(player)
      delete "/logout", headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/")
      open_page "/faq"
      expect(response).to redirect_to(%r{/login})
    end

    it "never takes a Bearer token as a site session" do
      headers = auth_headers_for(player)
      get "/faq", headers: headers.merge(SiteHelpers::HTML)
      expect(response).to redirect_to(%r{/login})
    end
  end

  describe "the paths the site shares with the API" do
    it "answers a client's JSON call and anything through /api with JSON" do
      get "/faq", headers: { "Accept" => "application/json" }
      expect(response.media_type).to eq("application/json")
      get "/api/faq", headers: SiteHelpers::HTML
      expect(response.media_type).to eq("application/json")
      delete "/logout", headers: auth_headers_for(player)
      expect(response.media_type).to eq("application/json")
    end
  end

  describe "the gates" do
    it "asks for the new terms first, then goes on" do
      sign_in_on_site(player)
      player.update!(terms_version: "old")
      open_page "/whats-new"
      expect(response).to redirect_to("/terms/accept?next=%2Fwhats-new")
      open_page "/terms/accept", params: { next: "/whats-new" }
      expect(response.body).to include("Мы обновили условия")

      patch "/terms/accept", params: { version: "stale", next: "/whats-new" }, headers: SiteHelpers::TURBO
      expect(response).to have_http_status(:unprocessable_entity)
      patch "/terms/accept", params: { version: Legal::VERSION, next: "/whats-new" }, headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/whats-new")
      expect(player.reload.terms_version).to eq(Legal::VERSION)
    end

    it "sends a player with no starting level to the onboarding" do
      player.update!(onboarded_at: nil)
      sign_in_on_site(player)
      open_page "/faq"
      expect(response).to redirect_to("/onboarding")
    end
  end

  describe "the onboarding" do
    let(:player) { create(:user, onboarded_at: nil) }

    before do
      create(:sport, slug: "tennis") unless Sport.exists?(slug: "tennis")
      sign_in_on_site(player)
    end

    it "asks for the name and the city when Telegram left them out" do
      player.update_columns(city: nil)
      open_page "/onboarding"
      expect(response.body).to include("Как вас зовут?")
      patch "/onboarding/profile", params: { user: { first_name: "", city: "Алматы" } }, headers: SiteHelpers::TURBO
      expect(response).to have_http_status(:unprocessable_entity)
      patch "/onboarding/profile", params: { user: { first_name: "Айгуль", last_name: "С", city: "Алматы" } }, headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/onboarding")
      expect(player.reload.city).to eq("Алматы")
      open_page "/onboarding"
      expect(response.body).to include("NTRP 3.5")
    end

    it "takes a named NTRP level, as PATCH /me/level does" do
      post "/onboarding/level", params: { level: "3.5" }, headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/onboarding/done")
      expect(player.reload.onboarded_at).to be_present
      expect(player.ratings.first.self_declared_level).to eq("3.5")
    end

    it "turns three answers into a level" do
      open_page "/onboarding/questions"
      expect(response.body).to include("Против типичного игрока")
      post "/onboarding/questions", params: { answers: { versus_club_player: "even" } }, headers: SiteHelpers::TURBO
      expect(response).to have_http_status(:unprocessable_entity)
      post "/onboarding/questions", params: { answers: { versus_club_player: "even", tournaments: "tried", serve: "half" } },
                                    headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/onboarding/done")
      expect(player.reload.ratings.first.self_declared_level).to be_present
    end

    it "lets the player skip" do
      post "/onboarding/skip", headers: SiteHelpers::TURBO
      expect(response).to redirect_to("/onboarding/done")
      expect(player.reload.onboarded_at).to be_present
    end
  end

  it "shows what's new in the player's language" do
    player.update!(locale: "kk")
    sign_in_on_site(player)
    open_page "/whats-new"
    expect(response.body).to include('<html lang="kk">', Changelog.for(:kk).first[:title])
  end
end
