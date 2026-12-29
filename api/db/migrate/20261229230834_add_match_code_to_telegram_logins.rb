# Whether this sign-in asks for the two-digit code its screen shows
# (TelegramLogin#code). False for clients that show none: the phone app.
class AddMatchCodeToTelegramLogins < ActiveRecord::Migration[8.1]
  def change
    add_column :telegram_logins, :match_code, :boolean, default: false, null: false
  end
end
