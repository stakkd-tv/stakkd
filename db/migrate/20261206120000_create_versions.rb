class CreateVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :versions do |t|
      t.references :item, polymorphic: true, null: false
      t.references :catalog_record, polymorphic: true, null: false, index: false
      t.string :event, null: false
      t.string :whodunnit, null: false
      t.jsonb :object
      t.jsonb :object_changes
      t.datetime :created_at, null: false
      t.jsonb :reference_labels
      t.references :related_catalog_record, polymorphic: true, index: false

      # Keep audit rows independent of the lifetime of the item, owner and actor.
      t.index [:catalog_record_type, :catalog_record_id, :created_at, :id],
        name: "index_versions_on_catalog_record_and_timeline"
      t.index [:related_catalog_record_type, :related_catalog_record_id, :created_at, :id],
        where: "related_catalog_record_id IS NOT NULL", name: "index_versions_on_related_catalog_record_and_timeline"
    end
  end
end
