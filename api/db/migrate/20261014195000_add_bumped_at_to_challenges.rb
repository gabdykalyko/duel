# When a response to an open posting was declined because the author took
# somebody else — as opposed to the author saying no. If the slot frees up
# again, these are the people to tell.
class AddBumpedAtToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_column :challenges, :bumped_at, :datetime
  end
end
