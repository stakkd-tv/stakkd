require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"

RSpec.describe Tagline, type: :model do
  describe "associations" do
    it { should belong_to(:record) }
  end

  describe "validations" do
    it { should validate_presence_of(:tagline) }
    it { should validate_presence_of(:position) }
  end

  it_behaves_like "tracked catalog content", :tagline, :record, :tagline do
    it "omits position-only changes from the catalog history" do
      first = FactoryBot.create(:tagline)
      second = FactoryBot.create(:tagline, record: first.record)

      expect { second.insert_at(1) }.not_to change(PaperTrail::Version, :count)
      expect(second.reload.position).to be < first.reload.position
    end
  end
end
