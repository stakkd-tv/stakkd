class Popularity < ApplicationRecord
  ITEM_TYPES = %w[Movie Show Person].freeze

  belongs_to :item, polymorphic: true

  validates :item_type, inclusion: {in: ITEM_TYPES}
  validates :item_id, uniqueness: {scope: :item_type}

  scope :pending, -> { where("popularities.requested_revision > popularities.processed_revision") }

  def self.request_recalculation_for_contributions(contributions)
    where("(item_type, item_id) IN (#{contributions.select(:item_type, :item_id).to_sql})")
      .update_all("requested_revision = requested_revision + 1")
  end

  # Scope each UPDATE to this row so PostgreSQL uses the stored revisions
  # atomically, even when this instance is stale. No extra SELECT is needed.
  def request_recalculation!
    Popularity.where(id:).update_all("requested_revision = requested_revision + 1") == 1
  end

  # A worker acknowledges the revision it read before calculating.
  def acknowledge_revision!(revision)
    Popularity.where(id:)
      .where("processed_revision < ? AND requested_revision >= ?", revision, revision)
      .update_all(processed_revision: revision) == 1
  end
end
