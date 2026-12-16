# "Sign out everywhere": every JWT issued and every cookie session started
# before this moment stops working (JwtDenylist.jwt_revoked?, the
# after_set_user hook in config/initializers/session_revocation.rb). Set from
# the bot's "it was not me" button after a sign-in, for a person who confirmed
# a link somebody sent them. Nullable, nothing to backfill.
class AddSessionsRevokedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :sessions_revoked_at, :datetime
  end
end
