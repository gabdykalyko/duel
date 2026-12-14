# Serves the built web client from the API's own public/ folder, so one
# container answers https://duel.hokage.dev for both (docs/decisions.md,
# "One image for the API and the web client").
#
# The split is the one the Vite dev server already makes (web/vite.config.ts):
#
# - /api/... is the API with the prefix taken off, exactly as Vite's proxy
#   rewrites it. The web client's baseURL is "/api", and the phone app's
#   EXPO_PUBLIC_API_BASE ends in "/api".
# - /up, /cable, /avo, /avo-assets, /s/..., /rails/... (Active Storage) and
#   /assets/... stay where they are: health check, WebSocket, admin and the
#   files Avo serves itself, shared-link pages that WhatsApp and Telegram
#   unfurl, photos, and digested files.
# - Any other GET is a route of the single-page app (/players/12, /chat) and
#   gets index.html, unless it names a file that exists in public/.
#
# Only installed when public/index.html exists (config/application.rb), which
# is true in the Docker image and nowhere else: development and tests keep the
# API at the root, as they always had it.
class WebClient
  PREFIX = "/api".freeze
  SERVER_PATHS = %r{\A/(?:up|cable|avo|avo-assets|s|rails|assets)(?:/|\z)}

  def initialize(app, root:)
    @app = app
    @root = root.to_s
    @index = File.join(@root, "index.html")
  end

  def call(env)
    path = env["PATH_INFO"].to_s

    if path == PREFIX || path.start_with?("#{PREFIX}/")
      env["PATH_INFO"] = path.delete_prefix(PREFIX).presence || "/"
      return @app.call(env)
    end

    return index if spa_route?(env, path)

    @app.call(env)
  end

  private

  def spa_route?(env, path)
    return false unless %w[GET HEAD].include?(env["REQUEST_METHOD"])
    return false if path.match?(SERVER_PATHS)

    path == "/" || path == "/index.html" || !public_file?(path)
  end

  # A file the static server will answer: favicon.svg, robots.txt.
  def public_file?(path)
    return false if path.include?("..")

    File.file?(File.join(@root, path))
  end

  # Never cached: every deploy changes which digested bundles it points at,
  # and a cached index.html keeps a browser on the old ones.
  def index
    body = File.binread(@index)
    headers = {
      "content-type" => "text/html; charset=utf-8",
      "content-length" => body.bytesize.to_s,
      "cache-control" => "no-cache"
    }
    [ 200, headers, [ body ] ]
  end
end
