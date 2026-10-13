# A link a player made to their year in numbers, for WhatsApp and Telegram.
class CreateRecapShares < ActiveRecord::Migration[8.1]
  def change
    create_table :recap_shares do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :year, null: false
      t.string :token, null: false
      t.timestamps
    end
    add_index :recap_shares, :token, unique: true
    add_index :recap_shares, [ :user_id, :year ], unique: true
  end
end
