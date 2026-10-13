# When a rating last moved, so its deviation can grow while the player is away
# (Glicko-2's own answer to "this number is a year old").
class AddLastRatedAtToRatings < ActiveRecord::Migration[8.1]
  def up
    add_column :ratings, :last_rated_at, :datetime

    # The best evidence there is for ratings that already moved: the last
    # confirmed match that changed them.
    execute <<~SQL
      UPDATE ratings r
      SET last_rated_at = m.last_at
      FROM (
        SELECT u.user_id, matches.sport_id, MAX(matches.confirmed_at) AS last_at
        FROM matches
        CROSS JOIN LATERAL (VALUES (matches.player1_id), (matches.player2_id)) AS u(user_id)
        WHERE matches.rating_outcome = 1
        GROUP BY u.user_id, matches.sport_id
      ) m
      WHERE r.user_id = m.user_id AND r.sport_id = m.sport_id
    SQL
  end

  def down
    remove_column :ratings, :last_rated_at
  end
end
