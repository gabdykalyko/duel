class CreateReports < ActiveRecord::Migration[8.1]
  def change
    create_table :reports do |t|
      t.references :reporter, null: false, foreign_key: { to_table: :users }
      t.references :reported, null: false, foreign_key: { to_table: :users }
      t.integer :reason, null: false, default: 0
      t.text :details
      t.integer :status, null: false, default: 0
      t.text :moderator_note
      t.datetime :reviewed_at

      t.timestamps
    end

    # One open complaint per pair. A second one about the same person adds
    # nothing to the operator's queue and is the cheapest way to flood it.
    # Once the first is settled, the same pair may report again.
    add_index :reports, [ :reporter_id, :reported_id ],
              unique: true, where: "status = 0",
              name: "index_reports_on_one_open_per_pair"

    # The operator's two questions: what is still open, and who is being
    # reported repeatedly.
    add_index :reports, [ :reported_id, :status ]
  end
end
