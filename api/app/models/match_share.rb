# See CreateMatchShares. The token is the only way to the card, as the invite
# token is the only way to a player's public card.
class MatchShare < ApplicationRecord
  belongs_to :match
  belongs_to :user

  has_secure_token :token, length: 24

  # Only a confirmed result, and only while both of its players can still be
  # shown — a voided match or a suspended sharer takes the card down.
  def visible?
    match.status_confirmed? && !user.gone?
  end

  def url
    base = ENV.fetch("PUBLIC_SHARE_URL") { "http://#{ENV.fetch('APP_HOST', 'localhost:3030')}" }
    "#{base.chomp('/')}/s/#{token}"
  end

  # The sharer's side of the match.
  def slot
    match.player1_id == user_id ? :player1 : :player2
  end
end
