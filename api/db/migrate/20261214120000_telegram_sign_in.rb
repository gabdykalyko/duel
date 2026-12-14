# Signing in moves from a phone number and a one-time code to the Telegram bot,
# the way dentistry and mybudget do it (docs/decisions.md, "One sign-in for
# every project: the Telegram bot"). An account is now a Telegram id; the phone
# stays on the row as an optional profile field, for the players who share it
# with opponents. The codes table goes: nothing sends codes any more.
class TelegramSignIn < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :telegram_id, :bigint
    add_column :users, :telegram_username, :string
    add_index :users, :telegram_id, unique: true, where: "telegram_id IS NOT NULL"

    # One row per "Войти через Telegram" press, on the site or in the app. The
    # client keeps a secret (its digest is here); the bot confirms the row.
    create_table :telegram_logins do |t|
      t.string :token, null: false
      t.string :poll_secret_digest, null: false
      t.string :status, null: false, default: "pending"
      t.references :user, foreign_key: { on_delete: :cascade }
      t.string :client_info
      t.string :locale, null: false, default: "ru"
      t.boolean :created_user, null: false, default: false
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :telegram_logins, :token, unique: true
    add_index :telegram_logins, :expires_at

    drop_table :phone_verifications do |t|
      t.integer :attempts, default: 0, null: false
      t.integer :channel, default: 0, null: false
      t.string :code_digest, null: false
      t.datetime :consumed_at
      t.datetime :expires_at, null: false
      t.string :phone, null: false
      t.string :request_ip
      t.timestamps
      t.index [ :expires_at ]
      t.index [ :phone, :created_at ]
    end
  end
end
