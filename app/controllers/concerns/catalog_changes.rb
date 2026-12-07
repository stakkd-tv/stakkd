module CatalogChanges
  extend ActiveSupport::Concern

  def changes
    @record = record
    @entries = CatalogAudit::Entries.for(@record)
    @load_more_changes_path = load_more_changes_path(@entries.next_page)
    render "catalog_changes/show"
  end

  def load_more_changes
    respond_to do |format|
      format.html { not_found }
      format.turbo_stream do
        @entries = CatalogAudit::Entries.for(record, page: params[:page])
        @load_more_changes_path = load_more_changes_path(@entries.next_page)
        render "catalog_changes/more_results"
      end
    end
  end

  private

  def load_more_changes_path(page)
    helpers.polymorphic_record_path(record, "load_more_changes", page:, format: :turbo_stream) if page.present?
  end
end
