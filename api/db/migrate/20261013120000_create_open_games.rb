class CreateOpenGames < ActiveRecord::Migration[8.1]
  def change
    create_table :open_games do |t|
      t.references :user,  null: false, foreign_key: true
      t.references :sport, null: false, foreign_key: true
      t.references :court, foreign_key: true
      t.datetime :starts_at, null: false
      t.string :city, null: false
      t.string :location, null: false
      t.text :note
      t.integer :status, null: false, default: 0

      t.timestamps
    end

    # The feed's one query: what is still open, soonest first.
    add_index :open_games, [ :status, :starts_at ]

    # A response is an ordinary challenge sent to the author, so it inherits the
    # whole match loop. This says which posting it answered.
    add_reference :challenges, :open_game, foreign_key: true

    # One live response per player per posting. Once it is declined or
    # cancelled, the same player may answer again.
    add_index :challenges, [ :open_game_id, :challenger_id ],
              unique: true, where: "open_game_id IS NOT NULL AND status IN (0, 1)",
              name: "index_challenges_on_one_live_response_per_game"
  end
end
