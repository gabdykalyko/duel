# Serves the built clients from the API's own public/ folder, so one container
# answers https://duel.hokage.dev for all of it (docs/decisions.md, "One image
# for the API and the web client" and "The app's web build under /app").
#
# - /api/... is the API with the prefix taken off, exactly as Vite's proxy
#   rewrites it. The web clients' base is "/api", and the phone app's
#   EXPO_PUBLIC_API_URL ends in "/api".
# - /app/... is the web build of the Expo app (public/app, `web.output:
#   "single"`, `experiments.baseUrl: "/app"`). A file that exists there
#   (_expo/static/..., assets/...) goes to the static server with its long
#   cache; any other GET is a route of the app (/app/players/12) and gets
#   public/app/index.html with no-cache.
# - /up, /cable, /avo, /avo-assets, /s/..., /rails/... (Active Storage) and
#   /assets/... stay where they are: health check, WebSocket, admin and the
#   files Avo serves itself, shared-link pages that WhatsApp and Telegram
#   unfurl, photos, and digested files.
# - The public pages are Rails' own: / (the landing), /kk, /i/:token, /terms,
#   /privacy (PublicController).
# - Any other GET is a route of the old single-page app in web/ (/players/12,
#   /chat) and gets public/index.html, unless it names a file that exists in
#   public/. Only while web/ is still built into the image.
#
# Only installed when the image put a client in public/ (config/application.rb):
# development and tests keep the API at the root, as they always had it.
class WebClient
  PREFIX = "/api".freeze
  APP_PREFIX = "/app".freeze
  # Set on a request that came in through /api, so a public page on the same
  # path (/i/:token) never answers an API call (Constraints::PageRequest).
  API_ENV_KEY = "duel.api".freeze
  # Rails answers these itself: the server's own paths and the public pages
  # (/, /kk, /i/..., /terms, /privacy, /s/...).
  SERVER_PATHS = %r{\A/(?:up|cable|avo|avo-assets|s|rails|assets|app|kk|i|terms|privacy)(?:/|\z)}

  def self.installable?(root)
    File.file?(File.join(root, "index.html")) || File.file?(File.join(root, "app", "index.html"))
  end

  def initialize(app, root:)
    @app = app
    @root = root.to_s
    @spa_index = File.join(@root, "index.html")
    @app_index = File.join(@root, "app", "index.html")
  end

  def call(env)
    path = env["PATH_INFO"].to_s

    if under?(path, PREFIX)
      env["PATH_INFO"] = path.delete_prefix(PREFIX).presence || "/"
      env[API_ENV_KEY] = true
      return @app.call(env)
    end

    return index(@app_index) if app_route?(env, path)
    return index(@spa_index) if spa_route?(env, path)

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
  def app_route?(env, path)
    return false unless page_request?(env) && under?(path, APP_PREFIX) && File.file?(@app_index)

    rest = path.delete_prefix(APP_PREFIX)
    rest.empty? || rest == "/" || rest == "/index.html" || !public_file?(path)
  end

  def spa_route?(env, path)
    return false unless page_request?(env) && File.file?(@spa_index)
    return false if path.match?(SERVER_PATHS)

    path != "/" && (path == "/index.html" || !public_file?(path))
  end

  # A file the static server will answer: favicon.svg, robots.txt,
  # app/_expo/static/js/web/entry-….js.
  def public_file?(path)
    return false if path.include?("..")

    File.file?(File.join(@root, path))
  end

  # Never cached: every deploy changes which digested bundles it points at,
  # and a cached index.html keeps a browser on the old ones.
  def index(file)
    body = File.binread(file)
    headers = {
      "content-type" => "text/html; charset=utf-8",
      "content-length" => body.bytesize.to_s,
      "cache-control" => "no-cache"
    }
    [ 200, headers, [ body ] ]
  end
end
