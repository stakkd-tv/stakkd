module CatalogAudit
  class FieldChanges
    Change = Data.define(:field, :label, :before, :after)

    INTERNAL_FIELDS = %w[id created_at updated_at title_kebab name_kebab].freeze

    def self.for(version)
      new(version).changes
    end

    def initialize(version)
      @version = version
    end

    def changes
      # The JSONB values are sufficient. PaperTrail's changeset also looks up the live item.
      (@version.object_changes || {}).filter_map do |field, (before, after)|
        next if INTERNAL_FIELDS.include?(field)

        Change.new(field:, label: field_label(field), before: display_value(field, before), after: display_value(field, after))
      end
    end

    private

    def field_label(field)
      (field == "tag_id") ? "Keyword" : field.humanize
    end

    def display_value(field, value)
      @version.reference_labels&.dig(field, value.to_s).presence || value
    end
  end
end
