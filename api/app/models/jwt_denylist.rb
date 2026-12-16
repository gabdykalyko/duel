class JwtDenylist < ApplicationRecord
  include Devise::JWT::RevocationStrategies::Denylist

  # A token signed out on its own (DELETE /logout), or issued before its
  # owner signed out everywhere (User#revoke_sessions!).
  def self.jwt_revoked?(payload, user)
    exists?(jti: payload["jti"]) || !!user&.sessions_revoked_since?(payload["iat"])
  end
end
