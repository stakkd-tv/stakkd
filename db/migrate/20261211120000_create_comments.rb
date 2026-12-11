class CreateComments < ActiveRecord::Migration[8.1]
  def change
    create_table :comments do |t|
      t.references :record, polymorphic: true, null: false, index: false
      t.references :user, foreign_key: true
      t.references :parent, foreign_key: {to_table: :comments}, index: false
      t.text :body
      t.datetime :deleted_at
      t.timestamps

      t.index [:record_type, :record_id, :parent_id, :created_at, :id]
      t.index [:parent_id, :created_at, :id]
      t.check_constraint "(deleted_at IS NULL AND user_id IS NOT NULL AND body IS NOT NULL) OR (deleted_at IS NOT NULL AND body IS NULL)",
        name: "comments_body_matches_deletion_state"
    end
  end
end
