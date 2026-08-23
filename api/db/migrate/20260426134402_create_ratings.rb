class CreateRatings < ActiveRecord::Migration[8.1]
  def change
    create_table :ratings do |t|
      t.references :user,  null: false, foreign_key: true
      t.references :sport, null: false, foreign_key: true
      t.integer :self_declared_level
      t.float   :mu,             null: false, default: 1500.0
      t.float   :rd,             null: false, default: 350.0
      t.float   :volatility,     null: false, default: 0.06
      t.integer :matches_played, null: false, default: 0

      t.timestamps
    end

    add_index :ratings, [ :user_id, :sport_id ], unique: true
  end
end
