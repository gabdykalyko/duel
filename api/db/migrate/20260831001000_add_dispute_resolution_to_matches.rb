class AddDisputeResolutionToMatches < ActiveRecord::Migration[8.1]
  # A disputed match used to be a dead end: no transition out, no rating, and
  # the challenge stuck on `played` so nobody could report it again.
  #
  # disputed_at dates the dispute so it can lapse on its own; corrected_at
  # records that the reporter has spent their one correction, so a second
  # dispute voids the match instead of looping.
  def change
    add_column :matches, :disputed_at,  :datetime
    add_column :matches, :corrected_at, :datetime
  end
end
