# "My courts": a player follows a few courts and hears when somebody posts a
# game at one of them (CourtFollowersJob). Only the player sees whom they
# follow; a court never shows its followers.
class CreateCourtFollows < ActiveRecord::Migration[8.1]
  def change
    create_table :court_follows do |t|
      t.references :user, null: false, foreign_key: true
      t.references :court, null: false, foreign_key: true
      t.timestamps
    end
    add_index :court_follows, [ :user_id, :court_id ], unique: true
  end
end
