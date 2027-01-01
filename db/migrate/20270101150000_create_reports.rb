class CreateReports < ActiveRecord::Migration[8.1]
  def change
    create_table :reports do |t|
      t.references :reportable, polymorphic: true, null: false
      t.references :reporter, foreign_key: {to_table: :users, on_delete: :nullify}
      t.string :reason, null: false
      t.text :context
      t.string :status, null: false, default: "open"
      t.references :reviewer, foreign_key: {to_table: :users, on_delete: :nullify}
      t.datetime :reviewed_at
      t.text :internal_note
      t.boolean :automatically_resolved, null: false, default: false
      t.timestamps

      t.index [:reporter_id, :reportable_type, :reportable_id, :reason],
        unique: true, where: "status = 'open'", name: "index_unique_open_reports"
      t.index [:status, :created_at, :id]
      t.check_constraint <<~SQL, name: "reports_review_state"
        (status = 'open' AND reviewed_at IS NULL AND reviewer_id IS NULL AND internal_note IS NULL AND NOT automatically_resolved)
        OR (status IN ('resolved', 'dismissed') AND reviewed_at IS NOT NULL AND NOT automatically_resolved)
        OR (status = 'resolved' AND reviewed_at IS NOT NULL AND automatically_resolved AND reviewer_id IS NULL)
      SQL
    end
  end
end
