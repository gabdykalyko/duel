# The phone is an optional profile field nobody verifies any more (sign-in is
# Telegram). As a unique column, "has already been taken" told anybody whether
# a number belonged to a Duel player, and let them take a number that was not
# theirs, so its owner could not add it. Only a verified number has to be
# unique now. Swaps one index; no data changes.
class PhoneUniqueOnlyWhenVerified < ActiveRecord::Migration[8.1]
  def change
    remove_index :users, :phone, unique: true, name: "index_users_on_phone"
    add_index :users, :phone, unique: true, where: "phone_verified_at IS NOT NULL", name: "index_users_on_verified_phone"
  end
end
