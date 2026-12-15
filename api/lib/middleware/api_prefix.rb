# The API under /api, in every environment (docs/decisions.md, "One image for
# the API and the web client, the API under /api"): /api/... is the API with
# the prefix taken off. The phone app's EXPO_PUBLIC_API_URL ends in "/api", and
# the site's own scripts call "/api/auth/..." on the same origin.
#
# A request that came this way is marked (ENV_KEY), so a page of the site on
# the same path (/players/12, /i/:token) never answers it: the site and the
# API share paths, and the prefix is what tells them apart
# (Constraints::PageRequest, Constraints::SitePage). In development and in
# tests the API also answers at the root, where the Accept header decides.
class ApiPrefix
  PREFIX = "/api".freeze
  ENV_KEY = "duel.api".freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    path = env["PATH_INFO"].to_s
    if path == PREFIX || path.start_with?("#{PREFIX}/")
      env["PATH_INFO"] = path.delete_prefix(PREFIX).presence || "/"
      env[ENV_KEY] = true
    end
    @app.call(env)
  end
end
