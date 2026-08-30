class AddLocationToChallenges < ActiveRecord::Migration[8.1]
  # A challenge is an invitation to play somewhere at some time. scheduled_for
  # already existed but no client ever set it, and there was nowhere at all to
  # name a court, so both ended up buried in the free-text message.
  def change
    add_column :challenges, :location, :string
  end
end
