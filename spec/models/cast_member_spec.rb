require "rails_helper"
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
end
