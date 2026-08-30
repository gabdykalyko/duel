class AddOnboardedAtToUsers < ActiveRecord::Migration[8.1]
  # Lets the clients tell "never asked" from "asked and skipped". Without it,
  # skipping the self-assessment is indistinguishable from choosing the middle
  # band, and the wizard would greet the same player forever.
  def change
    add_column :users, :onboarded_at, :datetime
  end
end
