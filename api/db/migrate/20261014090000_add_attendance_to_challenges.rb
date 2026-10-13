# Whether people turn up. An agreed game now has a life between "accepted" and
# "played": a reminder the day before and two hours before, each side saying
# "I'll be there", and — if one of them was not — a no-show recorded by the one
# who came. A cancellation inside the last day is kept apart from an early one.
class AddAttendanceToChallenges < ActiveRecord::Migration[8.1]
  def change
    change_table :challenges, bulk: true do |t|
      t.datetime :accepted_at
      t.datetime :reminded_day_at
      t.datetime :reminded_soon_at
      t.datetime :challenger_confirmed_at
      t.datetime :opponent_confirmed_at
      t.references :cancelled_by, foreign_key: { to_table: :users }, null: true
      t.boolean :cancelled_late, null: false, default: false
      t.references :no_show_user, foreign_key: { to_table: :users }, null: true
      t.datetime :no_show_reported_at
    end
  end
end
