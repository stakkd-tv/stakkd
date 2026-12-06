module Rateable
  extend ActiveSupport::Concern

  included do
    has_many :ratings, as: :item, dependent: :delete_all

    # These calculated attributes are available on records loaded through this scope.
    # Correlate each aggregate to use the ratings item index even for nested routes.
    # Aggregate before joining so other associations cannot multiply votes.
    scope :with_rating_summary, -> {
      summaries = Rating.where(item_type: polymorphic_name)
        .where("ratings.item_id = #{quoted_table_name}.id")
        .select("AVG(score) AS average_rating, COUNT(*) AS ratings_count")

      # Without GROUP BY, the aggregate returns one row even for unrated items.
      summary_join = <<~SQL.squish
        CROSS JOIN LATERAL (#{summaries.to_sql}) AS rating_summaries
      SQL

      joins(summary_join).select(
        "#{quoted_table_name}.*",
        "rating_summaries.average_rating AS average_rating",
        "rating_summaries.ratings_count AS ratings_count"
      )
    }

    scope :ordered_by_average_rating, ->(direction = :desc) {
      # Apply joined filters before aggregating and sorting one row per item.
      candidates = if joins_values.any? || left_outer_joins_values.any? || group_values.any?
        ids = unscope(:order, :limit, :offset).reselect(arel_table[:id]).distinct(false)
        unscoped.where(id: ids).limit(limit_value).offset(offset_value)
      else
        distinct(false)
      end

      average = Arel::Table.new(:rating_summaries)[:average_rating]
      average_order = (direction.to_s == "asc") ? average.asc : average.desc
      candidates.with_rating_summary.reorder(average_order.nulls_last, arel_table[:id].asc)
    }
  end
end
