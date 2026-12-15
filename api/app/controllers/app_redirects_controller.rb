# /app/... was the Expo app's web build (ADR 0001). ADR 0002 moved each of
# its screens to a page of the site, so an old address answers with a
# permanent redirect to the same screen, the query kept (?lng=kk too: the
# site reads it). One table, a spec per row (spec/requests/app_redirects_spec.rb);
# a path not in it goes to the rating, the site's home, as the app's own
# "not found" did.
class AppRedirectsController < ActionController::Base # rubocop:disable Rails/ApplicationController
  # The app's route (mobile/app/, without its (tabs) and (auth) groups) =>
  # the site's page; :id and :token carry over.
  TABLE = {
    "" => "/rating",
    "new" => "/rating", # the tab bar's «+ Вызов», a sheet over the rating
    "rating" => "/rating/how", # the app's "how the rating works"
    "league" => "/league",
    "games" => "/games",
    "games/new" => "/games/new",
    "challenges" => "/challenges",
    "chat" => "/chat",
    "chat/:id" => "/chat/:id",
    "arenas/:id" => "/arenas/:id",
    "players/:id" => "/players/:id",
    "i/:token" => "/i/:token",
    "notifications" => "/notifications",
    "me" => "/me",
    "faq" => "/faq",
    "whats-new" => "/whats-new",
    "onboarding" => "/onboarding",
    "login" => "/login",
    "legal/terms" => "/terms",
    "legal/privacy" => "/privacy"
  }.freeze

  ROUTES = TABLE.map do |from, to|
    pattern = Regexp.new("\\A#{from.gsub(/:(\w+)/) { "(?<#{Regexp.last_match(1)}>[^/]+)" }}\\z")
    [ pattern, to ]
  end.freeze

  def show
    redirect_to self.class.target(params[:rest], request.query_string), status: :moved_permanently
  end

  # "players/12" (what follows /app/) => "/players/12", the query appended.
  def self.target(rest, query = "")
    path = site_path(rest.to_s.delete_suffix("index.html").delete_suffix("/"))
    query.present? ? "#{path}?#{query}" : path
  end

  def self.site_path(rest)
    ROUTES.each do |pattern, to|
      match = pattern.match(rest) or next
      return to.gsub(/:(\w+)/) { ERB::Util.url_encode(match[Regexp.last_match(1)]) }
    end
    SiteNav.home
  end
end
