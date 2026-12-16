# The cookie half of "sign out everywhere" (User#revoke_sessions!); the JWT half
# is JwtDenylist.jwt_revoked?. A cookie session records when it signed in
# (TelegramLoginsController#signed_in); one that began before the owner's
# sessions_revoked_at — or carries no time, from before this check — resolves
# to nobody, so the site sends it to the sign-in page and the API answers 401.
Warden::Manager.after_set_user only: :fetch, scope: :user do |user, warden, _options|
  next unless user.respond_to?(:sessions_revoked_since?) && user.sessions_revoked_at

  signed_in_at = warden.session(:user)["signed_in_at"]
  warden.logout(:user) if user.sessions_revoked_since?(signed_in_at)
end
