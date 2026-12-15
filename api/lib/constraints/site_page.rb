# Tells a page of the signed-in site apart from an API call on the same path
# (/players/12, /challenges, /faq: ADR 0002 keeps the site's addresses short,
# and the API was there first). A page is what a browser asks for, and every
# browser leads its Accept header with text/html when it navigates or sends a
# form; Turbo leads with its stream type. The clients ask for JSON, and a call
# through /api (ApiPrefix) is never a page.
#
# The raw header, not Rails' sorted list: Rails' own test requests send
# "text/xml,application/xml,application/xhtml+xml,text/html;q=0.9,…", which it
# sorts to text/html first, and that is an API call in every spec. Stricter
# than PageRequest, which gives a messenger's preview (*/*) the public page: a
# signed-in page has nothing to preview.
module Constraints
  class SitePage
    PAGE_TYPES = %w[text/html text/vnd.turbo-stream.html].freeze

    def self.matches?(request)
      return false if request.env[ApiPrefix::ENV_KEY]

      leading = request.headers["Accept"].to_s.split(",", 2).first.to_s.split(";", 2).first.to_s.strip.downcase
      PAGE_TYPES.include?(leading)
    end
  end
end
