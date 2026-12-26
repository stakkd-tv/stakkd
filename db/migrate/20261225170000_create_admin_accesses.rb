class CreateAdminAccesses < ActiveRecord::Migration[8.1]
  def change
    create_table :admin_accesses do |t|
      t.references :user, null: false, foreign_key: true, index: {unique: true}
      t.text :permissions, array: true, null: false, default: []
      t.timestamps
    end
  end
end
