class CompanyAssignment < ApplicationRecord
  include HasTrackedChanges

  # Associations
  belongs_to :company
  belongs_to :record, polymorphic: true

  audits_catalog_fields :company_id, owner: :record,
    record_types: %w[Movie Show], references: {company_id: [Company, :name]}

  # Validations
  validates :company_id, uniqueness: {scope: [:record_type, :record_id]}
end
