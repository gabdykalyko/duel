class AddPrivacyToggles < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :show_in_leaderboard,     :boolean, null: false, default: true
    add_column :users, :show_full_name,          :boolean, null: false, default: true
    add_column :users, :show_phone_to_opponents, :boolean, null: false, default: false
    add_column :users, :show_city,               :boolean, null: false, default: true
    add_column :users, :show_district,           :boolean, null: false, default: true

    add_index :users, :show_in_leaderboard
  end
end
