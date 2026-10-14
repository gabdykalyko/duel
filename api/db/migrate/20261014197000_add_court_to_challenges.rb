# Which listed court a game is on, when it is on one. The place stays free text
# (a court we have not listed must never make a challenge unsendable); this is
# the link Challenge#link_court finds from that text, so matches can be counted
# per court — CourtRegulars.
#
# Old rows are linked the same way: through the posting they answered, then by
# the text, preferring a court in the challenger's city.
class AddCourtToChallenges < ActiveRecord::Migration[8.1]
  def up
    add_reference :challenges, :court, foreign_key: true, null: true

    execute <<~SQL
      UPDATE challenges SET court_id = open_games.court_id
      FROM open_games
      WHERE challenges.open_game_id = open_games.id AND open_games.court_id IS NOT NULL
    SQL

    [ "AND courts.city = users.city", "" ].each do |same_city|
      execute <<~SQL
        UPDATE challenges SET court_id = courts.id
        FROM courts, users
        WHERE challenges.court_id IS NULL
          AND users.id = challenges.challenger_id
          AND challenges.location IS NOT NULL
          AND (lower(btrim(challenges.location)) = lower(courts.name)
               OR lower(btrim(challenges.location)) = lower(courts.name || ' · ' || courts.district))
          #{same_city}
      SQL
    end
  end

  def down
    remove_reference :challenges, :court, foreign_key: true
  end
end
