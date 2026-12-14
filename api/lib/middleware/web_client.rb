# Serves the app's web build and the API from one container, so one origin
# answers https://duel.hokage.dev for all of it (docs/decisions.md, "One image
# for the API and the web client" and "The app's web build under /app").
#
# - /api/... is the API with the prefix taken off. The web build's base is
#   "/api", and the phone app's EXPO_PUBLIC_API_URL ends in "/api". A request
#   that came this way is marked (API_ENV_KEY), so a public page on the same
#   path (/i/:token) never answers it.
# - /app/... is the web build of the Expo app (public/app, `web.output:
#   "single"`, `experiments.baseUrl: "/app"`). A file that exists there
#   (_expo/static/..., assets/...) goes to the static server with its long
#   cache; any other GET is a route of the app (/app/players/12) and gets
#   public/app/index.html with no-cache.
# - The old web client's addresses (/leaderboard, /players/12, /chat/3, …)
#   redirect to the same screen under /app, so links people kept still work.
#   /about and /rules are on the landing now.
# - Everything else is Rails: the public pages (/, /kk, /i/..., /terms,
#   /privacy, /s/...), /up, /cable, /avo, /rails/... and /assets/....
#
# Only installed when the image put the web build in public/app
# (config/application.rb): development and tests keep the API at the root.
class WebClient
  PREFIX = "/api".freeze
  APP_PREFIX = "/app".freeze
  API_ENV_KEY = "duel.api".freeze

  # The old single-page app's routes (web/src/App.tsx until December 2026),
  # mapped to the app's. A path not here is not an old address.
  LEGACY = {
    "leaderboard" => "", "login" => "/login", "signup" => "/login", "welcome" => "/onboarding",
    "rating" => "/rating", "faq" => "/faq", "whats-new" => "/whats-new", "me" => "/me",
    "games" => "/games", "league" => "/league", "challenges" => "/challenges", "chat" => "/chat",
    "players" => "/players", "arenas" => "/arenas"
  }.freeze
  LEGACY_PATH = %r{\A/(#{LEGACY.keys.map { |key| Regexp.escape(key) }.join('|')})(/[^/]+)?/?\z}
  ON_THE_LANDING = %w[/about /rules].freeze

  def self.installable?(root)
    File.file?(File.join(root, "app", "index.html"))
  end

  def initialize(app, root:)
    @app = app
    @root = root.to_s
    @app_index = File.join(@root, "app", "index.html")
  end

  def call(env)
    path = env["PATH_INFO"].to_s

    if under?(path, PREFIX)
      env["PATH_INFO"] = path.delete_prefix(PREFIX).presence || "/"
      env[API_ENV_KEY] = true
      return @app.call(env)
    end

    if page_request?(env)
      return index if app_route?(path)

      target = legacy_target(path)
      return redirect(target, env["QUERY_STRING"]) if target
    end

    @app.call(env)
  end

  private

  def under?(path, prefix)
    path == prefix || path.start_with?("#{prefix}/")
  end

  def page_request?(env)
    %w[GET HEAD].include?(env["REQUEST_METHOD"])
  end

  # /app, /app/ and /app/index.html are always the page itself: the static
  # server would hand index.html out with a year-long cache.
  def app_route?(path)
    return false unless under?(path, APP_PREFIX)

    rest = path.delete_prefix(APP_PREFIX)
    rest.empty? || rest == "/" || rest == "/index.html" || !public_file?(path)
  end

  def legacy_target(path)
    return "/" if ON_THE_LANDING.include?(path)

    match = LEGACY_PATH.match(path) or return nil
    target = "#{APP_PREFIX}#{LEGACY.fetch(match[1])}#{match[2]}"
    target == APP_PREFIX ? "#{APP_PREFIX}/" : target
  end

  # A file the static server will answer: app/_expo/static/js/web/entry-….js.
  def public_file?(path)
    return false if path.include?("..")

    File.file?(File.join(@root, path))
  end

  # Never cached: every deploy changes which digested bundles it points at,
  # and a cached index.html keeps a browser on the old ones.
  def index
    body = File.binread(@app_index)
    headers = {
      "content-type" => "text/html; charset=utf-8",
      "content-length" => body.bytesize.to_s,
      "cache-control" => "no-cache"
    }
    [ 200, headers, [ body ] ]
  end

  def redirect(target, query)
    location = query.to_s.empty? ? target : "#{target}?#{query}"
    [ 301, { "location" => location, "content-type" => "text/plain", "content-length" => "0" }, [] ]
  end
end
