class ContentRating < ApplicationRecord
  include HasTrackedChanges

  # Associations
  belongs_to :show
  belongs_to :certification

  audits_catalog_fields :certification_id, owner: :show, references: {certification_id: [Certification, :code]}

  # Validations
  validates_uniqueness_of :show_id, scope: [:certification_id]
end
