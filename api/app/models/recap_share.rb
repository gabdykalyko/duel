# See CreateRecapShares. Like MatchShare, the token is the only way in.
class RecapShare < ApplicationRecord
  belongs_to :user

  has_secure_token :token, length: 24

  def visible? = !user.gone?

  def url
    base = ENV.fetch("PUBLIC_SHARE_URL") { "http://#{ENV.fetch('APP_HOST', 'localhost:3030')}" }
    "#{base.chomp('/')}/s/y/#{token}"
  end
end
