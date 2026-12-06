class CrewMember < ApplicationRecord
  include UpdatesPersonPopularity
  include HasTrackedChanges

  # Associations
  belongs_to :record, polymorphic: true
  belongs_to :person
  belongs_to :job

  audits_catalog_fields :person_id, :job_id, owner: :record,
    record_types: %w[Movie Show Episode], references: {person_id: Person, job_id: [Job, :name]}

  # Validations
  validates_uniqueness_of :person_id, scope: [:record_type, :record_id, :job_id]
  validates_inclusion_of :record_type, in: ["Movie", "Show", "Episode"]
end
