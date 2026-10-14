# A shared recap is a year or, now, a league season. One link per player per
# year and one per player per season, as before.
class AddLeagueSeasonToRecapShares < ActiveRecord::Migration[8.1]
  def change
    add_reference :recap_shares, :league_season, foreign_key: { to_table: :league_seasons }, null: true, index: false
    remove_index :recap_shares, [ :user_id, :year ], unique: true
    add_index :recap_shares, [ :user_id, :year ], unique: true, where: "league_season_id IS NULL"
    add_index :recap_shares, [ :user_id, :league_season_id ], unique: true, where: "league_season_id IS NOT NULL"
  end
end
