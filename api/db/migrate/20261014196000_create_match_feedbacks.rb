# "Would you play them again?" after a confirmed match — Hinge's "We met".
# Private to the person answering: nobody else ever sees it, the opponent
# least of all. A no keeps that player's postings out of your feed.
class CreateMatchFeedbacks < ActiveRecord::Migration[8.1]
  def change
    create_table :match_feedbacks do |t|
      t.references :match, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.boolean :again, null: false
      t.timestamps
    end
    add_index :match_feedbacks, [ :match_id, :user_id ], unique: true
  end
end
