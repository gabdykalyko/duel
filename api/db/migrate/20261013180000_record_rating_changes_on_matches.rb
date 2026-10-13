# What each player's rating was before and after a match, kept on the match.
# Without it a "+12" can't be shown, a match can't be written off with its
# rating effect undone, and none of it can be reconstructed later: the rating
# row only knows where it is now.
class RecordRatingChangesOnMatches < ActiveRecord::Migration[8.1]
  def change
    add_column :matches, :rating_changes, :jsonb, null: false, default: {}
  end
end
