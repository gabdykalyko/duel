class CreateCourts < ActiveRecord::Migration[8.1]
  # Where a game happens was free text on the challenge, so "Almaty Arena",
  # "алматы арена" and "АА корт 3" were three different places. A court people
  # pick from turns that into data — which is what later answers "who plays
  # where I play". The free-text field stays: a court we have not listed yet
  # must never make a challenge unsendable.
  def change
    create_table :courts do |t|
      t.string  :name,     null: false
      t.string  :city,     null: false
      t.string  :district
      t.string  :address
      t.string  :phone
      t.string  :url
      t.boolean :active,   null: false, default: true

      t.timestamps
    end

    add_index :courts, [ :city, :name ], unique: true
    add_index :courts, :active
  end
end
