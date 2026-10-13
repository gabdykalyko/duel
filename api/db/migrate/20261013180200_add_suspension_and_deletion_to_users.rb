# An operator can take a player out (suspended_at), and a player can leave
# (deleted_at). A deleted account keeps its row — opponents' matches and
# ratings point at it — but loses the phone number, which frees the number for
# a fresh account and is why the column may now be null.
class AddSuspensionAndDeletionToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :suspended_at, :datetime
    add_column :users, :suspension_reason, :text
    add_column :users, :deleted_at, :datetime
    change_column_null :users, :phone, true
  end
end
