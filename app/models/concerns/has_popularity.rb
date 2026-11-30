module HasPopularity
  extend ActiveSupport::Concern

  included do
    has_one :popularity, as: :item

    scope :with_popularity, -> {
      left_joins(:popularity).select(
        "#{quoted_table_name}.*",
        "COALESCE(popularities.score, 0) AS popularity_score"
      )
    }

    scope :ordered_by_popularity, ->(direction = :desc) {
      with_popularity.reorder(Arel.sql("popularity_score") => direction, arel_table[:id] => :asc)
    }
  end
end
