# A flex league: a season of a few weeks in one city, players split by rating
# into small divisions, each pair in a division plays once at a time they
# arrange themselves. Each pairing is an ordinary challenge carrying
# league_division_id, so arranging, recording and confirming are the loop that
# already exists, and a league match is a rated match like any other.
class CreateLeagues < ActiveRecord::Migration[8.1]
  def change
    create_table :league_seasons do |t|
      t.references :sport, null: false, foreign_key: true
      t.string :name, null: false
      t.string :city, null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at, null: false
      t.integer :division_size, null: false, default: 5
      t.integer :status, null: false, default: 0
      t.datetime :finished_at
      t.timestamps
    end
    add_index :league_seasons, [ :status, :city ]

    create_table :league_divisions do |t|
      t.references :season, null: false, foreign_key: { to_table: :league_seasons }
      t.string :name, null: false
      t.integer :position, null: false
      t.timestamps
    end
    add_index :league_divisions, [ :season_id, :position ], unique: true

    create_table :league_entries do |t|
      t.references :season, null: false, foreign_key: { to_table: :league_seasons }
      t.references :user, null: false, foreign_key: true
      t.references :division, foreign_key: { to_table: :league_divisions }
      t.integer :final_place
      t.timestamps
    end
    add_index :league_entries, [ :season_id, :user_id ], unique: true

    add_reference :challenges, :league_division, foreign_key: true, null: true
  end
end
