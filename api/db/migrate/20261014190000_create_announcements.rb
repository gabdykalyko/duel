# "News from the courts": a short note from the operator to every player, or
# every player in one city — a season opening, a new court, a tournament in
# town. Written in Avo, sent once, never more than one a week.
class CreateAnnouncements < ActiveRecord::Migration[8.1]
  def change
    create_table :announcements do |t|
      t.text :body_ru, null: false
      t.text :body_kk
      t.text :body_en
      t.string :city
      t.string :link
      t.datetime :sent_at
      t.integer :recipients_count
      t.timestamps
    end
    add_index :announcements, :sent_at
  end
end
