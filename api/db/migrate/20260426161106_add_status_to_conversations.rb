class AddStatusToConversations < ActiveRecord::Migration[8.1]
  def change
    # status: 0=requested, 1=accepted, 2=declined.
    # Default to :accepted so existing conversations stay usable.
    add_column :conversations, :status,        :integer, null: false, default: 1
    add_column :conversations, :requester_id,  :bigint
    add_index  :conversations, :status

    reversible do |dir|
      dir.up { execute "UPDATE conversations SET requester_id = user1_id WHERE requester_id IS NULL" }
    end

    change_column_null :conversations, :requester_id, false
    add_foreign_key :conversations, :users, column: :requester_id
  end
end
