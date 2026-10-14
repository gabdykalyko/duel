# See CreateRecapShares. Like MatchShare, the token is the only way in.
class RecapShare < ApplicationRecord
  belongs_to :user
  # Set when the link is to a league season's numbers rather than a year's.
  belongs_to :league_season, class_name: "League::Season", optional: true

  has_secure_token :token, length: 24

  def visible? = !user.gone?

  def url
    base = ENV.fetch("PUBLIC_SHARE_URL") { "http://#{ENV.fetch('APP_HOST', 'localhost:3030')}" }
    "#{base.chomp('/')}/s/y/#{token}"
  end
end
