# A link one player made to show a result: WhatsApp and Telegram unfurl it
# into a card. One per player per match, because the card carries the sharer's
# own rating change and nobody else's.
class CreateMatchShares < ActiveRecord::Migration[8.1]
  def change
    create_table :match_shares do |t|
      t.references :match, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :token, null: false
      t.timestamps
    end
    add_index :match_shares, :token, unique: true
    add_index :match_shares, [ :match_id, :user_id ], unique: true
  end
end
