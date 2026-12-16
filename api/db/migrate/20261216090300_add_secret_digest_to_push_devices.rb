# A push token moved to whoever registered it last, so anybody holding
# another person's Expo push token could take their notifications. The server
# now hands each phone a secret with its first registration (only its digest is
# kept); moving the token to another account takes that secret, which only the
# phone has. Rows from before have none and move as before, once. Nullable.
class AddSecretDigestToPushDevices < ActiveRecord::Migration[8.1]
  def change
    add_column :push_devices, :secret_digest, :string
  end
end
