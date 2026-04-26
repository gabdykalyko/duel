class CreateSports < ActiveRecord::Migration[8.1]
  def change
    create_table :sports do |t|
      t.string  :slug,               null: false
      t.jsonb   :name_translations,  null: false, default: {}
      t.boolean :active,             null: false, default: true

      t.timestamps
    end
    add_index :sports, :slug, unique: true
  end
end
