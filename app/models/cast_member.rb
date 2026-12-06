class CastMember < ApplicationRecord
  include UpdatesPersonPopularity
  include HasTrackedChanges

  acts_as_list scope: :record

  # Associations
  belongs_to :record, polymorphic: true
  belongs_to :person

  audits_catalog_fields :person_id, :character, owner: :record,
    record_types: %w[Movie Show Season Episode], skip: [:position], references: {person_id: Person}

  # Validations
  validates_presence_of :character
  validates_uniqueness_of :person_id, scope: [:record_type, :record_id]
end
