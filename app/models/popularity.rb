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

  def self.request_recalculation_for_people(person_ids)
    where(item_type: "Person", item_id: person_ids)
      .update_all("requested_revision = requested_revision + 1")
  end

  # Credit changes and score publishing both lock the affected title score rows.
  # A publisher that runs first may still see the old credits. The credit write
  # then waits for that score to commit before it marks the affected people pending.
  # If the credit write goes first, the publisher waits and sees the new credits.
  # Without this ordering, both could miss a recalculation after a credit is added
  # and a person could keep a score based on the old title score.
  # Call inside the credit transaction so the locks last until the changes commit.
  def self.lock_titles(title_keys)
    title_keys.group_by(&:first).sort.each do |type, keys|
      where(item_type: type, item_id: keys.map(&:last)).order(:item_id).lock.pluck(:id)
    end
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
