module HasTrackedChanges
  extend ActiveSupport::Concern

  class_methods do
    def audits_catalog_fields(*fields, skip: [], references: {})
      has_paper_trail on: [:create, :update, :destroy],
        only: fields,
        skip: [:created_at, :updated_at, *skip],
        meta: {
          catalog_record_type: ->(record) { record.class.polymorphic_name },
          catalog_record_id: ->(record) { record.id },
          whodunnit: ->(_record) { CatalogAudit::Attribution.actor },
          reference_labels: ->(record) { record.catalog_audit_reference_labels(references) }
        }
    end
  end

  def catalog_audit_reference_labels(references)
    return if references.empty?

    references.to_h do |field, model|
      ids = [self[field], *saved_change_to_attribute(field)].compact.uniq
      [field, model.where(id: ids).pluck(:id, :translated_name).to_h]
    end
  end
end
