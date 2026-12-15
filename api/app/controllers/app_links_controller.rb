# The two files that let a link to the site open the installed app instead of
# the browser: Apple's app site association and Android's asset links. Both
# come from the environment, because the team id and the signing certificate
# exist only once the store accounts do; without them the files 404 and links
# simply open the site. The same shape as dentistry's.
#
# Claimed: the site's pages the app has a screen for (ADR 0002; the app
# opens /players/12 as its own players/[id], mobile/app/+native-intent.tsx
# translates the few that differ), the old web build's /app/... and a
# player's card (/i/...). Not the landing, the documents, signing in or the
# shared cards: a link the app has no screen for stays in the browser.
# mobile/app.json's Android intentFilters claim the same (spec/requests/app_links_spec.rb).
class AppLinksController < ActionController::Base # rubocop:disable Rails/ApplicationController
  BUNDLE_ID = "kz.duel.app".freeze
  SITE_PAGES = %w[rating ladders league games challenges chat arenas players notifications me faq whats-new].freeze
  PATHS = (%w[/app /app/* /i/* /kk/i/*] + SITE_PAGES.flat_map { |page| [ "/#{page}", "/#{page}/*" ] }).freeze

  def apple
    team_id = ENV["APPLE_TEAM_ID"].presence
    return head :not_found unless team_id

    render json: {
      applinks: {
        details: [ { appIDs: [ "#{team_id}.#{BUNDLE_ID}" ], components: PATHS.map { |path| { "/": path } } } ]
      }
    }
  end

  def android
    fingerprints = ENV.fetch("ANDROID_CERT_SHA256", "").split(",").map(&:strip).compact_blank
    return head :not_found if fingerprints.empty?

    render json: [ {
      relation: [ "delegate_permission/common.handle_all_urls" ],
      target: { namespace: "android_app", package_name: BUNDLE_ID, sha256_cert_fingerprints: fingerprints }
    } ]
  end
end
