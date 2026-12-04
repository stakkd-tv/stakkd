class CreatePopularities < ActiveRecord::Migration[8.1]
  def change
    create_table :popularities do |t|
      t.references :item, polymorphic: true, null: false, index: {unique: true}

      %i[score viewing_score rating_score watchlist_score collection_score stack_score].each do |column|
        t.decimal column, precision: 24, scale: 6, default: 0, null: false
        t.check_constraint "#{column} >= 0 AND #{column} <> 'NaN'::numeric",
          name: "popularities_valid_#{column}"
      end

      t.datetime :calculated_at
      t.integer :calculation_version, null: false, default: 1
      t.datetime :next_refresh_at
      t.bigint :requested_revision, null: false, default: 0
      t.bigint :processed_revision, null: false, default: 0
      t.timestamps

      t.check_constraint "item_type IN ('Movie', 'Show', 'Person')", name: "popularities_supported_types"
      t.check_constraint "calculation_version > 0", name: "popularities_valid_version"
      t.check_constraint "processed_revision >= 0 AND requested_revision >= processed_revision",
        name: "popularities_valid_revisions"
      t.index [:item_type, :item_id], where: "requested_revision > processed_revision",
        name: "index_popularities_on_pending_work"
      t.index [:item_type, :score, :item_id], order: {score: :desc}, name: "index_popularities_on_type_and_score"
      t.index [:item_type, :next_refresh_at], where: "next_refresh_at IS NOT NULL",
        name: "index_popularities_on_due_refresh"
    end
  end
end
