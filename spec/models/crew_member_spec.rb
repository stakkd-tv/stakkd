require "rails_helper"
require_relative "shared_examples/tracked_catalog_association"
require_relative "shared_examples/updates_person_popularity"

RSpec.describe CrewMember, type: :model do
  it_behaves_like "a credit that updates person popularity", :crew_member

  describe "associations" do
    it { should belong_to(:record) }
    it { should belong_to(:person) }
    it { should belong_to(:job) }
  end

  describe "validations" do
    subject { FactoryBot.build(:crew_member) }

    it { should validate_uniqueness_of(:person_id).scoped_to([:record_type, :record_id, :job_id]) }
    it { should validate_inclusion_of(:record_type).in_array(["Movie", "Show", "Episode"]) }
  end

  it_behaves_like "tracked catalog content", :crew_member, :record, :job_id
end
