RSpec.shared_examples "public catalog changes" do |record_type|
  let(:record) { FactoryBot.create(record_type) }

  describe "GET /changes" do
    it "loads the record's first page of changes for a signed-out visitor" do
      expect(CatalogAudit::Entries).to receive(:for).with(record).and_call_original

      get changes_path
    end
  end
end
