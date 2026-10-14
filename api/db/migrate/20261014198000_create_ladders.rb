# A club ladder (ClubSpark / LTA): an ordered list of players where you
# challenge somebody a few places above you, and a win takes their place.
# A ladder challenge is an ordinary challenge carrying ladder_id, so arranging,
# reminders, recording and confirming are the loop that already exists.
#
# ladder_settled_at: when the ladder moved for that challenge — once, whichever
# way it ended (a confirmed win, or a walkover for a refusal or no answer).
class CreateLadders < ActiveRecord::Migration[8.1]
  def change
    create_table :ladders do |t|
      t.references :sport, null: false, foreign_key: true
      t.string :name, null: false
      t.string :city, null: false
      t.integer :reach, null: false, default: 3
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :ladders, [ :active, :city ]

    create_table :ladder_rungs do |t|
      t.references :ladder, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :position, null: false
      t.datetime :away_until
      t.timestamps
    end
    add_index :ladder_rungs, [ :ladder_id, :user_id ], unique: true
    add_index :ladder_rungs, [ :ladder_id, :position ]

    add_reference :challenges, :ladder, foreign_key: true, null: true
    add_column :challenges, :ladder_settled_at, :datetime
  end
end
