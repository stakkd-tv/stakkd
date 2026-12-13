class CreateNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :recipient, null: false, foreign_key: {to_table: :users, on_delete: :cascade}, index: false
      t.references :actor, foreign_key: {to_table: :users, on_delete: :nullify}
      t.references :source, polymorphic: true, null: false
      t.string :kind, null: false
      t.datetime :read_at
      t.timestamps

      t.index [:recipient_id, :created_at, :id]
      t.index :read_at, where: "read_at IS NOT NULL"
    end

    create_table :notification_events do |t|
      t.references :recipient, null: false, foreign_key: {to_table: :users, on_delete: :cascade}, index: false
      t.references :subject, polymorphic: true, null: false, index: false
      t.string :event_key, null: false

      t.index [:recipient_id, :subject_type, :subject_id, :event_key], unique: true
    end
  end
end
