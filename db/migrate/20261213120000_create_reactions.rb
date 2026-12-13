class CreateReactions < ActiveRecord::Migration[8.1]
  def change
    create_table :reactions do |t|
      t.references :reactable, polymorphic: true, null: false, index: false
      t.references :user, null: false, foreign_key: {on_delete: :cascade}
      t.string :kind, null: false
      t.timestamps

      t.index [:reactable_type, :reactable_id, :user_id], unique: true
    end
  end
end
