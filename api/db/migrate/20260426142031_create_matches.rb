class CreateMatches < ActiveRecord::Migration[8.1]
  def change
    create_table :matches do |t|
      t.references :challenge, foreign_key: true   # nullable: ad-hoc matches without prior challenge
      t.references :sport,    null: false, foreign_key: true
      t.references :player1,  null: false, foreign_key: { to_table: :users }
      t.references :player2,  null: false, foreign_key: { to_table: :users }
      t.references :winner,   null: false, foreign_key: { to_table: :users }
      t.references :reporter, null: false, foreign_key: { to_table: :users }

      t.datetime :played_at,    null: false
      t.jsonb    :score_data,   null: false, default: {}
      t.integer  :status,       null: false, default: 0
      t.datetime :reported_at,  null: false
      t.datetime :confirmed_at

      t.timestamps
    end

    add_index :matches, :status
    add_index :matches, :played_at
  end
end
