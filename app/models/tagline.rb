class Tagline < ApplicationRecord
  include HasTrackedChanges

  acts_as_list scope: :record

  # Associations
  belongs_to :record, polymorphic: true

  audits_catalog_fields :tagline, owner: :record, record_types: %w[Movie Show], skip: [:position]

  # Validations
  validates_presence_of :tagline, :position
end
