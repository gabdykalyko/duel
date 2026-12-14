# Tells a public page apart from an API call on the same path. In production
# every API call comes through /api (WebClient marks it); in development and
# in tests the API is at the root, so the Accept header decides: the clients'
# axios asks for application/json first, a browser for text/html, and a
# messenger's link preview for anything (*/*).
module Constraints
  class PageRequest
    def self.matches?(request)
      return false if request.env[WebClient::API_ENV_KEY]

      first = request.accepts.first
      first.nil? || !first.json?
    end
  end
end
