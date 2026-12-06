class GenreAssignment < ApplicationRecord
  include HasTrackedChanges

  # Associations
  belongs_to :genre
  belongs_to :record, polymorphic: true

  audits_catalog_fields :genre_id, owner: :record,
    record_types: %w[Movie Show], references: {genre_id: [Genre, :name]}

  # Validations
  validates :genre_id, uniqueness: {scope: [:record_type, :record_id]}
end
