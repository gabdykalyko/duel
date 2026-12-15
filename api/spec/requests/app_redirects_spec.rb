require "rails_helper"

# Every screen of the app's old web build (/app/..., ADR 0001) answers with a
# 301 to the same page of the site (ADR 0002), the query kept. One example
# per row of AppRedirectsController::TABLE, written out rather than read from
# it, so a wrong row fails here.
RSpec.describe "The app's old web addresses", type: :request do
  {
    "/app" => "/rating",
    "/app/" => "/rating",
    "/app/index.html" => "/rating",
    "/app/new" => "/rating",
    "/app/rating" => "/rating/how",
    "/app/league" => "/league",
    "/app/games" => "/games",
    "/app/games/new" => "/games/new",
    "/app/challenges" => "/challenges",
    "/app/chat" => "/chat",
    "/app/chat/3" => "/chat/3",
    "/app/arenas/4" => "/arenas/4",
    "/app/players/12" => "/players/12",
    "/app/players/12/" => "/players/12",
    "/app/i/Ab3dEf" => "/i/Ab3dEf",
    "/app/notifications" => "/notifications",
    "/app/me" => "/me",
    "/app/faq" => "/faq",
    "/app/whats-new" => "/whats-new",
    "/app/onboarding" => "/onboarding",
    "/app/login" => "/login",
    "/app/legal/terms" => "/terms",
    "/app/legal/privacy" => "/privacy",
    "/app/players/12?lng=kk" => "/players/12?lng=kk",
    "/app/games?city=Astana&level=3.5" => "/games?city=Astana&level=3.5",
    "/app/something/else" => "/rating"
  }.each do |from, to|
    it "sends #{from} to #{to}" do
      get from, headers: SiteHelpers::HTML
      expect(response).to have_http_status(:moved_permanently)
      expect(URI(response.location).request_uri).to eq(to)
    end
  end

  it "redirects without an Accept header too (a link pasted into anything)" do
    get "/app/players/12"
    expect(response).to redirect_to("/players/12")
  end

  it "has a row for every screen the app has" do
    screens = Dir[Rails.root.join("../mobile/app/**/*.tsx")].map { |f| f.delete_prefix(Rails.root.join("../mobile/app/").to_s) }
    expect(screens).to include("me.tsx")
    routes = screens.reject { |f| File.basename(f).start_with?("_", "+") }
                    .map { |f| f.delete_suffix(".tsx").gsub(%r{\([a-z]+\)/}, "").gsub(/\[(\w+)\]/, ':\1').delete_suffix("index").delete_suffix("/") }
                    .map { |r| r == "legal/:id" ? %w[legal/terms legal/privacy] : r }.flatten.uniq
    expect(routes - AppRedirectsController::TABLE.keys).to be_empty
  end

  describe "the old web client's addresses (web/, until December 2026)" do
    {
      "/leaderboard" => "/rating", "/leaderboard?city=Almaty" => "/rating?city=Almaty",
      "/welcome" => "/onboarding", "/signup" => "/login", "/about" => "/", "/rules" => "/"
    }.each do |from, to|
      it "sends #{from} to #{to}" do
        get from, headers: SiteHelpers::HTML
        expect(response).to have_http_status(:moved_permanently)
        expect(URI(response.location).request_uri).to eq(to)
      end
    end

    it "leaves the same path through /api to the API" do
      get "/api/leaderboard", headers: { "Accept" => "application/json" }
      expect(response).to have_http_status(:not_found)
    end
  end
end
