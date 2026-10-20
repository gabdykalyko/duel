# The four onboarding levels become NTRP (see Ntrp): the columns keep their
# integers but now hold tenths of an NTRP level. Each old level goes to the
# band its starting points fall in — beginner 1300 → 2.5, intermediate
# 1500 → 3.5, advanced 1700 → 4.0, pro 1900 → 4.5 — so nobody's rating moves.
class LevelsBecomeNtrp < ActiveRecord::Migration[8.1]
  OLD_TO_NTRP = { 0 => 25, 1 => 35, 2 => 40, 3 => 45 }.freeze

  def up
    convert(OLD_TO_NTRP)
  end

  def down
    convert(OLD_TO_NTRP.invert)
  end

  private

  def convert(map)
    cases = map.map { |from, to| "WHEN #{from.to_i} THEN #{to.to_i}" }.join(" ")
    execute "UPDATE ratings SET self_declared_level = CASE self_declared_level #{cases} END WHERE self_declared_level IS NOT NULL"
    %w[min_level max_level].each do |column|
      execute "UPDATE open_games SET #{column} = CASE #{column} #{cases} END WHERE #{column} IS NOT NULL"
    end
  end
end
