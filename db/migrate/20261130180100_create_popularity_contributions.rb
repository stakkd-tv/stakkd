class CreatePopularityContributions < ActiveRecord::Migration[8.1]
  def change
    create_table :popularity_contributions do |t|
      t.references :user, null: false, index: false, foreign_key: {on_delete: :cascade}
      t.references :item, polymorphic: true, null: false
      t.string :signal, null: false
      t.datetime :activity_at, null: false
      t.boolean :active, null: false, default: true
      t.timestamps

      t.index [:user_id, :item_type, :item_id, :signal], unique: true,
        name: "index_popularity_contributions_on_user_item_signal"
      t.check_constraint "item_type IN ('Movie', 'Show')", name: "popularity_contributions_supported_types"
      t.check_constraint "signal IN ('viewing', 'rating', 'watchlist', 'collection', 'stack')",
        name: "popularity_contributions_supported_signals"
    end
  end
end
