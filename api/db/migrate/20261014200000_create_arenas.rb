# A weekend arena (Lichess's arena, played on real courts): a few hours at one
# venue, players check in, and whenever a court frees up the two who have
# waited longest at a similar level are sent to it. A host — set by the
# operator — starts it, enters the scores and closes it. Each game becomes an
# ordinary challenge and a confirmed match, so it moves ratings like any other.
class CreateArenas < ActiveRecord::Migration[8.1]
  def change
    create_table :arenas do |t|
      t.references :sport, null: false, foreign_key: true
      t.references :host, null: false, foreign_key: { to_table: :users }
      t.references :court, foreign_key: true
      t.string :name, null: false
      t.string :city, null: false
      t.string :location, null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.integer :courts_count, null: false, default: 2
      t.integer :status, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end
    add_index :arenas, [ :status, :starts_at ]

    create_table :arena_players do |t|
      t.references :arena, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.integer :points, null: false, default: 0
      t.integer :wins, null: false, default: 0
      t.integer :losses, null: false, default: 0
      # Wins in a row; from the third on, a win is worth more (Lichess's fire).
      t.integer :streak, null: false, default: 0
      # In the queue since — the longest wait is paired first.
      t.datetime :waiting_since
      t.boolean :paused, null: false, default: false
      t.integer :final_place
      t.timestamps
    end
    add_index :arena_players, [ :arena_id, :user_id ], unique: true

    create_table :arena_games do |t|
      t.references :arena, null: false, foreign_key: true
      t.integer :court_number, null: false
      t.references :player1, null: false, foreign_key: { to_table: :users }
      t.references :player2, null: false, foreign_key: { to_table: :users }
      t.references :challenge, foreign_key: true
      t.references :winner, foreign_key: { to_table: :users }
      t.integer :status, null: false, default: 0
      t.datetime :finished_at
      t.timestamps
    end
    # One game at a time on a court.
    add_index :arena_games, [ :arena_id, :court_number ], unique: true, where: "status = 0", name: "index_arena_games_one_per_court"
  end
end
