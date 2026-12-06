class AlternativeName < ApplicationRecord
  has_paper_trail on: [:create, :update, :destroy],
    if: ->(name) { %w[Movie Show].include?(name.record_type) },
    only: [:name, :type, :country_id],
    skip: [:created_at, :updated_at],
    meta: {
      catalog_record_type: ->(name) { name.record_type },
      catalog_record_id: ->(name) { name.record_id },
      whodunnit: ->(_name) { CatalogAudit::Attribution.actor },
      reference_labels: :audit_reference_labels
    }

  # Associations
  belongs_to :country
  belongs_to :record, polymorphic: true

  # Validations
  validates_presence_of :name

  # Callbacks
  after_save :index_record
  after_destroy :index_record, prepend: true

  def self.inheritance_column = nil

  private

  def audit_reference_labels
    ids = [country_id, *saved_change_to_country_id].compact.uniq
    {"country_id" => Country.where(id: ids).pluck(:id, :translated_name).to_h}
  end

  def index_record
    record.try(:index!)
  end
end
