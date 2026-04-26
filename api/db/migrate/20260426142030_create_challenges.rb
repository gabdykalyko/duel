class CreateChallenges < ActiveRecord::Migration[8.1]
  def change
    create_table :challenges do |t|
      t.references :challenger, null: false, foreign_key: { to_table: :users }
      t.references :opponent,   null: false, foreign_key: { to_table: :users }
      t.references :sport,      null: false, foreign_key: true

      t.datetime :proposed_at,  null: false
      t.datetime :scheduled_for
      t.integer  :status,       null: false, default: 0
      t.text     :message

      t.timestamps
    end

    add_index :challenges, :status
  end
end
