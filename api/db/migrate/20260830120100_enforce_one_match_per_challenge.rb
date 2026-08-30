class EnforceOneMatchPerChallenge < ActiveRecord::Migration[8.1]
  # Match belongs to at most one Challenge (`has_one :match`), but nothing
  # stopped two concurrent reports on the same accepted challenge from both
  # landing. The controller's status check only serialises sequential requests.
  def change
    remove_index :matches, :challenge_id
    add_index :matches, :challenge_id, unique: true, where: "challenge_id IS NOT NULL"
  end
end
