module CatalogAudit
  class Timeline
    PER_PAGE = 25

    def self.for(record, page: 1, per_page: PER_PAGE)
      versions = PaperTrail::Version.all
      return versions.none.paginate(page:, per_page:) unless record.persisted?

      type = record.class.polymorphic_name
      versions.where(catalog_record_type: type, catalog_record_id: record.id)
        .or(versions.where(related_catalog_record_type: type, related_catalog_record_id: record.id))
        .order(created_at: :desc, id: :desc)
        .paginate(page:, per_page:)
    end
  end
end
