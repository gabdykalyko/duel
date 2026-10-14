# A game can be just a game: agreed as friendly before it is played, it is
# recorded and confirmed like any other and counts for turn-up, but moves no
# rating. Decided up front and fixed — a loss must not be turned friendly
# afterwards. Every existing game was rated.
class AddRatedToChallengesAndOpenGames < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :rated, :boolean, null: false, default: true
    add_column :open_games, :rated, :boolean, null: false, default: true
  end
end
