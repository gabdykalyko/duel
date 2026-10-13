# "Intermediate to advanced" on a posting, in the same four bands as the
# onboarding answer (Rating.self_declared_levels). Null at either end is open.
class AddLevelRangeToOpenGames < ActiveRecord::Migration[8.1]
  def change
    add_column :open_games, :min_level, :integer
    add_column :open_games, :max_level, :integer
  end
end
