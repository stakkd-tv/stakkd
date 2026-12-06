module HasTrackedChanges
  extend ActiveSupport::Concern

  class_methods do
    def audits_catalog_fields(*fields, skip: [], references: {}, owner: nil, also_visible_on: nil, record_types: nil)
      metadata = audit_owner_metadata(:catalog_record, owner)
      metadata.merge!(audit_owner_metadata(:related_catalog_record, also_visible_on)) if also_visible_on
      metadata[:whodunnit] = ->(_record) { CatalogAudit::Attribution.actor }
      if references.any?
        metadata[:reference_labels] = ->(record) { record.catalog_audit_reference_labels(references) }
      end

      options = {}
      options[:if] = ->(record) { record_types.include?(record.record_type) } if record_types
      has_paper_trail on: [:create, :update, :destroy],
        only: fields,
        skip: [:created_at, :updated_at, *skip],
        meta: metadata,
        **options
    end

    private

    def audit_owner_metadata(prefix, association)
      reflection = reflect_on_association(association) if association
      type = if reflection&.polymorphic?
        ->(record) { record[reflection.foreign_type] }
      elsif reflection
        reflection.klass.polymorphic_name
      else
        polymorphic_name
      end
      id = reflection ? ->(record) { record[reflection.foreign_key] } : ->(record) { record.id }
      {:"#{prefix}_type" => type, :"#{prefix}_id" => id}
    end
  end

  def catalog_audit_reference_labels(references)
    references.to_h do |field, source|
      model, label_column = Array.wrap(source)
      model = model.call(self) if model.respond_to?(:call)
      ids = [self[field], *saved_change_to_attribute(field)].compact.uniq
      [field, model.where(id: ids).pluck(:id, label_column || :translated_name).to_h]
    end
  end
end
