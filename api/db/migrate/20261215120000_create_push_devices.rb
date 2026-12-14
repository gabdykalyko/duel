# Phones that want push notifications: one row per Expo push token. A token
# moves with whoever signs in on that phone, and is deleted on sign-out or when
# Expo reports the app is gone (PushSender). A new table, no data to move.
class CreatePushDevices < ActiveRecord::Migration[8.1]
  def change
    create_table :push_devices do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token, null: false
      t.string :platform, null: false
      t.string :locale, null: false, default: "ru"
      t.datetime :last_seen_at, null: false
      t.timestamps
    end
    add_index :push_devices, :token, unique: true
  end
end
