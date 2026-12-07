module CatalogChanges
  extend ActiveSupport::Concern

  def changes
    @record = record
    @entries = CatalogAudit::Entries.for(@record)
    render "catalog_changes/show"
  end
end
