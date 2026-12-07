require "rails_helper"

RSpec.describe "catalog_changes/more_results.turbo_stream.erb", type: :view do
  let(:entry) do
    CatalogAudit::Entries::Entry.new(id: 1, contributor: "System", timestamp: Time.current,
      action: "Updated", subject: "movie", summary: "Updated movie", changes: [])
  end
  let(:total_entries) { 2 }
  let(:load_more_changes_path) { nil }

  before do
    assign(:entries, WillPaginate::Collection.create(2, 1, total_entries) { |page| page.replace([entry]) })
    assign(:load_more_changes_path, load_more_changes_path)
  end

  it "appends entries to the timeline" do
    render

    assert_select "turbo-stream[action='append'][target='catalog_changes']" do
      assert_select "li summary", text: /Updated movie/
    end
  end

  context "when there is no next page" do
    it "removes the lazy loader" do
      render

      assert_select "turbo-stream[action='remove'][target='load_more_changes']"
    end
  end

  context "when there is a next page" do
    let(:total_entries) { 3 }
    let(:load_more_changes_path) { "/movies/alien/load-more-changes.turbo_stream?page=3" }

    it "updates the lazy loader with the next page" do
      render

      assert_select "turbo-stream[action='replace'][target='load_more_changes']" do
        assert_select "turbo-frame#load_more_changes[loading='lazy'][src='#{load_more_changes_path}']"
      end
    end
  end
end
