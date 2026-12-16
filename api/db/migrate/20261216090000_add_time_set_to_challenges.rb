# Who last set an agreed game's time, and when (Challenge#schedule_by). Nil on
# both means the time came with the challenge and was agreed when it was
# accepted. A no-show and a late call-off count against a player only for a
# time they agreed to, or were told of a day ahead (Challenge#time_agreed_by?):
# before, one player could move the game to a minute from now and record the
# other as absent — on a ladder, taking their place.
#
# Two nullable columns, no default and nothing to backfill: a game moved before
# this reads as agreed, as it did.
class AddTimeSetToChallenges < ActiveRecord::Migration[8.1]
  def change
    add_reference :challenges, :time_set_by, foreign_key: { to_table: :users }, null: true
    add_column :challenges, :time_set_at, :datetime
  end
end
