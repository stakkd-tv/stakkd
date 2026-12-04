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
      with_popularity.reorder(Arel.sql("popularity_score") => direction, arel_table[:id] => :asc)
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
