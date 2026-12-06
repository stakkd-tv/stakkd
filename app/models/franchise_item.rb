class FranchiseItem < ApplicationRecord
  include HasTrackedChanges

  # Assocations
  belongs_to :franchise
  belongs_to :record, polymorphic: true

  audits_catalog_fields :franchise_id, :record_id, :record_type, owner: :franchise, also_visible_on: :record,
    record_types: %w[Movie Show], skip: [:date],
    references: {
      franchise_id: [Franchise, :translated_title],
      record_id: [->(item) { (item.record_type == "Movie") ? Movie : Show }, :translated_title]
    }

  # Validations
  validates :record_id, uniqueness: {scope: [:record_type]}

  # Callbacks
  before_validation :set_date

  # Scopes
  scope :ordered, -> { order(:date) }

  private

  def set_date
    self.date = record&.release_date
  end
end
