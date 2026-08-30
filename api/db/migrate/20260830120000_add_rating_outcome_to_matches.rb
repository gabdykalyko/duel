class AddRatingOutcomeToMatches < ActiveRecord::Migration[8.1]
  def up
    add_column :matches, :rating_outcome, :integer, default: 0, null: false
    add_index  :matches, :rating_outcome

    # Confirmed matches that predate this column had their recalculation run
    # already; we can't tell after the fact whether the +400 gap cap skipped
    # them, so mark them applied and let new matches record the truth.
    execute <<~SQL
      UPDATE matches SET rating_outcome = 1 WHERE status = 1
    SQL
  end

  def down
    remove_column :matches, :rating_outcome
  end
end
