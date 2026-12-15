# What is left of serving the app's web build from the same container as the
# site and the API (docs/decisions.md, "The app's web build under /app") until
# ADR 0002's last step removes it. /api/... is ApiPrefix's, ahead of this.
#
# - /app/... is no longer the web build's page: every address there is a
#   permanent redirect to the same page of the site (AppRedirectsController's
#   table; the routes answer the same where this is not installed). Here so
#   that the static server never hands out public/app/index.html for /app/;
#   the build's own files (_expo/static/...) still go to it.
# - The old web client's addresses (/leaderboard, /signup, /welcome) redirect
#   to the same screen on the site, so links people kept still work.
#   /about and /rules are on the landing now.
# - Everything else is Rails: the public pages (/, /kk, /i/..., /terms,
#   /privacy, /s/...), /up, /cable, /avo, /rails/... and /assets/....
#
# Only installed when the image put the web build in public/app
# (config/application.rb): development and tests have no web build.
class WebClient
  # The old single-page app's routes (web/src/App.tsx until December 2026),
  # mapped to where that screen is now: a page of the site once it has one
  # (ADR 0002). A path the site answers itself (/login, /faq, /whats-new,
  # /onboarding, /rating, /league, /players/12, /games, /challenges, /arenas,
  # /chat, /notifications, /me) is not here. A path not here is not an old
  # address. (The old /rating was how the rating works; the site's /rating is
  # the table, which links to it.)
  LEGACY = { "leaderboard" => "/rating", "signup" => "/login", "welcome" => "/onboarding" }.freeze
  LEGACY_PATH = %r{\A/(#{LEGACY.keys.map { |key| Regexp.escape(key) }.join('|')})(/[^/]+)?/?\z}
  ON_THE_LANDING = %w[/about /rules].freeze

  def self.installable?(root)
    File.file?(File.join(root, "app", "index.html"))
  end

  def initialize(app, root:)
    @app = app
    @root = root.to_s
  end

  def call(env)
    path = env["PATH_INFO"].to_s

    if page_request?(env) && !env[ApiPrefix::ENV_KEY]
      if app_page?(path)
        return redirect(AppRedirectsController.target(path.delete_prefix("/app").delete_prefix("/")), env["QUERY_STRING"])
      end

      target = legacy_target(path)
      return redirect(target, env["QUERY_STRING"]) if target
    end

    @app.call(env)
  end

  private

  def page_request?(env)
    %w[GET HEAD].include?(env["REQUEST_METHOD"])
  end

  # Under /app and not one of the build's files (index.html is the page).
  def app_page?(path)
    return false unless path == "/app" || path.start_with?("/app/")
    return true if path.end_with?("/", "/index.html") || path.include?("..")

    !File.file?(File.join(@root, path))
  end

  def legacy_target(path)
    return "/" if ON_THE_LANDING.include?(path)

    match = LEGACY_PATH.match(path) or return nil
    target = LEGACY.fetch(match[1])
    match[2] ? "#{target.chomp('/')}#{match[2]}" : target
  end

  def redirect(target, query)
    location = query.to_s.empty? ? target : "#{target}?#{query}"
    [ 301, { "location" => location, "content-type" => "text/plain", "content-length" => "0" }, [] ]
  end
end
