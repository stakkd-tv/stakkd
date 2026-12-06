require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"
require_relative "shared_examples/updates_person_popularity"

RSpec.describe CastMember, type: :model do
  it_behaves_like "a credit that updates person popularity", :cast_member

  describe "associations" do
    it { should belong_to(:record) }
    it { should belong_to(:person) }
  end

  describe "validations" do
    subject { FactoryBot.create(:cast_member) }

    it { should validate_presence_of :character }
    it { should validate_uniqueness_of(:person_id).scoped_to([:record_type, :record_id]) }
  end

  it_behaves_like "tracked catalog content", :cast_member, :record, :person_id do
    it "omits position-only changes from the catalog history" do
      first = FactoryBot.create(:cast_member)
      second = FactoryBot.create(:cast_member, record: first.record)

      expect { second.insert_at(1) }.not_to change(PaperTrail::Version, :count)
      expect(second.reload.position).to be < first.reload.position
    end
  end
end
