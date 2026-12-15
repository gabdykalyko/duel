# See CreateRecapShares. Like MatchShare, the token is the only way in.
class RecapShare < ApplicationRecord
  belongs_to :user
  # Set when the link is to a league season's numbers rather than a year's.
  belongs_to :league_season, class_name: "League::Season", optional: true

  has_secure_token :token, length: 24

  # The card for a player's year (GET /me/recap's numbers as a link), made
  # once and the same link after; nil for a year without a match to show.
  def self.year_card_for(user, year)
    share = find_or_create_by!(user: user, year: year, league_season_id: nil)
    card = YearCard.new(share)
    card.recap[:matches].zero? ? nil : card
  rescue ActiveRecord::RecordNotUnique
    retry
  end

  def visible? = !user.gone?

  def url
    base = ENV.fetch("PUBLIC_SHARE_URL") { "http://#{ENV.fetch('APP_HOST', 'localhost:3030')}" }
    "#{base.chomp('/')}/s/y/#{token}"
  end
end
