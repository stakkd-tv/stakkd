RSpec.shared_examples "public catalog changes" do |record_type|
  let(:record) { FactoryBot.create(record_type) }

  describe "GET /changes" do
    it "loads the record's first page of changes for a signed-out visitor" do
      expect(CatalogAudit::Entries).to receive(:for).with(record).and_call_original

      get changes_path
    end
  end

  describe "GET /load-more-changes" do
    context "when request is html" do
      it "renders a 404" do
        perform_load_more_changes(format: :html)
        expect(response).to have_http_status(:not_found)
      end
    end

    context "when request is turbo_stream" do
      it "loads the requested page and renders a successful response" do
        expect(CatalogAudit::Entries).to receive(:for).with(record, page: "2").and_call_original

        perform_load_more_changes(format: :turbo_stream)
        expect(response).to have_http_status(:ok)
      end
    end
  end

  def perform_load_more_changes(format:)
    get public_send("load_more_changes_#{record.route_name}_path",
      record.records_for_polymorphic_paths.merge(page: 2, format:))
  end
end
