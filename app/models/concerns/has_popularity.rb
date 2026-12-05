module HasPopularity
  extend ActiveSupport::Concern

  included do
    has_one :popularity, as: :item
    has_many :popularity_contributions, as: :item, dependent: :delete_all

    after_create :create_initial_popularity
    before_destroy :delete_popularity

    scope :with_popularity, -> {
      left_joins(:popularity).select(
        "#{quoted_table_name}.*",
        "COALESCE(popularities.score, 0) AS popularity_score"
      )
    }

    scope :ordered_by_popularity, ->(direction = :desc) {
      # Keep grouped and one-to-many filters in an ID subquery. The outer
      # query can then order directly by the stored score and item ID.
      candidates = if joins_values.any? || left_outer_joins_values.any? || group_values.any?
        unscoped.where(id: unscope(:order).reselect(arel_table[:id]).distinct(false))
      else
        distinct(false)
      end

      scores = Popularity.arel_table
      candidates.joins(:popularity)
        .select("#{quoted_table_name}.*", scores[:score].as("popularity_score"))
        .reorder(scores[:score] => direction, scores[:item_id] => :asc)
    }
  end

  private

  def create_initial_popularity
    # The has_one writer loads the previous association, which strict loading forbids.
    Popularity.create!(item: self)
  end

  def delete_popularity
    Popularity.where(item: self).delete_all
  end
end
