class AddInviteTokenToUsers < ActiveRecord::Migration[8.1]
  # Closing the player list behind a login costs the cheapest channel this
  # product has: someone sharing "look, I'm fourth in Almaty" in a chat. The
  # token keeps that link working without making the community enumerable —
  # you can open a card you were given, not walk the list.
  def up
    add_column :users, :invite_token, :string
    add_index  :users, :invite_token, unique: true

    User.reset_column_information
    User.where(invite_token: nil).find_each do |user|
      user.update_columns(invite_token: SecureRandom.base58(24))
    end

    change_column_null :users, :invite_token, false
  end

  def down
    remove_column :users, :invite_token
  end
end
